# PactPay AI
Intelligent Agents. Negotiated Deals. Automated Payments.

One app, three agent modules (AI shopping, contractor payments, agent-to-agent negotiation) sharing one permission system, activity trail, and payment record.

## Run
Open `index.html` in a browser. No build step. All payments are simulated PayPal sandbox flows; no real money, no escrow claimed.

## Design rule
Agents propose. Plain code (`guard()`) enforces the spending cap. The user approves. The payment status is verified and logged.

## Next steps (planned stack)
- React frontend, Node.js backend, Supabase (users, orders, tasks, negotiations, payments)
- Replace the rule-based agents with an AI API; keep `guard()` server-side
- Replace `paypalSandbox()` with PayPal Orders API (sandbox): create, approve, capture, verify
- Host backend on Render; publish repo on GitHub

## License
MIT

## Logo and navigation
- Logo assets in `assets/`: `pactpay-ai-logo.svg`, `-logo-dark.svg` (for light backgrounds), `-logo-light.svg` (for dark backgrounds), `pactpay-ai-icon.svg` (symbol only, favicon).
- The prototype `index.html` embeds the same artwork inline (single-file demo); in the React build, use a `<Logo />` component that references these files.
- Hamburger drawer: closes on item select, overlay tap, Escape or the close button; respects `prefers-reduced-motion`.

## Not yet implemented (full master spec)
Real authentication, admin login and privacy-preserving analytics, Supabase, and live PayPal sandbox orders/capture/verification.
