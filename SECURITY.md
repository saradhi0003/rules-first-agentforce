# Security policy

## Supported versions

Security fixes are applied on the default branch of this repository.

## Reporting a vulnerability

Report suspected vulnerabilities through [GitHub private vulnerability reporting](https://github.com/saradhi0003/rules-first-agentforce/security/advisories/new) or by opening a GitHub issue that does **not** include secrets, credentials, org URLs, or personal data.

Please include:

- A short description of the issue
- Steps to reproduce with synthetic data
- The affected files or commands

Do not attach Salesforce auth URLs, access tokens, or real customer records.

## Data handling

This project uses sample and synthetic data only. Company and account names in seed data, tests, screenshots, and the live demo are fictional.

The live demo at [https://quote-desk-dbf4.apps.grok.bot](https://quote-desk-dbf4.apps.grok.bot) is a static page. It does not contact a Salesforce org.

Do not commit `.env` files, auth URLs, or org identifiers. Use `.env.example` as a template and keep real values in the Salesforce CLI or local environment.

## Scope notes

- Discount decisions are enforced in Apex, Flow, Custom Metadata, and validation rules.
- The Agent Script is written to relay the Apex result. Prompt instructions are not a substitute for those platform rules.
- Permission sets in this repo split seller, approver, and agent access for a scratch-org demo. Review them before using the metadata in any other org.
