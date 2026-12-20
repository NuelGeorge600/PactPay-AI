# PactPay AI backend (Stage 3: database, persistence, permissions)
Supabase (PostgreSQL + Auth + Row Level Security) behind a small Express API. **Status: written, unit-tested for validation logic only. NOT yet run against a real Supabase project, and the frontend preview is not connected to it (see bottom).**

## Setup
1. Create a free project at supabase.com. Project Settings > API: copy the URL, `anon` key and `service_role` key.
2. SQL editor: run `supabase/migrations/0001` to `0004` in order (or `supabase db push` with the Supabase CLI).
3. Authentication > Providers: enable Email. Configure SMTP for verification/reset emails (Auth > SMTP) and set the Site URL.
4. `cp .env.example .env`, fill in the values. The service-role key stays on the server only. Never in frontend code or Git.
5. `npm install && npm start` (API on :8787). `npm test` runs the validation unit tests.
6. Make your first admin (server-side only), in the SQL editor: `update profiles set role='admin' where email='you@example.com';`
7. Run `supabase/tests/rls_tests.sql`, uncommenting each "expect ERROR" line one at a time, to verify isolation on your project.

## Roles and permissions
- **user** (default for everyone; the signup trigger ignores any role sent from the browser): reads/updates only their own profile (name, phone), settings, shopping, tasks they own, negotiations they take part in, own payments (read-only) and own activity (read-only).
- **contractor** is not a global role: any user becomes one by being assigned `tasks.contractor_id`. They can see only those tasks, submit work and respond to revisions. They cannot see client payments.
- **admin**: set only via SQL/service role. Has NO policy on private tables; sees aggregates only through `admin_stats()`.
- **service role (server only)**: creates orders and approvals, inserts negotiation offers and agreements, and (Stage 4/5) will record verified PayPal results. AI output never writes money or permission fields directly; every AI-proposed value passes `validate.js` and DB triggers.

## Integrity enforced in the database
Task and order status machines, `paid` only with a verified completed payment, per-payment spending limit and approval required before a payment row exists, unique provider order/capture IDs and per-user idempotency keys, append-only activity/offers/approvals/payment events, negotiation offers and agreements checked against each party's private limit.

## Not included yet
Payment creation/capture (PayPal sandbox is Stage 4/5), real AI calls, email sending, contractor invitations, account deletion flow.

## Frontend connection
The published preview cannot reach Supabase (hosted pages block outside network calls and must never hold keys). Connect the real React app with `@supabase/supabase-js` (anon key only) for login, then call this API with `Authorization: Bearer <session access_token>`.
