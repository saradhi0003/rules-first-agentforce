import { describe, it } from "node:test";
import assert from "node:assert/strict";
import { evaluate, DEFAULT_POLICY } from "../scripts/quote-rules.js";

describe("QuoteRuleEngine twin", () => {
  it("auto-approves Standard at the band ceiling", () => {
    const d = evaluate({ accountTier: "Standard", listPrice: 100, unitCost: 70, quantity: 10, requestedDiscountPct: 5 });
    assert.equal(d.approvalStatus, "Auto-Approved");
    assert.equal(d.approvedDiscountPct, 5);
  });

  it("routes Standard 8% to Sales Manager", () => {
    const d = evaluate({ accountTier: "Standard", listPrice: 100, unitCost: 70, quantity: 10, requestedDiscountPct: 8 });
    assert.equal(d.approvalStatus, "Pending Manager");
    assert.equal(d.approvalRoute, "Sales Manager");
  });

  it("routes Preferred 25% to Regional Director", () => {
    const d = evaluate({ accountTier: "Preferred", listPrice: 100, unitCost: 50, quantity: 2, requestedDiscountPct: 25 });
    assert.equal(d.approvalStatus, "Pending Director");
  });

  it("routes Strategic 35% to VP Sales", () => {
    const d = evaluate({ accountTier: "Strategic", listPrice: 100, unitCost: 40, quantity: 2, requestedDiscountPct: 35 });
    assert.equal(d.approvalStatus, "Pending VP");
  });

  it("rejects a request below the floor even inside the seller band", () => {
    const d = evaluate({ accountTier: "Standard", listPrice: 100, unitCost: 90, quantity: 1, requestedDiscountPct: 5 });
    assert.equal(d.approvalStatus, "Rejected");
    assert.match(d.decisionReason, /floor price/);
    assert.ok(d.netUnitPrice < d.floorPrice);
  });

  it("rejects a request above the hard ceiling", () => {
    const d = evaluate({ accountTier: "Strategic", listPrice: 100, unitCost: 20, quantity: 1, requestedDiscountPct: 41 });
    assert.equal(d.approvalStatus, "Rejected");
    assert.match(d.decisionReason, /hard ceiling/);
  });

  it("defaults a blank tier to Standard", () => {
    const d = evaluate({ listPrice: 100, unitCost: 70, quantity: 1, requestedDiscountPct: 5 });
    assert.equal(d.sellerBandPct, DEFAULT_POLICY.bandByTier.Standard);
    assert.equal(d.approvalStatus, "Auto-Approved");
  });

  it("rejects invalid commercial inputs", () => {
    assert.equal(evaluate(null).success, false);
    assert.equal(evaluate({ accountTier: "Gold", listPrice: 100, unitCost: 70, quantity: 1, requestedDiscountPct: 5 }).success, false);
    assert.equal(evaluate({ accountTier: "Standard", listPrice: 0, unitCost: 70, quantity: 1, requestedDiscountPct: 5 }).success, false);
    assert.equal(evaluate({ accountTier: "Standard", listPrice: 100, unitCost: 70, quantity: 0, requestedDiscountPct: 5 }).success, false);
    assert.equal(evaluate({ accountTier: "Standard", listPrice: 100, unitCost: 70, quantity: 1, requestedDiscountPct: 101 }).success, false);
  });
});
