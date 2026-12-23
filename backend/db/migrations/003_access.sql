-- Row-level security on every table, and the few direct rights kisan_api has.
-- Everything else goes through functions. A table without a policy is closed.
-- Row-level security is not forced on the owner, because the functions run as the owner.

alter table private.accounts enable row level security;
alter table private.trusted_devices enable row level security;
alter table private.otp_codes enable row level security;
alter table private.otp_requests enable row level security;
alter table private.sessions enable row level security;
alter table private.used_refresh_hashes enable row level security;
alter table public.profiles enable row level security;
alter table public.produce_types enable row level security;
alter table public.listings enable row level security;
alter table public.orders enable row level security;
alter table public.reviews enable row level security;
alter table public.reports enable row level security;
alter table public.device_tokens enable row level security;
alter table public.search_events enable row level security;

grant execute on function app.current_user_id() to kisan_api;

grant select on public.profiles to kisan_api;
grant update (full_name, district, municipality, language) on public.profiles to kisan_api;
create policy profiles_read_own on public.profiles for select to kisan_api
  using (id = (select app.current_user_id()));
create policy profiles_update_own on public.profiles for update to kisan_api
  using (id = (select app.current_user_id())) with check (id = (select app.current_user_id()));

grant select on public.produce_types to kisan_api;
create policy produce_types_read on public.produce_types for select to kisan_api
  using ((select app.current_user_id()) is not null);

-- No lat, lng or grid columns. Other people's listings come from the feed functions.
grant select (id, farmer_id, produce_type_id, quantity_kg, quantity_remaining_kg, price_per_kg,
              photo_key, district, municipality, available_until, status, created_at)
  on public.listings to kisan_api;
create policy listings_read_own on public.listings for select to kisan_api
  using (farmer_id = (select app.current_user_id()));

-- Registering a token goes through app.register_device_token; removing the own one is direct.
grant select, delete on public.device_tokens to kisan_api;
create policy device_tokens_read_own on public.device_tokens for select to kisan_api
  using (user_id = (select app.current_user_id()));
create policy device_tokens_delete_own on public.device_tokens for delete to kisan_api
  using (user_id = (select app.current_user_id()));

-- Policies without a grant: kisan_api cannot touch these tables directly today,
-- and a later grant would still show people only their own rows.
create policy orders_read_own on public.orders for select to kisan_api
  using ((select app.current_user_id()) in (consumer_id, farmer_id));
create policy reports_read_own on public.reports for select to kisan_api
  using (reporter_id = (select app.current_user_id()));

-- Suspended people cannot edit their profile either.
-- Without a signed-in user (the owner at work) this does nothing.
create function private.guard_suspended() returns trigger
language plpgsql security definer set search_path = ''
as $$
begin
  if exists (select 1 from public.profiles
             where id = app.current_user_id() and is_suspended) then
    perform private.fail('suspended');
  end if;
  return new;
end $$;
create trigger guard_suspended before update on public.profiles
  for each row execute function private.guard_suspended();

-- However a session is ended, its phone stops getting notifications.
create function private.forget_device_tokens() returns trigger
language plpgsql security definer set search_path = ''
as $$
begin
  delete from public.device_tokens where session_id = new.id;
  return null;
end $$;
create trigger forget_device_tokens after update of revoked_at on private.sessions
  for each row when (new.revoked_at is not null) execute function private.forget_device_tokens();
