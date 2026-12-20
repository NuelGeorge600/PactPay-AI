-- NOT RUN YET: requires a real Supabase project (run in SQL editor AFTER migrations 0001-0004).
-- Everything is rolled back at the end. Each "expect" must raise/return as described.
begin;
-- two test users (the signup trigger creates profile + settings)
insert into auth.users(id,email,raw_user_meta_data,aud,role) values
 ('aaaaaaaa-0000-4000-8000-000000000001','a@test.local','{"full_name":"User A","role":"admin"}','authenticated','authenticated'),
 ('bbbbbbbb-0000-4000-8000-000000000002','b@test.local','{"full_name":"User B"}','authenticated','authenticated');
-- T1 metadata cannot grant admin:      expect 0 rows
select count(*) as should_be_0 from profiles where role='admin' and email='a@test.local';
-- act as A
set local role authenticated; select set_config('request.jwt.claim.sub','aaaaaaaa-0000-4000-8000-000000000001',true);
insert into shopping_requests(user_id,query,budget) values('aaaaaaaa-0000-4000-8000-000000000001','phone',250);
select count(*) as a_sees_own_1 from shopping_requests;
-- T2 A cannot insert for B:             expect ERROR (RLS)
-- insert into shopping_requests(user_id,query) values('bbbbbbbb-0000-4000-8000-000000000002','x');
-- T3 A cannot self-promote:             expect ERROR permission denied for column role
-- update profiles set role='admin' where id='aaaaaaaa-0000-4000-8000-000000000001';
-- T4 A cannot change B's limit:         expect 0 rows updated
update user_settings set per_payment_limit=999999 where user_id='bbbbbbbb-0000-4000-8000-000000000002';
-- T5 admin_stats denied to non-admin:   expect ERROR admin only
-- select admin_stats();
-- T6 users cannot write payments:       expect ERROR permission denied
-- insert into payments(user_id,amount,currency,approval_id,idempotency_key) values('aaaaaaaa-0000-4000-8000-000000000001',1,'USD',gen_random_uuid(),'12345678');
-- act as B
select set_config('request.jwt.claim.sub','bbbbbbbb-0000-4000-8000-000000000002',true);
select count(*) as b_sees_a_requests_should_be_0 from shopping_requests;
-- T7 invalid amounts / empty fields (expect ERROR each):
-- insert into tasks(client_id,title,budget) values('bbbbbbbb-0000-4000-8000-000000000002','t',-5);
-- insert into tasks(client_id,title,budget) values('bbbbbbbb-0000-4000-8000-000000000002','  ',5);
-- T8 invalid status jump:               expect ERROR via function
-- select transition_task((select id from tasks limit 1),'approved');
-- T9 duplicate transaction ids (as service role): second insert with same provider_capture_id => unique violation
-- T10 append-only: update activity_log set event_type='x'  => ERROR append-only table
rollback;
