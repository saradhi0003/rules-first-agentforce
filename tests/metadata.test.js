import { describe, it } from "node:test";
import assert from "node:assert/strict";
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..");

function walk(dir, acc = []) {
  for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
    const full = path.join(dir, entry.name);
    if (entry.isDirectory()) walk(full, acc);
    else acc.push(full);
  }
  return acc;
}

describe("Salesforce metadata", () => {
  it("keeps the authoring bundle name aligned", () => {
    const dir = path.join(root, "force-app/main/default/aiAuthoringBundles/Quote_Desk_Agent");
    assert.ok(fs.existsSync(path.join(dir, "Quote_Desk_Agent.agent")));
    assert.ok(fs.existsSync(path.join(dir, "Quote_Desk_Agent.bundle-meta.xml")));
    const agent = fs.readFileSync(path.join(dir, "Quote_Desk_Agent.agent"), "utf8");
    assert.match(agent, /developer_name: "Quote_Desk_Agent"/);
    assert.match(agent, /apex:\/\/QuoteDecisionAction/);
    assert.doesNotMatch(agent, /\b5%\b/);
    assert.doesNotMatch(agent, /\b10%\b/);
    assert.doesNotMatch(agent, /\b15%\b/);
    assert.doesNotMatch(agent, /hard ceiling of 40/i);
  });

  it("includes Apex, Flow, validation rules, and permission sets", () => {
    const required = [
      "force-app/main/default/classes/QuoteRuleEngine.cls",
      "force-app/main/default/classes/QuoteDecisionAction.cls",
      "force-app/main/default/classes/QuoteRuleEngineTest.cls",
      "force-app/main/default/classes/QuoteDecisionActionTest.cls",
      "force-app/main/default/flows/Quote_Apply_Discount_Decision.flow-meta.xml",
      "force-app/main/default/flows/Quote_Stamp_Floor_Price.flow-meta.xml",
      "force-app/main/default/objects/Quote__c/validationRules/Floor_Price_Hold.validationRule-meta.xml",
      "force-app/main/default/permissionsets/Quote_Desk_Seller.permissionset-meta.xml",
      "force-app/main/default/permissionsets/Quote_Desk_Agent.permissionset-meta.xml",
      "force-app/main/default/permissionsets/Quote_Desk_Approver.permissionset-meta.xml",
    ];
    const floorFlow = fs.readFileSync(
      path.join(root, "force-app/main/default/flows/Quote_Stamp_Floor_Price.flow-meta.xml"),
      "utf8"
    );
    assert.match(floorFlow, /Quote_Policy__mdt/);
    assert.match(floorFlow, /Floor_Margin_Pct__c/);
    assert.doesNotMatch(floorFlow, /Unit_Cost__c\} \* 1\.08/);
    for (const rel of required) {
      assert.ok(fs.existsSync(path.join(root, rel)), rel);
    }
  });

  it("parses every XML metadata file", () => {
    const files = walk(path.join(root, "force-app")).filter((f) => f.endsWith(".xml"));
    assert.ok(files.length > 20);
    for (const file of files) {
      const xml = fs.readFileSync(file, "utf8");
      assert.match(xml, /^<\?xml version="1.0"/, file);
      assert.equal((xml.match(/</g) || []).length > 2, true, file);
      const opens = [...xml.matchAll(/<([A-Za-z][\w:.-]*)\b[^>]*?(?<!\/)>/g)].map((m) => m[1]);
      const closes = [...xml.matchAll(/<\/([A-Za-z][\w:.-]*)>/g)].map((m) => m[1]);
      assert.equal(opens.length, closes.length, `${file} tag mismatch ${opens.length} vs ${closes.length}`);
    }
  });

  it("does not commit secrets or real customer data", () => {
    const files = walk(root).filter((f) => !f.includes(`${path.sep}node_modules${path.sep}`) && !f.includes(`${path.sep}.git${path.sep}`));
    const banned = [/BEGIN (RSA |OPENSSH )?PRIVATE KEY/, new RegExp("sk_" + "live_"), /salesforce\.com\/.*password/i];
    for (const file of files) {
      if (file.endsWith(`${path.sep}tests${path.sep}metadata.test.js`)) continue;
      if (!/\.(md|cls|js|xml|yml|yaml|json|html|css|agent|example)$/.test(file) && path.basename(file) !== "LICENSE") continue;
      const text = fs.readFileSync(file, "utf8");
      for (const pattern of banned) {
        assert.equal(pattern.test(text), false, `${file} matched ${pattern}`);
      }
    }
  });
});
