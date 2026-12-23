-- Tables, constraints and indexes.
-- created_at keeps milliseconds only, so a list cursor survives a JavaScript Date.

create table private.accounts (
  id uuid primary key default gen_random_uuid(),
  phone text not null unique check (phone ~ '^\+9779[0-9]{9}$'),
  created_at timestamptz(3) not null default now()
);

-- Devices that have signed in. Their codes have a limit of their own, so strangers
-- who use up a phone's codes cannot keep its owner out.
create table private.trusted_devices (
  id uuid primary key default gen_random_uuid(),
  account_id uuid not null references private.accounts (id),
  trust_hash text not null unique,
  last_used_at timestamptz not null
);
create index trusted_devices_account_idx on private.trusted_devices (account_id, last_used_at);

-- One row is one login challenge.
create table private.otp_codes (
  id uuid primary key default gen_random_uuid(),
  phone text not null,
  code_hash text not null,
  trusted_device_id uuid, -- no foreign key: the device may be forgotten meanwhile
  wrong_tries int not null default 0,
  used_at timestamptz,
  expires_at timestamptz not null,
  created_at timestamptz not null
);
create index otp_codes_created_idx on private.otp_codes (created_at);

create table private.otp_requests (
  id bigint generated always as identity primary key,
  phone text not null,
  device_hash text not null,
  trusted_device_id uuid,
  created_at timestamptz not null
);
create index otp_requests_phone_idx on private.otp_requests (phone, created_at) where trusted_device_id is null;
create index otp_requests_device_idx on private.otp_requests (device_hash, created_at) where trusted_device_id is null;
create index otp_requests_trusted_idx on private.otp_requests (trusted_device_id, created_at);
create index otp_requests_created_idx on private.otp_requests (created_at);

create table private.sessions (
  id uuid primary key default gen_random_uuid(),
  account_id uuid not null references private.accounts (id),
  refresh_hash text not null unique,
  generation int not null default 1,       -- rises with every new refresh_hash
  replaced_hash text,                      -- the token that refresh_hash was given for
  replaced_at timestamptz,                 -- when that token was first exchanged
  received boolean not null default true,  -- whether the app is known to have refresh_hash
  device_hash text not null,
  expires_at timestamptz not null,
  revoked_at timestamptz,
  created_at timestamptz not null default now()
);
create index sessions_account_idx on private.sessions (account_id);

-- Refresh tokens that were replaced or revoked, so that reuse can be noticed.
create table private.used_refresh_hashes (
  refresh_hash text primary key,
  session_id uuid not null references private.sessions (id) on delete cascade,
  used_at timestamptz not null default now()
);
create index used_refresh_hashes_session_idx on private.used_refresh_hashes (session_id, used_at);

create table public.profiles (
  id uuid primary key references private.accounts (id),
  role text not null check (role in ('farmer', 'consumer', 'admin')),
  full_name text not null check (length(btrim(full_name)) > 0 and length(full_name) <= 80),
  phone text not null unique,
  district text not null check (length(btrim(district)) > 0 and length(district) <= 80),
  municipality text not null check (length(btrim(municipality)) > 0 and length(municipality) <= 80),
  language text not null default 'ne' check (language in ('ne', 'en')),
  is_suspended boolean not null default false,
  created_at timestamptz(3) not null default now()
);

create table public.produce_types (
  id int primary key,
  name_ne text not null unique,
  name_en text not null unique,
  category text not null check (category in ('leafy', 'root', 'fruiting', 'other')),
  icon_url text
);

create table public.listings (
  id uuid primary key default gen_random_uuid(),
  farmer_id uuid not null references public.profiles (id),
  produce_type_id int not null references public.produce_types (id),
  quantity_kg numeric(10,2) not null check (private.valid_amount(quantity_kg)),
  quantity_remaining_kg numeric(10,2) not null
    check (quantity_remaining_kg >= 0 and quantity_remaining_kg <= quantity_kg),
  price_per_kg numeric(10,2) not null check (private.valid_amount(price_per_kg)),
  photo_key text not null check (
    starts_with(photo_key, farmer_id::text || '/') and length(photo_key) <= 200
    and photo_key ~ '^[A-Za-z0-9._/-]+[A-Za-z0-9]$' and photo_key !~ '(\.\.|//)'),
  district text not null check (length(btrim(district)) > 0 and length(district) <= 80),
  municipality text not null check (length(btrim(municipality)) > 0 and length(municipality) <= 80),
  lat float8 check (lat between -90 and 90),
  lng float8 check (lng between -180 and 180),
  grid_lat float8 generated always as (private.snap(lat)) stored,
  grid_lng float8 generated always as (private.snap(lng)) stored,
  available_until date not null,
  -- closed: by the farmer. hidden: by the Kisan team only.
  status text not null default 'active' check (status in ('active', 'sold_out', 'closed', 'hidden')),
  created_at timestamptz(3) not null default now(),
  check ((lat is null) = (lng is null)),
  unique (id, farmer_id)
);
create index listings_feed_idx on public.listings (created_at desc, id desc) where status = 'active';
create index listings_farmer_idx on public.listings (farmer_id, created_at desc, id desc);
create index listings_produce_idx on public.listings (produce_type_id);
create index listings_photo_idx on public.listings (photo_key);

create table public.orders (
  id uuid primary key default gen_random_uuid(),
  listing_id uuid not null,
  consumer_id uuid not null references public.profiles (id),
  farmer_id uuid not null references public.profiles (id),
  quantity_kg numeric(10,2) not null check (private.valid_amount(quantity_kg)),
  price_per_kg numeric(10,2) not null check (private.valid_amount(price_per_kg)),
  subtotal numeric(14,2) generated always as (round(quantity_kg * price_per_kg, 2)) stored,
  service_fee numeric(10,2) not null default 0 check (service_fee >= 0),
  total numeric(14,2) generated always as (round(quantity_kg * price_per_kg, 2) + service_fee) stored,
  status public.order_status not null default 'requested',
  expires_at timestamptz(3) not null default now() + interval '24 hours',
  expiry_reported boolean not null default false, -- expire_orders has returned it
  listing_removed boolean not null default false,  -- cancelled because the listing was hidden
  removal_reported boolean not null default false, -- take_hidden_orders has returned it
  created_at timestamptz(3) not null default now(),
  updated_at timestamptz(3) not null default now(),
  check (consumer_id <> farmer_id),
  check (not listing_removed or status = 'cancelled'),
  -- An order can only name the farmer who owns the listing.
  foreign key (listing_id, farmer_id) references public.listings (id, farmer_id)
);
create unique index orders_one_open_request_idx
  on public.orders (listing_id, consumer_id) where status = 'requested';
create index orders_listing_idx on public.orders (listing_id, farmer_id);
create index orders_consumer_idx on public.orders (consumer_id, created_at desc, id desc);
create index orders_farmer_idx on public.orders (farmer_id, created_at desc, id desc);
create index orders_to_expire_idx on public.orders (expires_at)
  where status = 'requested' or (status = 'expired' and not expiry_reported);
create index orders_to_tell_removed_idx on public.orders (id) where listing_removed and not removal_reported;

create table public.reviews (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null unique references public.orders (id),
  farmer_id uuid not null references public.profiles (id),
  rating int not null check (rating between 1 and 5),
  comment text check (length(comment) <= 1000),
  created_at timestamptz(3) not null default now()
);
create index reviews_farmer_idx on public.reviews (farmer_id) include (rating);

create table public.reports (
  id uuid primary key default gen_random_uuid(),
  reporter_id uuid not null references public.profiles (id),
  target_type text not null check (target_type in ('listing', 'user')),
  target_id uuid not null,
  reason text not null check (length(btrim(reason)) > 0 and length(reason) <= 1000),
  status text not null default 'open' check (status in ('open', 'resolved', 'dismissed')),
  created_at timestamptz(3) not null default now()
);
create index reports_reporter_idx on public.reports (reporter_id);
create index reports_open_idx on public.reports (created_at) where status = 'open';

create table public.device_tokens (
  token text primary key check (length(token) between 1 and 1000),
  user_id uuid not null references public.profiles (id),
  session_id uuid not null references private.sessions (id) on delete cascade,
  platform text not null check (platform in ('android', 'ios')),
  updated_at timestamptz(3) not null default now()
);
create index device_tokens_user_idx on public.device_tokens (user_id);
create index device_tokens_session_idx on public.device_tokens (session_id);

-- No user id: this is for demand figures, not for following people.
create table public.search_events (
  id bigint generated always as identity primary key,
  produce_type_id int references public.produce_types (id),
  district text check (length(district) <= 80),
  event_type text not null check (event_type in ('search', 'view', 'request')),
  created_at timestamptz(3) not null default now()
);
create index search_events_demand_idx on public.search_events (produce_type_id, created_at);

-- Only the allowed status changes, and no change to what was agreed.
create function private.guard_order() returns trigger
language plpgsql set search_path = ''
as $$
begin
  if tg_op = 'INSERT' then
    if new.status <> 'requested' then perform private.fail('invalid_status'); end if;
    return new;
  end if;
  if (new.id, new.listing_id, new.consumer_id, new.farmer_id, new.quantity_kg, new.price_per_kg)
     is distinct from
     (old.id, old.listing_id, old.consumer_id, old.farmer_id, old.quantity_kg, old.price_per_kg) then
    perform private.fail('forbidden');
  end if;
  if new.status = old.status then return new; end if;
  if not (
       (old.status = 'requested' and new.status in ('accepted', 'declined', 'cancelled', 'expired'))
    or (old.status = 'accepted' and new.status = 'completed')) then
    perform private.fail('invalid_status');
  end if;
  new.updated_at := now();
  return new;
end $$;
create trigger guard_order before insert or update on public.orders
  for each row execute function private.guard_order();
