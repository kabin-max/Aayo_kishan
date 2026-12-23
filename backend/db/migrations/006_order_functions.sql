-- Buy requests and what follows from them.
-- Lock order everywhere: own profile, listing, order. Hiding a listing also locks the
-- listing first and its orders second. The jobs skip locked orders and never wait.

-- p_id is made by the app, so that a retry gets the same order.
create function app.request_order(p_id uuid, p_listing uuid, p_quantity_kg numeric) returns uuid
language plpgsql security definer set search_path = ''
as $$
declare
  v_me public.profiles;
  v_listing public.listings;
  v_owner uuid;
begin
  v_me := private.require_writer('consumer');
  if p_id is null then perform private.fail('validation_failed'); end if;
  -- One request at a time per consumer, so the limits hold in parallel.
  perform 1 from public.profiles where id = v_me.id for no key update;

  select consumer_id into v_owner from public.orders where id = p_id;
  if v_owner = v_me.id then return p_id; end if;
  if v_owner is not null then perform private.fail('not_found'); end if;
  if p_listing is null or not private.valid_amount(p_quantity_kg) then
    perform private.fail('validation_failed');
  end if;

  select * into v_listing from public.listings where id = p_listing for share;
  if not found then perform private.fail('not_found'); end if;
  if v_listing.status <> 'active' or v_listing.available_until < private.today()
     or (select is_suspended from public.profiles where id = v_listing.farmer_id) then
    perform private.fail('listing_unavailable');
  end if;

  -- An overdue request must not block a new one before the job has run. The job still
  -- returns it, because expiry_reported stays false.
  update public.orders set status = 'expired'
  where listing_id = p_listing and consumer_id = v_me.id
    and status = 'requested' and expires_at <= clock_timestamp();
  if exists (select 1 from public.orders
             where listing_id = p_listing and consumer_id = v_me.id and status = 'requested') then
    perform private.fail('duplicate_request');
  end if;
  if (select count(*) from public.orders
      where consumer_id = v_me.id and created_at > now() - interval '24 hours') >= 30 then
    perform private.fail('rate_limited');
  end if;
  if p_quantity_kg > v_listing.quantity_remaining_kg then
    perform private.fail('insufficient_stock');
  end if;

  insert into public.orders (id, listing_id, consumer_id, farmer_id, quantity_kg, price_per_kg)
  values (p_id, p_listing, v_me.id, v_listing.farmer_id, p_quantity_kg, v_listing.price_per_kg)
  on conflict (id) do nothing;
  if not found then perform private.fail('not_found'); end if; -- someone else took the id just now
  insert into public.search_events (produce_type_id, district, event_type)
  values (v_listing.produce_type_id, v_me.district, 'request');
  return p_id;
end $$;

-- An overdue request is expired, whether or not the job has run.
create function private.effective_status(o public.orders) returns public.order_status
language sql stable set search_path = ''
as $$
  select case when o.status = 'requested' and o.expires_at <= clock_timestamp()
              then 'expired'::public.order_status else o.status end
$$;

-- Lock an order for the party that may act on it, and check its status.
-- Strangers get not_found, so they cannot learn that the order exists.
create function private.take_order(p_order uuid, p_actor text, p_expected public.order_status)
returns public.orders
language plpgsql set search_path = ''
as $$
declare
  v_me uuid;
  v_order public.orders;
begin
  v_me := (private.require_writer()).id;
  select * into v_order from public.orders where id = p_order for update;
  if not found or v_me not in (v_order.consumer_id, v_order.farmer_id) then
    perform private.fail('not_found');
  end if;
  if v_me <> (case p_actor when 'farmer' then v_order.farmer_id else v_order.consumer_id end) then
    perform private.fail('forbidden');
  end if;
  if private.effective_status(v_order) <> p_expected then
    perform private.fail(case private.effective_status(v_order)
                         when 'expired' then 'order_expired' else 'invalid_status' end);
  end if;
  return v_order;
end $$;

create function app.accept_order(p_order uuid) returns void
language plpgsql security definer set search_path = ''
as $$
declare
  v_listing public.listings;
  v_order public.orders;
begin
  perform private.require_writer();
  -- The listing first. Only its farmer may hold this lock; the rest is checked below.
  select l.* into v_listing from public.listings l
  where l.id = (select o.listing_id from public.orders o where o.id = p_order)
    and l.farmer_id = app.current_user_id()
  for update;
  v_order := private.take_order(p_order, 'farmer', 'requested');
  -- Hiding cancels waiting requests, so this is a second line of defence.
  if v_listing.status = 'hidden' then perform private.fail('listing_unavailable'); end if;
  if v_listing.quantity_remaining_kg < v_order.quantity_kg then
    perform private.fail('insufficient_stock');
  end if;
  update public.listings
  set quantity_remaining_kg = quantity_remaining_kg - v_order.quantity_kg,
      -- A closed listing stays closed.
      status = case when status = 'active' and quantity_remaining_kg = v_order.quantity_kg
                    then 'sold_out' else status end
  where id = v_listing.id;
  update public.orders set status = 'accepted' where id = p_order;
end $$;

create function app.decline_order(p_order uuid) returns void
language plpgsql security definer set search_path = ''
as $$
begin
  perform private.take_order(p_order, 'farmer', 'requested');
  update public.orders set status = 'declined' where id = p_order;
end $$;

create function app.cancel_order(p_order uuid) returns void
language plpgsql security definer set search_path = ''
as $$
begin
  perform private.take_order(p_order, 'consumer', 'requested');
  update public.orders set status = 'cancelled' where id = p_order;
end $$;

create function app.complete_order(p_order uuid) returns void
language plpgsql security definer set search_path = ''
as $$
begin
  perform private.take_order(p_order, 'farmer', 'accepted');
  update public.orders set status = 'completed' where id = p_order;
end $$;

-- When the Kisan team hides a listing, its waiting requests are cancelled with it.
-- Overdue ones are left for expire_orders, and accepted orders stay.
create function private.cancel_hidden_requests() returns trigger
language plpgsql security definer set search_path = ''
as $$
begin
  -- With an older snapshot, a request sent just before would be missed.
  if current_setting('transaction_isolation') <> 'read committed' then
    raise exception 'hide listings in a READ COMMITTED transaction';
  end if;
  update public.orders set status = 'cancelled', listing_removed = true
  where listing_id = new.id and status = 'requested' and expires_at > clock_timestamp();
  return null;
end $$;
create trigger cancel_hidden_requests after update on public.listings
  for each row when (new.status = 'hidden' and old.status <> 'hidden')
  execute function private.cancel_hidden_requests();

create type app.order_row as (
  id uuid, listing_id uuid, status text, produce_type_id int, name_ne text, name_en text,
  photo_key text, quantity_kg numeric, price_per_kg numeric, subtotal numeric, service_fee numeric,
  total numeric, expires_at timestamptz, created_at timestamptz, updated_at timestamptz,
  counterpart_id uuid, counterpart_name text, counterpart_municipality text,
  counterpart_district text, pickup_municipality text, pickup_district text, reviewed boolean);

create function private.order_rows(
  p_me uuid, p_id uuid, p_before timestamptz, p_before_id uuid, p_limit int)
returns setof app.order_row
language sql stable set search_path = ''
as $$
  select o.id, o.listing_id, private.effective_status(o)::text, p.id, p.name_ne, p.name_en,
    l.photo_key, o.quantity_kg, o.price_per_kg, o.subtotal, o.service_fee,
    o.total, o.expires_at::timestamptz, o.created_at::timestamptz, o.updated_at::timestamptz,
    c.id, c.full_name, c.municipality, c.district, l.municipality, l.district,
    exists (select 1 from public.reviews r where r.order_id = o.id)
  from public.orders o
  join public.listings l on l.id = o.listing_id
  join public.produce_types p on p.id = l.produce_type_id
  join public.profiles c on c.id = case when o.farmer_id = p_me then o.consumer_id else o.farmer_id end
  where p_me in (o.consumer_id, o.farmer_id)
    and (p_id is null or o.id = p_id)
    and (p_before is null or o.created_at < p_before or (o.created_at = p_before and o.id < p_before_id))
  order by o.created_at desc, o.id desc
  limit p_limit
$$;

create function app.my_orders(p_before timestamptz, p_before_id uuid, p_limit int)
returns setof app.order_row
language sql stable security definer set search_path = ''
as $$
  select * from private.order_rows(
    private.require_user(), null, p_before, p_before_id, private.page_size(p_limit))
$$;

create function app.get_order(p_id uuid) returns setof app.order_row
language plpgsql stable security definer set search_path = ''
as $$
begin
  if p_id is null then perform private.fail('not_found'); end if;
  return query select * from private.order_rows(private.require_user(), p_id, null, null, 1);
  if not found then perform private.fail('not_found'); end if;
end $$;

-- The only way to another person's phone number or a farm's exact position.
-- A suspended caller gets nothing.
create function app.get_order_contact(p_order uuid)
returns table (phone text, lat float8, lng float8)
language sql stable security definer set search_path = ''
as $$
  select other.phone,
         case when me.id = o.consumer_id then l.lat end,
         case when me.id = o.consumer_id then l.lng end
  from public.orders o
  join public.profiles me on me.id = app.current_user_id() and not me.is_suspended
  join public.profiles other
    on other.id = case when me.id = o.farmer_id then o.consumer_id else o.farmer_id end
  join public.listings l on l.id = o.listing_id
  where o.id = p_order and o.status = 'accepted' and me.id in (o.consumer_id, o.farmer_id)
$$;

create function app.create_review(p_order uuid, p_rating int, p_comment text) returns uuid
language plpgsql security definer set search_path = ''
as $$
declare
  v_order public.orders;
  v_id uuid;
begin
  if not coalesce(p_rating between 1 and 5, false) or length(p_comment) > 1000 then
    perform private.fail('validation_failed');
  end if;
  v_order := private.take_order(p_order, 'consumer', 'completed');
  insert into public.reviews (order_id, farmer_id, rating, comment)
  values (p_order, v_order.farmer_id, p_rating, nullif(btrim(p_comment), ''))
  on conflict (order_id) do nothing
  returning id into v_id;
  if v_id is null then perform private.fail('already_reviewed'); end if;
  return v_id;
end $$;

create function app.create_report(p_target_type text, p_target_id uuid, p_reason text) returns uuid
language plpgsql security definer set search_path = ''
as $$
declare
  v_me uuid;
  v_id uuid;
begin
  v_me := (private.require_writer()).id;
  if not coalesce(p_target_type in ('listing', 'user') and p_target_id <> v_me
                  and length(btrim(p_reason)) > 0 and length(p_reason) <= 1000, false) then
    perform private.fail('validation_failed');
  end if;
  if not exists (select 1 from public.listings where p_target_type = 'listing' and id = p_target_id)
     and not exists (select 1 from public.profiles where p_target_type = 'user' and id = p_target_id) then
    perform private.fail('not_found');
  end if;
  insert into public.reports (reporter_id, target_type, target_id, reason)
  values (v_me, p_target_type, p_target_id, btrim(p_reason)) returning id into v_id;
  return v_id;
end $$;

create function app.log_event(p_type text, p_produce_type_id int, p_district text) returns void
language plpgsql security definer set search_path = ''
as $$
begin
  perform private.require_writer();
  if not coalesce(p_type in ('search', 'view'), false) or length(p_district) > 80
     or (p_produce_type_id is not null
         and not exists (select 1 from public.produce_types where id = p_produce_type_id)) then
    perform private.fail('validation_failed');
  end if;
  insert into public.search_events (produce_type_id, district, event_type)
  values (p_produce_type_id, nullif(btrim(p_district), ''), p_type);
end $$;

-- For the scheduled job: expires overdue requests, and returns every expired order once,
-- also those that request_order expired. Rows in use are skipped until the next run, so
-- two jobs at once never return the same order.
create function app.expire_orders() returns setof uuid
language sql security definer set search_path = ''
as $$
  with due as materialized (
    select id from public.orders
    where (status = 'requested' or (status = 'expired' and not expiry_reported))
      and expires_at <= clock_timestamp()
    for update skip locked)
  update public.orders o set status = 'expired', expiry_reported = true
  from due where o.id = due.id
  returning o.id
$$;

-- For the same job: orders cancelled by hiding a listing, each returned once.
create function app.take_hidden_orders() returns setof uuid
language sql security definer set search_path = ''
as $$
  with due as materialized (
    select id from public.orders
    where listing_removed and not removal_reported
    for update skip locked)
  update public.orders o set removal_reported = true
  from due where o.id = due.id
  returning o.id
$$;

-- Who to tell: the farmer about 'requested' and 'cancelled', the consumer about the rest.
-- An order cancelled by hiding its listing has only the event 'listing_removed'.
-- The event must match the order's present status, so it cannot be used to collect tokens
-- at will. A signed-in caller must be a party; the job has no signed-in user.
create function app.notification_targets(p_order uuid, p_event text)
returns table (token text, platform text, language text)
language plpgsql stable security definer set search_path = ''
as $$
begin
  if not coalesce(p_event in ('requested', 'accepted', 'declined', 'expired', 'completed', 'cancelled',
                               'listing_removed'), false) then
    perform private.fail('validation_failed');
  end if;
  return query
  select d.token, d.platform, t.language
  from public.orders o
  join public.profiles t
    on t.id = case when p_event in ('requested', 'cancelled') then o.farmer_id else o.consumer_id end
  join public.device_tokens d on d.user_id = t.id
  join private.sessions s on s.id = d.session_id and s.revoked_at is null and s.expires_at > now()
  where o.id = p_order and p_event = case when o.listing_removed then 'listing_removed'
                                   else private.effective_status(o)::text end
    and (app.current_user_id() is null or app.current_user_id() in (o.consumer_id, o.farmer_id));
end $$;

grant execute on function
  app.request_order(uuid, uuid, numeric), app.accept_order(uuid), app.decline_order(uuid),
  app.cancel_order(uuid), app.complete_order(uuid),
  app.my_orders(timestamptz, uuid, int), app.get_order(uuid), app.get_order_contact(uuid),
  app.create_review(uuid, int, text), app.create_report(text, uuid, text),
  app.log_event(text, int, text), app.expire_orders(), app.take_hidden_orders(),
  app.notification_targets(uuid, text)
to kisan_api;
