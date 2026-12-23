-- Login codes and sessions. The API only ever sends hashes.

create function private.require_text(variadic p_values text[]) returns void
language plpgsql immutable set search_path = ''
as $$
begin
  if exists (select 1 from unnest(p_values) v where v is null or btrim(v) = '' or length(v) > 200) then
    raise exception using errcode = 'P0001', message = 'validation_failed';
  end if;
end $$;

-- Order matters: phone first, then device, so two callers cannot deadlock.
create function private.lock_text(p_kind int, p_value text) returns void
language sql volatile set search_path = ''
as $$ select pg_advisory_xact_lock(p_kind, hashtext(p_value)) $$;

-- Returns the challenge id. A code asked for with the token of a trusted device of this
-- phone counts only against that device. A wrong, foreign, old or missing token all
-- fall under the shared limits, without telling the caller.
create function app.otp_create(p_phone text, p_code_hash text, p_device_hash text, p_trust_hash text)
returns uuid
language plpgsql security definer set search_path = ''
as $$
declare
  v_now timestamptz;
  v_trusted uuid;
  v_hour int;
  v_day int;
  v_device int := 0;
  v_id uuid;
begin
  perform private.require_text(p_phone, p_code_hash, p_device_hash);
  if p_phone !~ '^\+9779[0-9]{9}$' then perform private.fail('validation_failed'); end if;
  perform private.lock_text(1, p_phone);
  perform private.lock_text(2, p_device_hash);
  v_now := clock_timestamp();

  select d.id into v_trusted
  from private.trusted_devices d join private.accounts a on a.id = d.account_id
  where d.trust_hash = p_trust_hash and a.phone = p_phone
    and d.last_used_at > v_now - interval '180 days';

  if v_trusted is not null then
    select count(*) filter (where created_at > v_now - interval '1 hour'), count(*)
    into v_hour, v_day from private.otp_requests
    where trusted_device_id = v_trusted and created_at > v_now - interval '1 day';
  else
    select count(*) filter (where created_at > v_now - interval '1 hour'), count(*)
    into v_hour, v_day from private.otp_requests
    where phone = p_phone and trusted_device_id is null and created_at > v_now - interval '1 day';
    select count(*) into v_device from private.otp_requests
    where device_hash = p_device_hash and trusted_device_id is null
      and created_at > v_now - interval '1 hour';
  end if;
  if v_hour >= 5 or v_day >= 10 or v_device >= 5 then
    perform private.fail('otp_rate_limited');
  end if;

  -- Keep login traces no longer than the daily limit needs.
  delete from private.otp_requests where id in (
    select id from private.otp_requests where created_at < v_now - interval '1 day'
    limit 500 for update skip locked);
  delete from private.otp_codes where id in (
    select id from private.otp_codes where created_at < v_now - interval '1 day'
    limit 500 for update skip locked);

  insert into private.otp_requests (phone, device_hash, trusted_device_id, created_at)
  values (p_phone, p_device_hash, v_trusted, v_now);
  insert into private.otp_codes (phone, code_hash, trusted_device_id, expires_at, created_at)
  values (p_phone, p_code_hash, v_trusted, v_now + interval '5 minutes', v_now)
  returning id into v_id;
  return v_id;
end $$;

-- A failure returns null instead of raising, because raising would undo the count of
-- wrong tries.
create function app.otp_verify(p_challenge uuid, p_code_hash text, p_new_trust_hash text) returns uuid
language plpgsql security definer set search_path = ''
as $$
declare
  v_code private.otp_codes;
  v_account uuid;
  v_now timestamptz;
begin
  perform private.require_text(p_code_hash, p_new_trust_hash);
  select * into v_code from private.otp_codes where id = p_challenge for update;
  v_now := clock_timestamp();
  if not found or v_code.used_at is not null or v_code.wrong_tries >= 3 or v_code.expires_at <= v_now then
    return null;
  end if;
  if v_code.code_hash <> p_code_hash then
    update private.otp_codes set wrong_tries = wrong_tries + 1 where id = v_code.id;
    return null;
  end if;
  update private.otp_codes set used_at = v_now where id = v_code.id;
  -- The update also locks the account, so the limit of 5 devices holds in parallel.
  insert into private.accounts (phone) values (v_code.phone)
  on conflict (phone) do update set phone = excluded.phone
  returning id into v_account;

  -- A known device keeps its row, and so its hourly count, but gets a new token.
  update private.trusted_devices set trust_hash = p_new_trust_hash, last_used_at = v_now
  where id = v_code.trusted_device_id and account_id = v_account;
  if not found then
    insert into private.trusted_devices (account_id, trust_hash, last_used_at)
    values (v_account, p_new_trust_hash, v_now);
  end if;
  delete from private.trusted_devices where account_id = v_account and id not in (
    select id from private.trusted_devices where account_id = v_account
    order by last_used_at desc, id limit 5);
  return v_account;
end $$;

create function app.session_create(p_account uuid, p_refresh_hash text, p_device_hash text)
returns table (session_id uuid, generation int)
language plpgsql security definer set search_path = ''
as $$
begin
  perform private.require_text(p_refresh_hash, p_device_hash);
  if not exists (select 1 from private.accounts where id = p_account) then
    perform private.fail('unauthenticated');
  end if;
  return query
  insert into private.sessions as s (account_id, refresh_hash, device_hash, expires_at)
  values (p_account, p_refresh_hash, p_device_hash, now() + interval '60 days')
  returning s.id, s.generation;
end $$;

-- Exchange a refresh token. If the answer got lost, the app still has only the old token:
-- that one works again until the app is known to have the replacement, and for 24 hours
-- from its first exchange at most. The unused replacement then dies. Any other reuse
-- means a token was copied, so the session ends. That returns no row instead of raising,
-- so that it persists.
create function app.session_rotate(p_old_hash text, p_new_hash text)
returns table (session_id uuid, account_id uuid, generation int)
language plpgsql security definer set search_path = ''
as $$
#variable_conflict use_column
declare
  v_id uuid;
  v_session private.sessions;
  v_now timestamptz;
  v_recovery boolean;
begin
  perform private.require_text(p_old_hash, p_new_hash);
  if p_old_hash = p_new_hash then perform private.fail('validation_failed'); end if;

  select s.id into v_id from private.sessions s where s.refresh_hash = p_old_hash;
  if v_id is null then
    select u.session_id into v_id from private.used_refresh_hashes u where u.refresh_hash = p_old_hash;
  end if;
  if v_id is null then return; end if;

  -- Read again under the lock: a parallel call may have used the token meanwhile.
  select * into v_session from private.sessions s where s.id = v_id for update;
  v_now := clock_timestamp();
  if v_session.revoked_at is not null or v_session.expires_at <= v_now then return; end if;
  v_recovery := v_session.refresh_hash <> p_old_hash;
  if v_recovery and not coalesce(v_session.replaced_hash = p_old_hash and not v_session.received
                                 and v_session.replaced_at > v_now - interval '24 hours', false) then
    update private.sessions s set revoked_at = v_now where s.id = v_id;
    return;
  end if;

  delete from private.used_refresh_hashes u
  where u.session_id = v_id and u.used_at < v_now - interval '60 days';
  -- Retires the token itself, or the unused replacement when recovering.
  insert into private.used_refresh_hashes (refresh_hash, session_id, used_at)
  values (v_session.refresh_hash, v_id, v_now);
  update private.sessions s
  set refresh_hash = p_new_hash, generation = s.generation + 1, received = false,
      replaced_hash = p_old_hash,
      replaced_at = case when v_recovery then s.replaced_at else v_now end,
      expires_at = v_now + interval '60 days'
  where s.id = v_id;
  return query select v_id, v_session.account_id, v_session.generation + 1;
end $$;

-- Runs on every request. An access token of the newest generation proves that the app got
-- the answer, so the old refresh token stops working. That is written once per generation.
create function app.session_active(p_session uuid, p_generation int) returns boolean
language sql volatile security definer set search_path = ''
as $$
  update private.sessions set received = true
  where id = p_session and generation = p_generation and not received
    and revoked_at is null and expires_at > now();
  select exists (select 1 from private.sessions
                 where id = p_session and p_generation between 1 and generation
                   and revoked_at is null and expires_at > now())
$$;

create function app.session_revoke(p_session uuid) returns void
language sql security definer set search_path = ''
as $$ update private.sessions set revoked_at = now() where id = p_session and revoked_at is null $$;

create function app.session_revoke_all(p_account uuid) returns void
language sql security definer set search_path = ''
as $$
  update private.sessions set revoked_at = now() where account_id = p_account and revoked_at is null
$$;

grant execute on function
  app.otp_create(text, text, text, text), app.otp_verify(uuid, text, text),
  app.session_create(uuid, text, text), app.session_rotate(text, text),
  app.session_active(uuid, int), app.session_revoke(uuid), app.session_revoke_all(uuid)
to kisan_api;
