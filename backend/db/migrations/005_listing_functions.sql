-- Profiles, listings and the feed.

-- The signed-in, not suspended user, with the given role if one is named.
create function private.require_writer(p_role text default null) returns public.profiles
language plpgsql stable set search_path = ''
as $$
declare
  v_me public.profiles;
begin
  if app.current_user_id() is null then perform private.fail('unauthenticated'); end if;
  select * into v_me from public.profiles where id = app.current_user_id();
  if not found then perform private.fail('profile_required'); end if;
  if v_me.is_suspended then perform private.fail('suspended'); end if;
  if p_role is not null and v_me.role <> p_role then perform private.fail('wrong_role'); end if;
  return v_me;
end $$;

create function private.require_user() returns uuid
language plpgsql stable set search_path = ''
as $$
begin
  if app.current_user_id() is null then perform private.fail('unauthenticated'); end if;
  return app.current_user_id();
end $$;

create function private.valid_label(p_value text) returns boolean
language sql immutable set search_path = ''
as $$ select coalesce(length(btrim(p_value)) > 0 and length(p_value) <= 80, false) $$;

create function app.create_profile(
  p_role text, p_full_name text, p_district text, p_municipality text, p_language text)
returns public.profiles
language plpgsql security definer set search_path = ''
as $$
declare
  v_me uuid := private.require_user();
  v_phone text;
  v_row public.profiles;
begin
  select phone into v_phone from private.accounts where id = v_me;
  if not found then perform private.fail('unauthenticated'); end if;
  if not coalesce(p_role in ('farmer', 'consumer') and p_language in ('ne', 'en'), false)
     or not (private.valid_label(p_full_name) and private.valid_label(p_district)
             and private.valid_label(p_municipality)) then
    perform private.fail('validation_failed');
  end if;
  insert into public.profiles (id, role, full_name, phone, district, municipality, language)
  values (v_me, p_role, btrim(p_full_name), v_phone, btrim(p_district), btrim(p_municipality), p_language)
  on conflict do nothing
  returning * into v_row;
  if v_row.id is null then perform private.fail('profile_exists'); end if;
  return v_row;
end $$;

create function app.create_listing(
  p_id uuid, p_produce_type_id int, p_quantity_kg numeric, p_price_per_kg numeric, p_photo_key text,
  p_district text, p_municipality text, p_lat float8, p_lng float8, p_available_until date)
returns uuid
language plpgsql security definer set search_path = ''
as $$
declare
  v_me uuid;
  v_owner uuid;
begin
  v_me := (private.require_writer('farmer')).id;
  if p_id is null then perform private.fail('validation_failed'); end if;
  -- One write at a time per farmer, so the daily limit and retries hold in parallel.
  perform 1 from public.profiles where id = v_me for no key update;

  -- A retry succeeds even if it arrives days later or after the daily limit.
  select farmer_id into v_owner from public.listings where id = p_id;
  if v_owner = v_me then return p_id; end if;
  if v_owner is not null then perform private.fail('forbidden'); end if;

  if not (private.valid_amount(p_quantity_kg) and private.valid_amount(p_price_per_kg)
          and private.valid_label(p_district) and private.valid_label(p_municipality))
     or (p_lat is null) <> (p_lng is null)
     or not coalesce(p_lat between -90 and 90 and p_lng between -180 and 180, p_lat is null)
     or not coalesce(p_available_until between private.today() and private.today() + 365, false)
     or not exists (select 1 from public.produce_types where id = p_produce_type_id)
     or not coalesce(starts_with(p_photo_key, v_me::text || '/') and length(p_photo_key) <= 200
                     and p_photo_key ~ '^[A-Za-z0-9._/-]+[A-Za-z0-9]$'
                     and p_photo_key !~ '(\.\.|//)', false)
     -- A photo the Kisan team took down does not come back in a new listing.
     or exists (select 1 from public.listings where photo_key = p_photo_key and status = 'hidden') then
    perform private.fail('validation_failed');
  end if;
  if (select count(*) from public.listings
      where farmer_id = v_me and created_at > now() - interval '24 hours') >= 20 then
    perform private.fail('rate_limited');
  end if;

  insert into public.listings (id, farmer_id, produce_type_id, quantity_kg, quantity_remaining_kg,
    price_per_kg, photo_key, district, municipality, lat, lng, available_until)
  values (p_id, v_me, p_produce_type_id, p_quantity_kg, p_quantity_kg,
    p_price_per_kg, p_photo_key, btrim(p_district), btrim(p_municipality), p_lat, p_lng, p_available_until)
  on conflict (id) do nothing;
  if not found then perform private.fail('forbidden'); end if;
  return p_id;
end $$;

create function app.close_listing(p_id uuid) returns void
language plpgsql security definer set search_path = ''
as $$
declare
  v_me uuid;
begin
  v_me := (private.require_writer('farmer')).id;
  -- A listing hidden by the Kisan team stays hidden.
  update public.listings set status = case when status = 'hidden' then 'hidden' else 'closed' end
  where id = p_id and farmer_id = v_me;
  if not found then perform private.fail('not_found'); end if;
end $$;

create type app.feed_row as (
  id uuid, produce_type_id int, name_ne text, name_en text, category text, photo_key text,
  quantity_remaining_kg numeric, price_per_kg numeric, district text, municipality text,
  distance_km float8, available_until date, status text, farmer_id uuid, farmer_name text,
  farmer_rating float8, farmer_review_count int, created_at timestamptz);

create function private.feed_row(
  l public.listings, p public.produce_types, f public.profiles, p_distance float8)
returns app.feed_row
language sql stable set search_path = ''
as $$
  select row(l.id, p.id, p.name_ne, p.name_en, p.category, l.photo_key,
    l.quantity_remaining_kg, l.price_per_kg, l.district, l.municipality,
    round(p_distance::numeric, 1)::float8, l.available_until, l.status, f.id, f.full_name,
    round(avg(r.rating), 1)::float8, count(r.id)::int, l.created_at::timestamptz)::app.feed_row
  from public.reviews r where r.farmer_id = f.id
$$;

create function app.browse_listings(
  p_query text, p_category text, p_lat float8, p_lng float8, p_radius_km int,
  p_before timestamptz, p_before_id uuid, p_limit int)
returns setof app.feed_row
language plpgsql stable security definer set search_path = ''
as $$
declare
  v_pattern text;
begin
  perform private.require_user();
  if (p_lat is null) <> (p_lng is null)
     or not coalesce(p_lat between -90 and 90 and p_lng between -180 and 180, p_lat is null)
     or (p_radius_km is not null and (p_lat is null or p_radius_km not between 1 and 500))
     or (p_category is not null and p_category not in ('leafy', 'root', 'fruiting', 'other'))
     or length(p_query) > 100 then
    perform private.fail('validation_failed');
  end if;
  if btrim(p_query) <> '' then
    -- Take %, _ and \ literally.
    v_pattern := '%' || regexp_replace(btrim(p_query), '([\\%_])', '\\\1', 'g') || '%';
  end if;

  return query
  select r.*
  from (
    select l as listing, p as produce, f as farmer, dist.km
    from public.listings l
    join public.produce_types p on p.id = l.produce_type_id
    join public.profiles f on f.id = l.farmer_id
    -- Always the snapped position, for the shown distance and the filter alike.
    cross join lateral (select private.distance_km(p_lat, p_lng, l.grid_lat, l.grid_lng) as km) dist
    where l.status = 'active' and l.quantity_remaining_kg > 0
      and l.available_until >= private.today() and not f.is_suspended
      and (p_category is null or p.category = p_category)
      and (v_pattern is null or p.name_ne ilike v_pattern or p.name_en ilike v_pattern)
      and (p_radius_km is null or dist.km <= p_radius_km)
      and (p_before is null or l.created_at < p_before
           or (l.created_at = p_before and l.id < p_before_id))
    order by l.created_at desc, l.id desc
    limit private.page_size(p_limit)
  ) d
  cross join lateral private.feed_row(d.listing, d.produce, d.farmer, d.km) r
  order by r.created_at desc, r.id desc;
end $$;

-- One listing by id. Closed and hidden ones, and those of suspended farmers, only for their owner.
create function app.get_listing(p_id uuid) returns setof app.feed_row
language plpgsql stable security definer set search_path = ''
as $$
declare
  v_me uuid := private.require_user();
begin
  return query
  select r.*
  from public.listings l
  join public.produce_types p on p.id = l.produce_type_id
  join public.profiles f on f.id = l.farmer_id
  cross join lateral private.feed_row(l, p, f, null) r
  where l.id = p_id and (l.farmer_id = v_me or (l.status in ('active', 'sold_out') and not f.is_suspended));
  if not found then perform private.fail('not_found'); end if;
end $$;

create function app.my_listings(p_before timestamptz, p_before_id uuid, p_limit int)
returns table (
  id uuid, produce_type_id int, name_ne text, name_en text, photo_key text, quantity_kg numeric,
  quantity_remaining_kg numeric, price_per_kg numeric, available_until date, status text,
  pending_requests int, created_at timestamptz)
language plpgsql stable security definer set search_path = ''
as $$
#variable_conflict use_column
declare
  v_me uuid := private.require_user();
begin
  return query
  select l.id, p.id, p.name_ne, p.name_en, l.photo_key, l.quantity_kg,
    l.quantity_remaining_kg, l.price_per_kg, l.available_until, l.status,
    (select count(*)::int from public.orders o
     where o.listing_id = l.id and o.status = 'requested' and o.expires_at > now()),
    l.created_at::timestamptz
  from public.listings l
  join public.produce_types p on p.id = l.produce_type_id
  where l.farmer_id = v_me
    and (p_before is null or l.created_at < p_before or (l.created_at = p_before and l.id < p_before_id))
  order by l.created_at desc, l.id desc
  limit private.page_size(p_limit);
end $$;

-- For showing a photo to anyone, signed in or not. One hidden listing is enough to take
-- its photo down everywhere. A closed listing keeps it, because orders still show it.
create function app.photo_visible(p_key text) returns boolean
language sql stable security definer set search_path = ''
as $$
  select p_key is not null and not exists (
    select 1 from public.listings l join public.profiles f on f.id = l.farmer_id
    where l.photo_key = p_key and (l.status = 'hidden' or f.is_suspended))
$$;

-- Ties a push token to the session of the signed-in user, on this phone.
create function app.register_device_token(p_session uuid, p_token text, p_platform text) returns void
language plpgsql security definer set search_path = ''
as $$
declare
  v_me uuid;
begin
  v_me := (private.require_writer()).id;
  if not coalesce(length(btrim(p_token)) > 0 and length(p_token) <= 1000
                  and p_platform in ('android', 'ios'), false) then
    perform private.fail('validation_failed');
  end if;
  perform 1 from public.profiles where id = v_me for no key update;
  -- The lock makes a parallel sign-out wait, and then remove this token too.
  perform 1 from private.sessions
  where id = p_session and account_id = v_me and revoked_at is null and expires_at > clock_timestamp()
  for share;
  if not found then perform private.fail('unauthenticated'); end if;

  insert into public.device_tokens (token, user_id, session_id, platform, updated_at)
  values (p_token, v_me, p_session, p_platform, clock_timestamp())
  on conflict (token) do update
  set user_id = excluded.user_id, session_id = excluded.session_id,
      platform = excluded.platform, updated_at = excluded.updated_at;
  delete from public.device_tokens d using private.sessions s
  where d.user_id = v_me and s.id = d.session_id and s.expires_at <= now();
  delete from public.device_tokens where user_id = v_me and token not in (
    select token from public.device_tokens where user_id = v_me
    order by updated_at desc, token = p_token desc limit 10);
end $$;

grant execute on function
  app.create_profile(text, text, text, text, text),
  app.create_listing(uuid, int, numeric, numeric, text, text, text, float8, float8, date),
  app.close_listing(uuid), app.photo_visible(text), app.register_device_token(uuid, text, text),
  app.browse_listings(text, text, float8, float8, int, timestamptz, uuid, int),
  app.get_listing(uuid), app.my_listings(timestamptz, uuid, int)
to kisan_api;
