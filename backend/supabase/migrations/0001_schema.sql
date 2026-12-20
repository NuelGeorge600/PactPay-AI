-- PactPay AI Stage 3: schema. Run in order: 0001, 0002, 0003, 0004.
create table profiles(
  id uuid primary key references auth.users(id) on delete cascade,
  full_name text not null check (length(trim(full_name))>0),
  email text, phone text,
  role text not null default 'user' check (role in ('user','admin')),
  status text not null default 'active' check (status in ('active','suspended')),
  created_at timestamptz not null default now(), updated_at timestamptz not null default now());
create table user_settings(
  user_id uuid primary key references profiles(id) on delete cascade,
  currency char(3) not null default 'USD' check (currency ~ '^[A-Z]{3}$'),
  per_payment_limit numeric(12,2) not null default 500 check (per_payment_limit>=0),
  monthly_limit numeric(12,2) not null default 2000 check (monthly_limit>=0),
  require_approval boolean not null default true,
  notifications jsonb not null default '{}', agent_prefs jsonb not null default '{}',
  created_at timestamptz not null default now(), updated_at timestamptz not null default now());
create table products(
  id uuid primary key default gen_random_uuid(), name text not null, specs jsonb not null default '{}',
  price numeric(12,2) not null check (price>0), currency char(3) not null default 'USD',
  is_sample boolean not null default true, active boolean not null default true,
  created_at timestamptz not null default now());
create table shopping_requests(
  id uuid primary key default gen_random_uuid(), user_id uuid not null references profiles(id) on delete cascade,
  query text not null check (length(trim(query))>0), budget numeric(12,2) check (budget>0),
  parsed jsonb not null default '{}', recommendations jsonb not null default '[]',
  status text not null default 'open' check (status in ('open','cart_ready','ordered','cancelled')),
  created_at timestamptz not null default now());
create table carts(
  id uuid primary key default gen_random_uuid(), user_id uuid not null references profiles(id) on delete cascade,
  request_id uuid references shopping_requests(id) on delete set null,
  status text not null default 'active' check (status in ('active','checked_out','abandoned')),
  created_at timestamptz not null default now());
create unique index one_active_cart on carts(user_id) where status='active';
create table cart_items(
  id uuid primary key default gen_random_uuid(), cart_id uuid not null references carts(id) on delete cascade,
  product_id uuid not null references products(id), qty int not null check (qty>0),
  unique(cart_id,product_id));
create table orders(
  id uuid primary key default gen_random_uuid(), user_id uuid not null references profiles(id),
  cart_id uuid references carts(id), source text not null check (source in ('shopping','negotiation')),
  subtotal numeric(12,2) not null check (subtotal>=0), tax numeric(12,2) not null default 0 check (tax>=0),
  total numeric(12,2) not null check (total>=0 and total=subtotal+tax), currency char(3) not null default 'USD',
  status text not null default 'pending_approval' check (status in
   ('pending_approval','approved','rejected','payment_pending','paid','failed','cancelled')),
  created_at timestamptz not null default now(), updated_at timestamptz not null default now());
create table order_items(
  id uuid primary key default gen_random_uuid(), order_id uuid not null references orders(id) on delete cascade,
  product_id uuid references products(id), name text not null, qty int not null check (qty>0),
  unit_price numeric(12,2) not null check (unit_price>=0));
create table approvals(
  id uuid primary key default gen_random_uuid(), user_id uuid not null references profiles(id),
  subject_type text not null check (subject_type in ('order','task','agreement')), subject_id uuid not null,
  decision text not null check (decision in ('approved','rejected')),
  amount numeric(12,2) not null check (amount>=0), created_at timestamptz not null default now(),
  unique(user_id,subject_type,subject_id,decision));
create table tasks(
  id uuid primary key default gen_random_uuid(), client_id uuid not null references profiles(id),
  contractor_id uuid references profiles(id), title text not null check (length(trim(title))>0),
  description text not null default '', budget numeric(12,2) not null check (budget>0),
  currency char(3) not null default 'USD', deadline date, deliverables jsonb not null default '[]',
  status text not null default 'draft' check (status in
   ('draft','assigned','in_progress','submitted','revision_requested','approved','paid','cancelled')),
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
  check (contractor_id is null or contractor_id<>client_id));
create table task_submissions(
  id uuid primary key default gen_random_uuid(), task_id uuid not null references tasks(id) on delete cascade,
  submitted_by uuid not null references profiles(id), notes text not null default '',
  deliverable_refs jsonb not null default '[]', ai_check jsonb, created_at timestamptz not null default now());
create table task_revisions(
  id uuid primary key default gen_random_uuid(), task_id uuid not null references tasks(id) on delete cascade,
  submission_id uuid references task_submissions(id), requested_by uuid not null references profiles(id),
  reason text not null check (length(trim(reason))>0), created_at timestamptz not null default now());
create table task_status_history(
  id bigint generated always as identity primary key, task_id uuid not null references tasks(id) on delete cascade,
  from_status text, to_status text not null, changed_by uuid, created_at timestamptz not null default now());
create table negotiations(
  id uuid primary key default gen_random_uuid(), buyer_id uuid not null references profiles(id),
  supplier_id uuid references profiles(id), item text not null check (length(trim(item))>0),
  quantity int not null check (quantity>0), currency char(3) not null default 'USD',
  status text not null default 'open' check (status in ('open','agreed','no_deal','approved','rejected','ordered','cancelled')),
  order_id uuid references orders(id), created_at timestamptz not null default now(),
  updated_at timestamptz not null default now());
-- Private per-party limits (buyer max unit price / supplier min unit price). user_id NULL = simulated supplier agent.
create table negotiation_parties(
  id uuid primary key default gen_random_uuid(), negotiation_id uuid not null references negotiations(id) on delete cascade,
  role text not null check (role in ('buyer','supplier')), user_id uuid references profiles(id),
  agent_name text not null default 'agent', limit_unit_price numeric(12,2) not null check (limit_unit_price>0),
  delivery_days int check (delivery_days>0), unique(negotiation_id,role));
create table negotiation_offers(
  id bigint generated always as identity primary key, negotiation_id uuid not null references negotiations(id) on delete cascade,
  round int not null check (round>0), from_role text not null check (from_role in ('buyer','supplier')),
  unit_price numeric(12,2) not null check (unit_price>0), delivery_days int not null check (delivery_days>0),
  message text not null default '', created_at timestamptz not null default now(),
  unique(negotiation_id,round,from_role));
create table agreements(
  id uuid primary key default gen_random_uuid(), negotiation_id uuid not null unique references negotiations(id),
  quantity int not null check (quantity>0), unit_price numeric(12,2) not null check (unit_price>0),
  delivery_days int not null check (delivery_days>0), total numeric(12,2) not null,
  currency char(3) not null default 'USD', status text not null default 'proposed' check (status in ('proposed','approved','rejected')),
  created_at timestamptz not null default now(), check (total=unit_price*quantity));
create table payments(
  id uuid primary key default gen_random_uuid(), user_id uuid not null references profiles(id),
  provider text not null default 'paypal_sandbox' check (provider in ('paypal_sandbox')),
  amount numeric(12,2) not null check (amount>0), currency char(3) not null,
  status text not null default 'created' check (status in ('created','approved','captured','completed','failed','cancelled')),
  order_id uuid references orders(id), task_id uuid references tasks(id), agreement_id uuid references agreements(id),
  approval_id uuid not null references approvals(id), idempotency_key text not null check (length(idempotency_key)>=8),
  provider_order_id text, provider_capture_id text, verified_at timestamptz,
  created_at timestamptz not null default now(), completed_at timestamptz,
  check (num_nonnulls(order_id,task_id,agreement_id)=1),
  check (status<>'completed' or (verified_at is not null and provider_capture_id is not null and completed_at is not null)),
  unique(user_id,idempotency_key));
create unique index pay_provider_order on payments(provider,provider_order_id) where provider_order_id is not null;
create unique index pay_provider_capture on payments(provider,provider_capture_id) where provider_capture_id is not null;
create table payment_events(
  id bigint generated always as identity primary key, payment_id uuid not null references payments(id),
  event_type text not null, summary jsonb not null default '{}', created_at timestamptz not null default now());
create table activity_log(   -- append-only audit trail; no FK so history survives account deletion
  id bigint generated always as identity primary key, user_id uuid,
  event_type text not null, ref_table text, ref_id uuid, meta jsonb not null default '{}',
  created_at timestamptz not null default now());
create table analytics_events(  -- aggregate only: no user identifiers
  id bigint generated always as identity primary key,
  event_type text not null check (event_type in ('page_view','login_ok','login_fail','signup')),
  created_at timestamptz not null default now());
create index on shopping_requests(user_id,created_at desc); create index on orders(user_id,created_at desc);
create index on tasks(client_id); create index on tasks(contractor_id); create index on negotiations(buyer_id);
create index on negotiations(supplier_id); create index on negotiation_offers(negotiation_id,round);
create index on payments(user_id,created_at desc); create index on activity_log(user_id,created_at desc);
create index on analytics_events(event_type,created_at);
