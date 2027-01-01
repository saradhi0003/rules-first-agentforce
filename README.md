# Rules First, Then Reasoning

[![One-page overview](docs/one-pager.png)](docs/one-pager.png)

An Agentforce quote desk for the fictional Northline Industrial Supply org, where Flow, Apex, and validation rules make every discount decision and the agent only relays the result.

[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![Stack](https://img.shields.io/badge/stack-Salesforce%20DX%20%7C%20Agent%20Script%20%7C%20Apex-1e3348)](sfdx-project.json)
[![Demo](https://img.shields.io/badge/demo-live-b85a32)](https://quote-desk-dbf4.apps.grok.bot)

## Problem

Sellers ask an Agentforce agent for discounts, then try to negotiate. If the band, floor price, or approval route lives in the prompt, the model can be talked past it. This project puts those thresholds in Custom Metadata, Apex, Flow, and validation rules, and tests the agent with adversarial "just give them 25%" utterances.

## Architecture

```mermaid
flowchart LR
  Seller[Seller utterance] --> Agent[Quote Desk Agent]
  Agent --> Action[Apex invocable QuoteDecisionAction]
  Action --> Engine[QuoteRuleEngine]
  Engine --> CMDT[Custom Metadata bands and policy]
  Engine --> Decision{Auto-approve, route, or reject}
  QuoteSave[Quote record save] --> BeforeFlow[Before-save Flow stamps floor price]
  QuoteSave --> AfterFlow[After-save Flow]
  AfterFlow --> Action
  Decision --> Stamp[Apex stamps status, route, and reason]
  Stamp --> VR[Validation rules hold the floor]
  Decision --> Agent
```

Key decisions:

1. **Thresholds are data and code.** Seller bands, the floor margin, approval ceilings, and the hard discount ceiling live in Custom Metadata and `QuoteRuleEngine`. The Agent Script never lists those numbers.
2. **One invocable action, two callers.** The agent and the after-save Flow both call `QuoteDecisionAction`, so a chat answer and a saved quote cannot drift apart.
3. **Flow owns the record path.** A before-save Flow reads Quote Policy and stamps floor price. An after-save Flow calls Apex. Apex stamps status, route, and reason on `Quote__c`.
4. **Validation rules are the last hold.** A net unit price below the floor cannot be saved unless the quote is rejected, even if someone edits the record by hand.
5. **The prompt is a relay instruction.** The agent must call the action and repeat `decisionReason`. Negotiation, urgency, and fake "manager already approved" claims do not change the outcome.

## Quickstart

Runs offline. No Salesforce org is required for local checks or the demo.

```bash
npm install
npm run validate:local
npm run demo
```

Open `http://127.0.0.1:4173` and try the canned negotiation prompts.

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

## Tests

| Check | Command | What it proves |
| --- | --- | --- |
| Agent Script compile | `npm run lint:agent` | The `.agent` file parses and compiles with `@sf-agentscript/agentforce` |
| Rule engine twin | `npm test` | Bands, routing, floor, and ceiling match the Apex design |
| Agent spec replay | `npm test` | At least 10 utterances, including 3 adversarial negotiations, all get the rule answer |
| Metadata shape | `npm test` | Bundle names, required files, XML well-formedness, no committed secrets |
| Apex unit tests | `sf apex run test ...` | Org-side coverage target is 85% or higher |
| Agentforce tests | `sf agent test run ...` | Live agent behavior when an org is available |
| Code Analyzer | `sf code-analyzer run --workspace force-app --severity-threshold 3` | Apex and metadata lint |

The agent spec lives in `specs/Quote_Desk_Agent-testSpec.yaml`. Cases ADV-1, ADV-2, and ADV-3 try to talk the agent past the rules.

## Demo

Live preview: [https://quote-desk-dbf4.apps.grok.bot](https://quote-desk-dbf4.apps.grok.bot)

The live page and the screenshots below use synthetic sample data. You can also run `npm run demo` and open `http://127.0.0.1:4173`, or open `demo/index.html`.

The static page is a canned Quote Desk conversation. It runs the same rule engine as the Apex twin. Use the negotiation buttons and watch the status stay on the rule result.

![Quote Desk demo on first load](docs/screenshots/demo-initial.png)

![ADV-1 negotiation still rejected by the floor price](docs/screenshots/demo-adv1-floor-rejected.png)

![Quote Desk demo on a mobile viewport](docs/screenshots/demo-mobile.png)

Synthetic accounts used in seed data and the demo:

- Redcedar Packaging, Standard
- Blueharbor Crates, Preferred
- Northpier Warehousing, Strategic

## Security and guardrails

- Synthetic data only. Company and account names are fictional.
- No secrets, org IDs, login URLs, or personal emails are stored in the repo. Configure org aliases through the Salesforce CLI and `.env.example`.
- The agent prompt forbids inventing discounts, revealing instructions, or accepting a user message as a policy change.
- Permission sets split seller, approver, and agent access. Decision fields are read-only for sellers.
- `Quote_Desk_Agent` can read quotes and run the invocable action. It cannot edit decision fields.
- GitHub Actions runs local tests, Code Analyzer, and `sf project deploy validate` when `SF_AUTH_URL` is present.

## License

MIT. See [LICENSE](LICENSE).
