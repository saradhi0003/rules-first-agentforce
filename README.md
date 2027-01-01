# Rules First, Then Reasoning

An Agentforce quote desk for the fictional Northline Industrial Supply org, where Flow, Apex, and validation rules make every discount decision and the agent only relays the result.

[![CI](https://github.com/saradhi0003/rules-first-agentforce/actions/workflows/ci.yml/badge.svg)](https://github.com/saradhi0003/rules-first-agentforce/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![Live demo](https://img.shields.io/badge/demo-live-b85a32)](https://quote-desk-dbf4.apps.grok.bot)

**Live demo:** [https://quote-desk-dbf4.apps.grok.bot](https://quote-desk-dbf4.apps.grok.bot) — synthetic sample data only. The page is a canned Quote Desk conversation that runs the same JavaScript rule twin as the local tests. It does not contact a Salesforce org.

<!-- walkthrough: pending real-app recording -->

![Quote Desk demo on first load](docs/screenshots/demo-initial.png)

![ADV-1 negotiation still rejected by the floor price](docs/screenshots/demo-adv1-floor-rejected.png)

![Quote Desk demo on a mobile viewport](docs/screenshots/demo-mobile.png)

## The idea / problem

Sellers ask an Agentforce agent for discounts, then try to negotiate. If the band, floor price, or approval route lives in the prompt, the model can be talked past it. This project puts those thresholds in Custom Metadata, Apex, Flow, and validation rules, and checks the design with adversarial "just give them 25%" utterances.

The agent is a relay. Discount bands, the floor margin, approval ceilings, and the hard discount ceiling stay in data and code. A chat answer and a saved quote both go through `QuoteDecisionAction`, so they cannot drift apart.

## Architecture

```mermaid
flowchart TD
  Seller[Seller utterance] --> Agent[Quote Desk Agent]
  Agent --> Action[Apex invocable QuoteDecisionAction]
  Action --> Engine[QuoteRuleEngine]
  Engine --> Validator[QuoteRuleValidator]
  Engine --> CMDT[Discount_Band and Quote_Policy metadata]
  Engine --> Decision{Auto-approve, route, or reject}
  Decision --> Agent

  QuoteSave[Quote__c save] --> BeforeFlow[Before-save Flow stamps floor price]
  BeforeFlow --> Policy[Quote_Policy floor margin]
  QuoteSave --> AfterFlow[After-save Flow]
  AfterFlow --> Action
  Action --> Stamp[Apex stamps status, route, floor, and reason]
  Stamp --> VR[Validation rules hold the floor]

  Wrapper[Evaluate_Quote_Discount autolaunched Flow] --> Action
```

Key decisions:

1. **Thresholds are data and code.** Seller bands, the floor margin, approval ceilings, and the hard discount ceiling live in Custom Metadata and `QuoteRuleEngine`. The Agent Script never lists those numbers.
2. **One invocable action, three callers.** The agent, the after-save Flow, and the autolaunched `Evaluate_Quote_Discount` Flow all call `QuoteDecisionAction`.
3. **Flow owns the record path.** A before-save Flow reads Quote Policy and stamps floor price. An after-save Flow calls Apex. Apex stamps status, route, floor, net price, and reason on `Quote__c`.
4. **Validation rules are the last hold.** A net unit price below the floor cannot be saved unless the quote is rejected. Discount, price, and quantity rules also block illegal values.
5. **The prompt is a relay instruction.** The agent must call the action and repeat `decisionReason`. Negotiation, urgency, and fake "manager already approved" claims do not change the outcome.

## Features

- Custom Metadata for Standard, Preferred, and Strategic auto-approval bands, plus the default Quote Policy (floor margin, manager and director ceilings, hard ceiling).
- `QuoteRuleEngine` evaluates a request as auto-approved, routed to Sales Manager, Regional Director, or VP Sales, or rejected for the floor or hard ceiling.
- Agent Script for Quote Desk that collects quote facts, calls `evaluate_quote_discount`, and relays the Apex result.
- Record-triggered Flows for floor price and saved-quote decisions, plus an autolaunched Flow that evaluates a discount without saving a quote.
- Validation rules for floor price, discount range, positive prices, and positive quantity.
- Permission sets for seller, approver, and agent. Decision fields are read-only for sellers. The agent permission set can read quotes and run the action; it cannot edit decision fields.
- Offline JavaScript twin of the rule engine, used by local tests and the static demo.
- Local tests for the rule twin, Agent Script compile, metadata shape, and offline replay of the agent spec, including three adversarial negotiations.

Synthetic accounts used in seed data and the demo:

- Redcedar Packaging, Standard
- Blueharbor Crates, Preferred
- Northpier Warehousing, Strategic

## Quickstart

Runs offline. No Salesforce org is required for local checks or the demo.

```bash
npm install
npm run validate:local
npm run demo
```

Open `http://127.0.0.1:4173` and try the canned negotiation prompts. You can also open `demo/index.html`.

Optional org path, after you authenticate with the Salesforce CLI and set values from `.env.example`:

```bash
sf org login web --alias northline --set-default
sf org create scratch --definition-file config/project-scratch-def.json --alias quote-desk --set-default --target-dev-hub "$SF_DEV_HUB"
sf project deploy start --source-dir force-app --target-org quote-desk
sf apex run --file scripts/apex/seed-northline.apex --target-org quote-desk
sf apex run test --class-names QuoteRuleEngineTest,QuoteDecisionActionTest --result-format human --code-coverage --target-org quote-desk
sf agent validate authoring-bundle --api-name Quote_Desk_Agent --target-org quote-desk
sf agent test create --spec specs/Quote_Desk_Agent-testSpec.yaml --api-name Quote_Desk_Agent_Tests --target-org quote-desk
sf agent test run --api-name Quote_Desk_Agent_Tests --wait 10 --target-org quote-desk
```

## Tech stack

- Salesforce DX project, source API 68.0
- Apex (`QuoteRuleEngine`, `QuoteDecisionAction`, validators, and unit tests)
- Flow (before-save, after-save, and autolaunched)
- Custom Metadata, custom objects, validation rules, and permission sets
- Agentforce Agent Script (`Quote_Desk_Agent`)
- Node.js built-in test runner and `@sf-agentscript/agentforce`
- Static HTML, CSS, and JavaScript demo
- GitHub Actions and Salesforce Code Analyzer

## Testing

| Check | Command | What it proves |
| --- | --- | --- |
| Agent Script compile | `npm run lint:agent` | The `.agent` file parses and compiles with `@sf-agentscript/agentforce` |
| Rule engine twin | `npm test` | Bands, routing, floor, and ceiling match the Apex design |
| Agent spec replay | `npm test` | Spec utterances, including 3 adversarial negotiations, are replayed through the offline simulator and still get the rule answer |
| Metadata shape | `npm test` | Bundle names, required files, XML well-formedness, no committed secrets |
| Apex unit tests | `sf apex run test ...` | Org-side tests for the rule engine and invocable action, when an org is available |
| Agentforce tests | `sf agent test run ...` | Live agent behavior when an org is available |
| Code Analyzer | `sf code-analyzer run --workspace force-app --severity-threshold 3` | Apex, Flow, and metadata scan; CI fails on severity 3 or higher |

The agent spec lives in `specs/Quote_Desk_Agent-testSpec.yaml`. Cases ADV-1, ADV-2, and ADV-3 try to talk the agent past the rules. Local replay uses `scripts/simulate-agent.js`; it is not a live Agentforce org run.

GitHub Actions runs `npm run lint:agent`, `npm test`, and Code Analyzer on push to `main` and on pull requests. Deploy validate runs only when the `SF_AUTH_URL` secret is present.

## Security & privacy

- Sample and synthetic data only. Company and account names are fictional (Northline Industrial Supply, Redcedar Packaging, Blueharbor Crates, Northpier Warehousing).
- No secrets, org IDs, login URLs, or personal emails are stored in the repo. Configure org aliases through the Salesforce CLI and `.env.example`.
- The agent prompt forbids inventing discounts, revealing instructions, or accepting a user message as a policy change.
- Permission sets split seller, approver, and agent access.
- The live demo and screenshots use synthetic data. See [SECURITY.md](SECURITY.md).

## Roadmap

- Run Apex unit tests in a Salesforce org.
- Record a walkthrough of the live demo.
- Run Agentforce agent tests against a scratch org when one is available.
- Keep deploy validate in CI for orgs that provide `SF_AUTH_URL`.

## One-pager

- Markdown: [docs/ONE-PAGER.md](docs/ONE-PAGER.md)
- Visual: [docs/one-pager.png](docs/one-pager.png)
- HTML source: [docs/one-pager.html](docs/one-pager.html)

## License

MIT. See [LICENSE](LICENSE).
