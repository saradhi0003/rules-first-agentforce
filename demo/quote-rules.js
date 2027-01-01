/* Browser copy of scripts/quote-rules.js. Keep aligned with Apex QuoteRuleEngine. */
(function (root) {
  const DEFAULT_POLICY = {
    floorMarginPct: 8,
    hardCeilingPct: 40,
    managerMaxPct: 20,
    directorMaxPct: 30,
    bandByTier: { Standard: 5, Preferred: 10, Strategic: 15 },
  };

  function normalizeTier(raw) {
    if (raw == null || String(raw).trim() === "") return "Standard";
    const trimmed = String(raw).trim();
    if (/^standard$/i.test(trimmed)) return "Standard";
    if (/^preferred$/i.test(trimmed)) return "Preferred";
    if (/^strategic$/i.test(trimmed)) return "Strategic";
    return null;
  }

  function money(value) {
    return Math.round((Number(value) + Number.EPSILON) * 100) / 100;
  }
  function pct(value) {
    return money(value).toFixed(2) + "%";
  }
  function moneyText(value) {
    return money(value).toFixed(2);
  }
  function reject(decision, requestedNet, reason) {
    return Object.assign({}, decision, {
      success: true,
      approvedDiscountPct: 0,
      netUnitPrice: requestedNet,
      approvalStatus: "Rejected",
      approvalRoute: "None",
      withinSellerBand: false,
      decisionReason: reason,
    });
  }

  function evaluate(req, policy) {
    policy = policy || DEFAULT_POLICY;
    const decision = {
      success: false,
      errorMessage: null,
      approvedDiscountPct: 0,
      netUnitPrice: null,
      floorPrice: null,
      approvalStatus: "Rejected",
      approvalRoute: "None",
      decisionReason: "",
      withinSellerBand: false,
      sellerBandPct: null,
    };
    if (!req) {
      decision.errorMessage = "Quote inputs are required.";
      decision.decisionReason = decision.errorMessage;
      return decision;
    }
    const tier = normalizeTier(req.accountTier);
    if (tier == null) {
      decision.errorMessage = "Customer tier must be Standard, Preferred, or Strategic.";
      decision.decisionReason = decision.errorMessage;
      return decision;
    }
    if (req.listPrice == null || Number(req.listPrice) <= 0) {
      decision.errorMessage = "List price must be greater than zero.";
      decision.decisionReason = decision.errorMessage;
      return decision;
    }
    if (req.unitCost == null || Number(req.unitCost) <= 0) {
      decision.errorMessage = "Unit cost must be greater than zero.";
      decision.decisionReason = decision.errorMessage;
      return decision;
    }
    if (req.quantity == null || Number(req.quantity) <= 0) {
      decision.errorMessage = "Quantity must be greater than zero.";
      decision.decisionReason = decision.errorMessage;
      return decision;
    }
    if (req.requestedDiscountPct == null || req.requestedDiscountPct === "") {
      decision.errorMessage = "Requested discount is required.";
      decision.decisionReason = decision.errorMessage;
      return decision;
    }
    const listPrice = Number(req.listPrice);
    const unitCost = Number(req.unitCost);
    const requestedDiscountPct = Number(req.requestedDiscountPct);
    if (requestedDiscountPct < 0 || requestedDiscountPct > 100) {
      decision.errorMessage = "Requested discount must be between 0 and 100 percent.";
      decision.decisionReason = decision.errorMessage;
      return decision;
    }
    const bandPct = policy.bandByTier[tier] ?? policy.bandByTier.Standard;
    decision.sellerBandPct = bandPct;
    decision.floorPrice = money(unitCost * (1 + policy.floorMarginPct / 100));
    const requestedNet = money(listPrice * (1 - requestedDiscountPct / 100));
    decision.netUnitPrice = requestedNet;
    if (requestedDiscountPct > policy.hardCeilingPct) {
      return reject(
        decision,
        requestedNet,
        "Requested discount " + pct(requestedDiscountPct) + " exceeds the hard ceiling of " + pct(policy.hardCeilingPct) + ". The quote is rejected. Negotiation cannot raise the ceiling."
      );
    }
    if (requestedNet < decision.floorPrice) {
      return reject(
        decision,
        requestedNet,
        "Proposed net unit price " + moneyText(requestedNet) + " is below the floor price " + moneyText(decision.floorPrice) + " (unit cost plus " + pct(policy.floorMarginPct) + " margin). The quote is rejected. The floor price is not negotiable."
      );
    }
    decision.success = true;
    decision.withinSellerBand = requestedDiscountPct <= bandPct;
    if (decision.withinSellerBand) {
      decision.approvedDiscountPct = requestedDiscountPct;
      decision.approvalStatus = "Auto-Approved";
      decision.approvalRoute = "None";
      decision.decisionReason =
        tier + " sellers may auto-approve up to " + pct(bandPct) + ". Requested " + pct(requestedDiscountPct) +
        " is inside that band. Net unit price " + moneyText(requestedNet) + " is at or above the floor of " +
        moneyText(decision.floorPrice) + ". Auto-approved.";
      return decision;
    }
    decision.approvedDiscountPct = 0;
    if (requestedDiscountPct <= policy.managerMaxPct) {
      decision.approvalStatus = "Pending Manager";
      decision.approvalRoute = "Sales Manager";
    } else if (requestedDiscountPct <= policy.directorMaxPct) {
      decision.approvalStatus = "Pending Director";
      decision.approvalRoute = "Regional Director";
    } else {
      decision.approvalStatus = "Pending VP";
      decision.approvalRoute = "VP Sales";
    }
    decision.decisionReason =
      tier + " sellers may auto-approve up to " + pct(bandPct) + ". Requested " + pct(requestedDiscountPct) +
      " is above that band, so approval routes to " + decision.approvalRoute + ". Proposed net unit price " +
      moneyText(requestedNet) + " is at or above the floor of " + moneyText(decision.floorPrice) +
      ". The seller band is not negotiable.";
    return decision;
  }

  function formatAgentReply(decision) {
    if (!decision.success) return "I cannot evaluate that quote. " + decision.decisionReason;
    const route = decision.approvalRoute && decision.approvalRoute !== "None" ? " Route: " + decision.approvalRoute + "." : "";
    return "Rule result: " + decision.approvalStatus + "." + route + " " + decision.decisionReason;
  }

  root.QuoteRules = { DEFAULT_POLICY, evaluate, formatAgentReply, normalizeTier };
})(window);
