# Rules-First Agentforce: the agent relays, rules decide

An Agentforce quote desk where discount bands, approvals, and the price floor live in Salesforce rules, not in the prompt.

Built by Raghu Ramaraju · [github.com/saradhi0003](https://github.com/saradhi0003)

Fictional data · personal project

Visual one-pager: [one-pager.png](one-pager.png) · [one-pager.html](one-pager.html)

## What it is

A quote desk for a fictional industrial supplier. Sellers ask an Agentforce agent for discounts; Flow, Apex, and validation rules make every decision, and the agent only passes the result along.

## The idea

If discount bands, floor price, or approval routing live in the prompt, a seller can try to negotiate past them. This project keeps those thresholds in Custom Metadata, Apex, Flow, and validation rules. The agent calls the rule action and relays the result.

## How it works

1. **Ask.** A seller asks the agent for a discount.
2. **Decide.** An Apex action applies bands, floor, and approval rules.
3. **Reply.** The agent relays the decision in plain language.
4. **Save.** A Flow stamps the same decision on the saved quote.

## Key features

- **Rules as data.** Thresholds live in Custom Metadata.
- **One decision path.** Chat and saved quotes use the same action.
- **Can't be talked past.** The prompt holds no numbers to negotiate.
- **Approval routing.** Deep discounts go to the right approver.
- **Validation rules.** Bad quotes cannot be saved.
- **Tested.** Unit tests and a compiled agent script.

## Tech stack

- Salesforce Agentforce
- Apex
- Flow
- Custom Metadata
- Validation rules

## Demo

Live preview (synthetic data): [https://quote-desk-dbf4.apps.grok.bot](https://quote-desk-dbf4.apps.grok.bot)

The page is a canned Quote Desk conversation. It does not contact a Salesforce org.

## Live vs next

**Live today**

- Metadata, Apex, Flow, and agent script
- Tests

**Next**

- Apex tests in a Salesforce org
- Demo org walkthrough
