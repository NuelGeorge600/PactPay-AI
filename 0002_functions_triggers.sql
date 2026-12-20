-- Integrity: status machines, limits, append-only history, signup trigger, admin aggregates.
create function touch() returns trigger language plpgsql as $$ begin new.updated_at=now(); return new; end $$;
create trigger t1 before update on profiles for each row execute function touch();
create trigger t2 before update on user_settings for each row execute function touch();
create trigger t3 before update on orders for each row execute function touch();
create trigger t4 before update on tasks for each row execute function touch();
create trigger t5 before update on negotiations for each row execute function touch();

create function forbid_mutation() returns trigger language plpgsql as $$ begin raise exception 'append-only table'; end $$;
create trigger ro1 before update or delete on activity_log for each row execute function forbid_mutation();
create trigger ro2 before update or delete on negotiation_offers for each row execute function forbid_mutation();
create trigger ro3 before update or delete on payment_events for each row execute function forbid_mutation();
create trigger ro4 before update or delete on task_status_history for each row execute function forbid_mutation();
create trigger ro5 before update or delete on approvals for each row execute function forbid_mutation();

create function is_admin() returns boolean language sql stable security definer set search_path=public as
$$ select coalesce((select role='admin' and status='active' from profiles where id=auth.uid()),false) $$;

create function handle_new_user() returns trigger language plpgsql security definer set search_path=public as $$
begin  -- role is ALWAYS 'user'; never read from client-supplied metadata
  insert into profiles(id,full_name,email) values(new.id,coalesce(nullif(trim(new.raw_user_meta_data->>'full_name'),''),'New user'),new.email);
  insert into user_settings(user_id) values(new.id);
  insert into activity_log(user_id,event_type,ref_table,ref_id) values(new.id,'account_created','profiles',new.id);
  insert into analytics_events(event_type) values('signup');
  return new; end $$;
create trigger on_auth_user_created after insert on auth.users for each row execute function handle_new_user();

create function chk_task_status() returns trigger language plpgsql as $$
begin
 if new.status is distinct from old.status then
  if not ((old.status,new.status) in (('draft','assigned'),('draft','cancelled'),('assigned','in_progress'),('assigned','cancelled'),
     ('in_progress','submitted'),('in_progress','cancelled'),('submitted','approved'),('submitted','revision_requested'),
     ('revision_requested','in_progress'),('revision_requested','cancelled'),('approved','paid'))) then
    raise exception 'invalid task status change % -> %',old.status,new.status; end if;
  if new.status='paid' and not exists(select 1 from payments where task_id=new.id and status='completed') then
    raise exception 'task cannot be paid without a verified completed payment'; end if;
  insert into task_status_history(task_id,from_status,to_status,changed_by) values(new.id,old.status,new.status,auth.uid());
 end if;
 if new.budget<>old.budget and old.status<>'draft' then raise exception 'budget is locked after draft'; end if;
 return new; end $$;
create trigger task_status before update on tasks for each row execute function chk_task_status();

create function chk_order_status() returns trigger language plpgsql as $$
begin
 if new.status is distinct from old.status then
  if not ((old.status,new.status) in (('pending_approval','approved'),('pending_approval','rejected'),('pending_approval','cancelled'),
     ('approved','payment_pending'),('approved','cancelled'),('payment_pending','paid'),('payment_pending','failed'),
     ('payment_pending','cancelled'),('failed','payment_pending'))) then
    raise exception 'invalid order status change % -> %',old.status,new.status; end if;
  if new.status='paid' and not exists(select 1 from payments where order_id=new.id and status='completed') then
    raise exception 'order cannot be paid without a verified completed payment'; end if;
 end if;
 if (new.total,new.currency,new.user_id)<>(old.total,old.currency,old.user_id) then raise exception 'order amounts are immutable'; end if;
 return new; end $$;
create trigger order_status before update on orders for each row execute function chk_order_status();

-- Hard spending limits live here, not in frontend or AI code.
create function chk_payment_insert() returns trigger language plpgsql as $$
declare s user_settings; a approvals;
begin
 select * into s from user_settings where user_id=new.user_id;
 select * into a from approvals where id=new.approval_id;
 if a.user_id<>new.user_id or a.decision<>'approved' then raise exception 'payment needs an approval by the paying user'; end if;
 if a.amount<new.amount then raise exception 'payment exceeds approved amount'; end if;
 if new.amount>s.per_payment_limit then raise exception 'payment exceeds per-payment spending limit'; end if;
 if new.currency<>s.currency then raise exception 'currency not allowed by settings'; end if;
 if new.status<>'created' then raise exception 'payments start as created'; end if;
 return new; end $$;
create trigger pay_ins before insert on payments for each row execute function chk_payment_insert();

create function chk_payment_update() returns trigger language plpgsql as $$
begin
 if old.status in ('completed','failed','cancelled') then raise exception 'payment is final'; end if;
 if (new.user_id,new.amount,new.currency,new.order_id,new.task_id,new.agreement_id,new.approval_id,new.idempotency_key)
    is distinct from (old.user_id,old.amount,old.currency,old.order_id,old.task_id,old.agreement_id,old.approval_id,old.idempotency_key)
    then raise exception 'payment core fields are immutable'; end if;
 if new.status is distinct from old.status and not ((old.status,new.status) in (('created','approved'),('created','failed'),
   ('created','cancelled'),('approved','captured'),('approved','failed'),('approved','cancelled'),('captured','completed'),('captured','failed'))) then
   raise exception 'invalid payment status change % -> %',old.status,new.status; end if;
 return new; end $$;
create trigger pay_upd before update on payments for each row execute function chk_payment_update();
create trigger pay_del before delete on payments for each row execute function forbid_mutation();

create function chk_offer() returns trigger language plpgsql as $$
declare lim numeric; st text;
begin
 select status into st from negotiations where id=new.negotiation_id;
 if st<>'open' then raise exception 'negotiation is not open'; end if;
 select limit_unit_price into lim from negotiation_parties where negotiation_id=new.negotiation_id and role=new.from_role;
 if new.from_role='buyer' and new.unit_price>lim then raise exception 'buyer offer exceeds buyer limit'; end if;
 if new.from_role='supplier' and new.unit_price<lim then raise exception 'supplier offer below supplier minimum'; end if;
 return new; end $$;
create trigger offer_chk before insert on negotiation_offers for each row execute function chk_offer();

create function chk_agreement() returns trigger language plpgsql as $$
declare b numeric; s numeric;
begin
 select limit_unit_price into b from negotiation_parties where negotiation_id=new.negotiation_id and role='buyer';
 select limit_unit_price into s from negotiation_parties where negotiation_id=new.negotiation_id and role='supplier';
 if new.unit_price>b or new.unit_price<s then raise exception 'agreed price outside a party limit'; end if;
 return new; end $$;
create trigger agr_chk before insert on agreements for each row execute function chk_agreement();

create function create_negotiation(p_item text,p_qty int,p_buyer_max_unit numeric,p_supplier_min_unit numeric,
  p_delivery_days int,p_supplier uuid default null) returns uuid language plpgsql security definer set search_path=public as $$
declare n uuid;
begin
 if auth.uid() is null then raise exception 'not authenticated'; end if;
 if p_supplier is not null and p_supplier=auth.uid() then raise exception 'cannot negotiate with yourself'; end if;
 insert into negotiations(buyer_id,supplier_id,item,quantity) values(auth.uid(),p_supplier,p_item,p_qty) returning id into n;
 insert into negotiation_parties(negotiation_id,role,user_id,agent_name,limit_unit_price,delivery_days) values
  (n,'buyer',auth.uid(),'buyer-agent',p_buyer_max_unit,p_delivery_days),(n,'supplier',p_supplier,'supplier-agent',p_supplier_min_unit,null);
 insert into activity_log(user_id,event_type,ref_table,ref_id) values(auth.uid(),'negotiation_created','negotiations',n);
 return n; end $$;

create function transition_task(p_task uuid,p_to text) returns void language plpgsql security definer set search_path=public as $$
declare t tasks; cl boolean; co boolean; ok boolean;
begin
 select * into t from tasks where id=p_task for update;
 if not found then raise exception 'task not found'; end if;
 cl:=t.client_id=auth.uid(); co:=t.contractor_id=auth.uid();
 ok := (cl and (t.status,p_to) in (('draft','assigned'),('draft','cancelled'),('assigned','cancelled'),('in_progress','cancelled'),
          ('submitted','approved'),('submitted','revision_requested'),('revision_requested','cancelled')))
    or (co and (t.status,p_to) in (('assigned','in_progress'),('in_progress','submitted'),('revision_requested','in_progress')));
 if not ok then raise exception 'not allowed to move task % -> %',t.status,p_to; end if;
 if p_to='assigned' and t.contractor_id is null then raise exception 'assign a contractor first'; end if;
 update tasks set status=p_to where id=p_task;   -- 'paid' is never reachable from here
 insert into activity_log(user_id,event_type,ref_table,ref_id) values(auth.uid(),'task_'||p_to,'tasks',p_task); end $$;

create function admin_stats(p_days int default null) returns jsonb language plpgsql stable security definer set search_path=public as $$
declare since timestamptz:=case when p_days is null then '-infinity' else now()-make_interval(days=>p_days) end;
begin
 if not is_admin() then raise exception 'admin only'; end if;
 return jsonb_build_object(
  'registered_users',(select count(*) from profiles where created_at>=since),
  'active_users',(select count(distinct user_id) from activity_log where created_at>=since),
  'shopping_requests',(select count(*) from shopping_requests where created_at>=since),
  'tasks',(select count(*) from tasks where created_at>=since),
  'negotiations',(select count(*) from negotiations where created_at>=since),
  'agreements',(select count(*) from agreements where created_at>=since),
  'payment_attempts',(select count(*) from payments where created_at>=since),
  'verified_payments',(select count(*) from payments where status='completed' and created_at>=since),
  'failed_or_cancelled',(select count(*) from payments where status in ('failed','cancelled') and created_at>=since),
  'volume_by_currency',coalesce((select jsonb_object_agg(currency,v) from (select currency,sum(amount) v from payments
     where status='completed' and created_at>=since group by currency) x),'{}'),
  'page_views',(select count(*) from analytics_events where event_type='page_view' and created_at>=since),
  'logins_ok',(select count(*) from analytics_events where event_type='login_ok' and created_at>=since),
  'logins_failed',(select count(*) from analytics_events where event_type='login_fail' and created_at>=since)); end $$;
