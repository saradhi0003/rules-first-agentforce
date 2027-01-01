# Contributing

Thanks for helping improve Rules First, Then Reasoning.

## Ground rules

- Use synthetic or sample data only. Do not add real customer, employer, or org data.
- Do not commit secrets, auth URLs, tokens, or `.env` files.
- Keep discount thresholds in Custom Metadata and Apex. Do not put band, floor, or ceiling numbers in the Agent Script.
- Keep `scripts/quote-rules.js` and `demo/quote-rules.js` aligned with `QuoteRuleEngine.cls`.

## Local setup

```bash
npm install
npm run validate:local
```

Optional demo:

```bash
npm run demo
```

Then open `http://127.0.0.1:4173`.

A Salesforce org is optional. Org commands are listed in the [README](README.md#quickstart).

## Pull requests

1. Create a branch from `main`.
2. Make the change and keep tests accurate to the code.
3. Run `npm run validate:local`.
4. If you change Apex, Flow, or metadata, run Code Analyzer when the Salesforce CLI is available:

   ```bash
   sf code-analyzer run --workspace force-app --severity-threshold 3
   ```

5. Open a pull request against `main` and fill in the pull request template.

CI runs Agent Script compile, local tests, and Code Analyzer on pull requests.

## Issues

Use the bug report or feature request templates. Include reproduction steps and synthetic sample inputs. Do not paste secrets or real records.
