-- Schemas, the limited API role, and small shared helpers.

do $$
begin
  if not exists (select 1 from pg_catalog.pg_roles where rolname = 'kisan_api') then
    -- No password here: migrate.mjs sets it from KISAN_API_PASSWORD.
    create role kisan_api login nocreatedb nocreaterole noinherit;
  end if;
  if exists (select 1 from pg_catalog.pg_roles
             where rolname = 'kisan_api' and (rolsuper or rolbypassrls or rolcreaterole or rolcreatedb)) then
    raise exception 'role kisan_api has more rights than it may have';
  end if;
  execute format('revoke all on database %I from public', current_database());
  execute format('grant connect on database %I to kisan_api', current_database());
end $$;

alter role kisan_api set statement_timeout = '15s';
alter role kisan_api set lock_timeout = '5s';
alter role kisan_api set idle_in_transaction_session_timeout = '30s';

-- Functions are closed unless a migration opens them.
alter default privileges revoke execute on functions from public;

revoke all on schema public from public;
create schema app;
create schema private;
grant usage on schema public, app to kisan_api;

create type public.order_status as enum
  ('requested', 'accepted', 'declined', 'expired', 'completed', 'cancelled');

-- The signed-in account, set by the API at the start of each transaction.
create function app.current_user_id() returns uuid
language sql stable set search_path = ''
as $$ select nullif(current_setting('app.user_id', true), '')::uuid $$;

-- Business errors: the message is a code from docs/api-contract.md.
create function private.fail(p_code text) returns void
language plpgsql set search_path = ''
as $$ begin raise exception using errcode = 'P0001', message = p_code; end $$;

create function private.today() returns date
language sql stable set search_path = ''
as $$ select (now() at time zone 'Asia/Kathmandu')::date $$;

-- Snap to a 0.05 degree grid (about 5 km), so distances never lead to a farm.
create function private.snap(p_degrees float8) returns float8
language sql immutable set search_path = ''
as $$ select round(p_degrees / 0.05) * 0.05 $$;

create function private.distance_km(p_lat1 float8, p_lng1 float8, p_lat2 float8, p_lng2 float8)
returns float8
language sql immutable strict set search_path = '' -- strict: least() would turn null into the far side of the earth
as $$
  select 6371 * 2 * asin(least(1, sqrt(
    power(sin(radians(p_lat2 - p_lat1) / 2), 2)
    + cos(radians(p_lat1)) * cos(radians(p_lat2)) * power(sin(radians(p_lng2 - p_lng1) / 2), 2))))
$$;

-- True for a positive amount up to 100 000 with at most two decimals. NaN fails.
create function private.valid_amount(p_value numeric) returns boolean
language sql immutable set search_path = ''
as $$ select coalesce(p_value > 0 and p_value <= 100000 and p_value = round(p_value, 2), false) $$;

-- The API sends limit + 1 to learn whether another page exists, hence 51.
create function private.page_size(p_limit int) returns int
language sql immutable set search_path = ''
as $$ select least(greatest(coalesce(p_limit, 20), 1), 51) $$;
