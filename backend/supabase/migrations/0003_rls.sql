-- Row Level Security + least-privilege grants. Admins get NO policy on private tables; they use admin_stats() only.
revoke all on all tables in schema public from anon, authenticated;
revoke all on all functions in schema public from public, anon;
do $$ declare t text; begin
 for t in select tablename from pg_tables where schemaname='public' loop
  execute format('alter table %I enable row level security',t); end loop; end $$;

grant select on profiles to authenticated;
grant update(full_name,phone) on profiles to authenticated;           -- role/status are NOT updatable by users
create policy p_sel on profiles for select to authenticated using (id=auth.uid());
create policy p_upd on profiles for update to authenticated using (id=auth.uid()) with check (id=auth.uid());

grant select on user_settings to authenticated;
grant update(currency,per_payment_limit,monthly_limit,require_approval,notifications,agent_prefs) on user_settings to authenticated;
create policy s_sel on user_settings for select to authenticated using (user_id=auth.uid());
create policy s_upd on user_settings for update to authenticated using (user_id=auth.uid()) with check (user_id=auth.uid());

grant select on products to authenticated;
create policy pr_sel on products for select to authenticated using (active);

grant select,insert on shopping_requests to authenticated; grant update(status) on shopping_requests to authenticated;
create policy sr_sel on shopping_requests for select to authenticated using (user_id=auth.uid());
create policy sr_ins on shopping_requests for insert to authenticated with check (user_id=auth.uid());
create policy sr_upd on shopping_requests for update to authenticated using (user_id=auth.uid()) with check (user_id=auth.uid() and status in ('open','cancelled'));

grant select,insert on carts to authenticated; grant update(status) on carts to authenticated;
create policy c_sel on carts for select to authenticated using (user_id=auth.uid());
create policy c_ins on carts for insert to authenticated with check (user_id=auth.uid() and status='active');
create policy c_upd on carts for update to authenticated using (user_id=auth.uid()) with check (user_id=auth.uid() and status='abandoned');
grant select,insert,delete on cart_items to authenticated; grant update(qty) on cart_items to authenticated;
create policy ci_all on cart_items for all to authenticated
  using (exists(select 1 from carts c where c.id=cart_id and c.user_id=auth.uid() and c.status='active'))
  with check (exists(select 1 from carts c where c.id=cart_id and c.user_id=auth.uid() and c.status='active'));

grant select on orders, order_items, approvals to authenticated;       -- written only by the trusted server (service role)
create policy o_sel on orders for select to authenticated using (user_id=auth.uid());
create policy oi_sel on order_items for select to authenticated using (exists(select 1 from orders o where o.id=order_id and o.user_id=auth.uid()));
create policy a_sel on approvals for select to authenticated using (user_id=auth.uid());

grant select,insert on tasks to authenticated;
grant update(title,description,deadline,deliverables,contractor_id) on tasks to authenticated;
create policy t_sel on tasks for select to authenticated using (client_id=auth.uid() or contractor_id=auth.uid());
create policy t_ins on tasks for insert to authenticated with check (client_id=auth.uid() and status='draft');
create policy t_upd on tasks for update to authenticated using (client_id=auth.uid() and status in ('draft','assigned')) with check (client_id=auth.uid());
grant select,insert on task_submissions to authenticated;
create policy ts_sel on task_submissions for select to authenticated using (exists(select 1 from tasks t where t.id=task_id and auth.uid() in (t.client_id,t.contractor_id)));
create policy ts_ins on task_submissions for insert to authenticated with check (submitted_by=auth.uid() and exists(
  select 1 from tasks t where t.id=task_id and t.contractor_id=auth.uid() and t.status in ('in_progress','revision_requested')));
grant select,insert on task_revisions to authenticated;
create policy tr_sel on task_revisions for select to authenticated using (exists(select 1 from tasks t where t.id=task_id and auth.uid() in (t.client_id,t.contractor_id)));
create policy tr_ins on task_revisions for insert to authenticated with check (requested_by=auth.uid() and exists(
  select 1 from tasks t where t.id=task_id and t.client_id=auth.uid() and t.status='submitted'));
grant select on task_status_history to authenticated;
create policy th_sel on task_status_history for select to authenticated using (exists(select 1 from tasks t where t.id=task_id and auth.uid() in (t.client_id,t.contractor_id)));

grant select on negotiations, negotiation_parties, negotiation_offers, agreements to authenticated;
create policy n_sel on negotiations for select to authenticated using (auth.uid() in (buyer_id,supplier_id));
create policy np_sel on negotiation_parties for select to authenticated using (user_id=auth.uid());   -- each party sees only its own limit
create policy no_sel on negotiation_offers for select to authenticated using (exists(select 1 from negotiations n where n.id=negotiation_id and auth.uid() in (n.buyer_id,n.supplier_id)));
create policy ag_sel on agreements for select to authenticated using (exists(select 1 from negotiations n where n.id=negotiation_id and auth.uid() in (n.buyer_id,n.supplier_id)));

grant select on payments, payment_events, activity_log to authenticated;  -- read-only for users
create policy pay_sel on payments for select to authenticated using (user_id=auth.uid());
create policy pe_sel on payment_events for select to authenticated using (exists(select 1 from payments p where p.id=payment_id and p.user_id=auth.uid()));
create policy al_sel on activity_log for select to authenticated using (user_id=auth.uid());
-- analytics_events: RLS on, no policies => unreadable by clients; only service role / admin_stats().

grant execute on function is_admin(), admin_stats(int), create_negotiation(text,int,numeric,numeric,int,uuid), transition_task(uuid,text) to authenticated;
-- Promote an admin ONLY from the Supabase SQL editor / server:  update profiles set role='admin' where email='you@example.com';
