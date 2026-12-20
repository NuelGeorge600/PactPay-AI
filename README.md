PactPay AI

Intelligent Agents. Negotiated Deals. Automated Payments.

Created and independently developed by Emmanuel Obele Ngeyai.

PactPay AI is a multi-agent payment negotiation prototype exploring how intelligent software agents can coordinate shopping, contractor payments, and agent-to-agent transactions while keeping users in control of financial decisions.

The project explores an important question: How can AI agents negotiate and coordinate payments without removing human oversight and spending control?

Project Overview

PactPay AI brings three agent modules into one platform:

1. AI Shopping Agent

Explores how a shopping assistant can help users find products, evaluate options, and initiate a purchase workflow.

2. Contractor Payment Agent

Explores how an assistant can coordinate payments to contractors after a task has been completed and approved.

3. Agent-to-Agent Negotiation

Explores how two software agents can negotiate payment terms and reach an agreement before a transaction is approved.

All three modules share a common permission system, activity trail, and payment record.

Research Focus and Core Ideas

PactPay AI explores four interconnected ideas:

1. AI Autonomy: Examining how software agents can independently propose and coordinate actions within predefined boundaries.
2. Inter-Agent Negotiation: Exploring how two agents can negotiate payment terms and reach agreements before a transaction proceeds.
3. Human Oversight: Maintaining human authority over financial decisions through approval requirements and permission controls.
4. Financial Accountability: Using deterministic spending rules, transaction records, and payment verification concepts to promote transparency and accountability.

The central question behind the project is: How can increasingly capable AI agents coordinate financial decisions while remaining accountable to human-defined rules and oversight?

How It Works

PactPay AI follows a human-supervised transaction model:

1. An agent proposes a transaction or payment.
2. The system checks the proposed transaction against predefined spending rules using "guard()".
3. The user reviews and approves the transaction.
4. The payment workflow is simulated.
5. The transaction status is recorded in the activity trail.

Core design principle: Agents propose. Code enforces. Users approve.

The spending limit is enforced through application logic rather than relying on an AI agent to regulate its own financial decisions.

Current Implementation

The current version is a functional frontend prototype built with HTML, CSS, and JavaScript.

Implemented prototype concepts include:

- Three agent-based payment workflows.
- Rule-based agent simulations.
- Spending-limit enforcement through "guard()".
- User approval before payment execution.
- Simulated PayPal payment workflows.
- Transaction activity and payment records.
- Responsive interface and navigation.

Technology Stack

Technology| Purpose
HTML5| Frontend structure
CSS3| Styling and responsive layouts
JavaScript| Interface interactions and agent simulations
Node.js / Express| Backend development
Supabase / PostgreSQL| Planned database and authentication infrastructure
PayPal Orders API| Planned real payment integration

Running the Project

The frontend prototype does not require a build process.

1. Clone or download this repository.
2. Open the project folder.
3. Open "index.html" in a web browser.

No frontend build step is required.

Important: Payment interactions are simulated. No real money is transferred, and no live escrow or payment settlement is implemented.

Project Structure

PactPay-AI/
├── assets/
│   ├── images/
│   └── logos/
├── backend/
│   ├── src/
│   ├── supabase/
│   └── test/
├── IMAGE_SOURCES.md
├── LICENSE
├── README.md
└── index.html

Security and Human Oversight

PactPay AI is designed around the principle that financial authority should not be delegated entirely to autonomous software.

Its proposed architecture separates agent recommendations from transaction authorization.

The "guard()" function represents a deterministic spending-control mechanism, while user approval provides an additional human oversight step.

This is a prototype design principle, not a claim of production-ready financial security.

Future Development Roadmap

The planned development direction includes:

- Migrating the frontend to React.
- Developing a complete Node.js backend.
- Integrating Supabase for authentication, users, orders, tasks, negotiations, and payment records.
- Replacing rule-based agent simulations with AI API integrations.
- Keeping spending-limit enforcement on the server side.
- Integrating PayPal Orders API for order creation, approval, capture, and payment verification.
- Implementing privacy-preserving administrative analytics.
- Deploying the backend and making the application available online.

Project Development and Individual Contribution

PactPay AI was independently researched, planned, designed, and developed by Emmanuel Obele Ngeyai.

The project began with research into multi-agent systems, payment coordination, negotiation workflows, and human oversight in AI-assisted financial transactions.

A flowchart-based planning method was used to map the application's structure, identify its three agent modules, and define how transactions, permissions, user approvals, and payment records would interact.

From planning to implementation, I independently worked on:

- Researching the problem and developing the project concept.
- Planning the application structure and workflows using flowcharts.
- Designing the user interface and overall user experience.
- Developing the frontend using HTML, CSS, and JavaScript.
- Implementing rule-based agent simulations and transaction workflows.
- Developing backend components, database migration drafts, and security-related logic.
- Documenting the project, its architecture, and future development direction.

The project represents my practical exploration of how AI-assisted agents can coordinate financial activities while maintaining human oversight and rule-based spending controls.

Project Status

PactPay AI is an experimental prototype exploring multi-agent coordination, payment negotiation, and human oversight.

The current implementation demonstrates the proposed workflows through rule-based simulations. Live AI-agent orchestration, real payment processing, and complete production authentication are not yet implemented.

Logo and Navigation

The project logo assets are available in "assets/logos/":

- "pactpay-ai-logo.svg"
- "pactpay-ai-logo-dark.svg"
- "pactpay-ai-logo-light.svg"
- "pactpay-ai-icon.svg"

The prototype includes a responsive hamburger navigation drawer with keyboard and reduced-motion considerations.

License

This project is licensed under the MIT License. See "LICENSE" (LICENSE) for details.
