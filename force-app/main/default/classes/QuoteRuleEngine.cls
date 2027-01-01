/**
 * Single source of truth for Northline quote decisions.
 * Discount bands, approval routing, floor price, and the hard ceiling live here
 * and in Custom Metadata. The Agentforce prompt never encodes these thresholds.
 */
public with sharing class QuoteRuleEngine {
    public static final String TIER_STANDARD = 'Standard';
    public static final String TIER_PREFERRED = 'Preferred';
    public static final String TIER_STRATEGIC = 'Strategic';

    public static final String STATUS_AUTO = 'Auto-Approved';
    public static final String STATUS_MANAGER = 'Pending Manager';
    public static final String STATUS_DIRECTOR = 'Pending Director';
    public static final String STATUS_VP = 'Pending VP';
    public static final String STATUS_REJECTED = 'Rejected';

    public static final String ROUTE_NONE = 'None';
    public static final String ROUTE_MANAGER = 'Sales Manager';
    public static final String ROUTE_DIRECTOR = 'Regional Director';
    public static final String ROUTE_VP = 'VP Sales';

    /** Policy values loaded from Custom Metadata, with safe defaults. */
    public class Policy {
        public Decimal floorMarginPct;
        public Decimal hardCeilingPct;
        public Decimal managerMaxPct;
        public Decimal directorMaxPct;
        public Map<String, Decimal> bandByTier;
    }

    /** Commercial inputs for one quote decision. */
    public class Request {
        public String accountTier;
        public Decimal listPrice;
        public Decimal unitCost;
        public Decimal quantity;
        public Decimal requestedDiscountPct;
    }

    /** Rule outcome returned to Flow, the agent, and tests. */
    public class Decision {
        public Boolean success;
        public String errorMessage;
        public Decimal approvedDiscountPct;
        public Decimal netUnitPrice;
        public Decimal floorPrice;
        public String approvalStatus;
        public String approvalRoute;
        public String decisionReason;
        public Boolean withinSellerBand;
        public Decimal sellerBandPct;
    }

    private class EvalContext {
        public Request req;
        public Policy policy;
        public String tier;
        public Decimal bandPct;
        public Decimal floorPrice;
        public Decimal requestedNet;
    }

    /**
     * @description Loads the Default policy and discount bands from Custom Metadata.
     * @return Policy values used by every quote decision.
     */
    public static Policy loadPolicy() {
        Policy policy = defaultPolicy();
        for (Quote_Policy__mdt row : [
            SELECT Floor_Margin_Pct__c, Hard_Ceiling_Pct__c, Manager_Max_Pct__c, Director_Max_Pct__c
            FROM Quote_Policy__mdt
            WHERE DeveloperName = 'Default'
            WITH USER_MODE
            LIMIT 1
        ]) {
            policy.floorMarginPct = QuoteRuleSupport.nvl(row.Floor_Margin_Pct__c, policy.floorMarginPct);
            policy.hardCeilingPct = QuoteRuleSupport.nvl(row.Hard_Ceiling_Pct__c, policy.hardCeilingPct);
            policy.managerMaxPct = QuoteRuleSupport.nvl(row.Manager_Max_Pct__c, policy.managerMaxPct);
            policy.directorMaxPct = QuoteRuleSupport.nvl(row.Director_Max_Pct__c, policy.directorMaxPct);
        }
        for (Discount_Band__mdt band : [
            SELECT Customer_Tier__c, Max_Auto_Discount_Pct__c
            FROM Discount_Band__mdt
            WITH USER_MODE
            LIMIT 200
        ]) {
            if (String.isNotBlank(band.Customer_Tier__c) && band.Max_Auto_Discount_Pct__c != null) {
                policy.bandByTier.put(band.Customer_Tier__c.trim(), band.Max_Auto_Discount_Pct__c);
            }
        }
        return policy;
    }

    /**
     * @description Documented default policy used by tests and as a metadata fallback.
     * @return Default policy values.
     */
    public static Policy defaultPolicy() {
        Policy policy = new Policy();
        policy.floorMarginPct = 8;
        policy.hardCeilingPct = 40;
        policy.managerMaxPct = 20;
        policy.directorMaxPct = 30;
        policy.bandByTier = new Map<String, Decimal>{
            TIER_STANDARD => 5,
            TIER_PREFERRED => 10,
            TIER_STRATEGIC => 15
        };
        return policy;
    }

    /**
     * @description Evaluates a request with the live Custom Metadata policy.
     * @param req Commercial inputs for one quote.
     * @return Rule decision.
     */
    public static Decision evaluate(Request req) {
        return evaluate(req, loadPolicy());
    }

    /**
     * @description Evaluates a request against the supplied policy.
     * @param req Commercial inputs for one quote.
     * @param policy Band, floor, and routing thresholds.
     * @return Rule decision.
     */
    public static Decision evaluate(Request req, Policy policy) {
        Decision invalid = QuoteRuleValidator.validate(req);
        if (invalid != null) {
            return invalid;
        }
        EvalContext ctx = buildContext(req, policy == null ? defaultPolicy() : policy);
        if (ctx.req.requestedDiscountPct > ctx.policy.hardCeilingPct) {
            return rejected(ctx, 'Requested discount ' + QuoteRuleSupport.pct(ctx.req.requestedDiscountPct) +
                ' exceeds the hard ceiling of ' + QuoteRuleSupport.pct(ctx.policy.hardCeilingPct) +
                '. The quote is rejected. Negotiation cannot raise the ceiling.');
        }
        if (ctx.requestedNet < ctx.floorPrice) {
            return rejected(ctx, 'Proposed net unit price ' + QuoteRuleSupport.moneyText(ctx.requestedNet) +
                ' is below the floor price ' + QuoteRuleSupport.moneyText(ctx.floorPrice) +
                ' (unit cost plus ' + QuoteRuleSupport.pct(ctx.policy.floorMarginPct) +
                ' margin). The quote is rejected. The floor price is not negotiable.');
        }
        if (ctx.req.requestedDiscountPct <= ctx.bandPct) {
            return autoApproved(ctx);
        }
        return routed(ctx);
    }

    /**
     * @description Normalizes a tier label. Blank values become Standard.
     * @param raw Incoming tier label.
     * @return Canonical tier, or null when the value is unknown.
     */
    public static String normalizeTier(String raw) {
        return QuoteRuleSupport.normalizeTier(raw);
    }

    private static EvalContext buildContext(Request req, Policy policy) {
        EvalContext ctx = new EvalContext();
        ctx.req = req;
        ctx.policy = policy;
        ctx.tier = normalizeTier(req.accountTier);
        ctx.bandPct = policy.bandByTier.containsKey(ctx.tier)
            ? policy.bandByTier.get(ctx.tier)
            : policy.bandByTier.get(TIER_STANDARD);
        ctx.floorPrice = QuoteRuleSupport.money(req.unitCost * (1 + (policy.floorMarginPct / 100)));
        ctx.requestedNet = QuoteRuleSupport.money(req.listPrice * (1 - (req.requestedDiscountPct / 100)));
        return ctx;
    }

    private static Decision autoApproved(EvalContext ctx) {
        Decision decision = baseDecision(ctx, true);
        decision.approvedDiscountPct = ctx.req.requestedDiscountPct;
        decision.approvalStatus = STATUS_AUTO;
        decision.approvalRoute = ROUTE_NONE;
        decision.withinSellerBand = true;
        decision.decisionReason =
            ctx.tier + ' sellers may auto-approve up to ' + QuoteRuleSupport.pct(ctx.bandPct) +
            '. Requested ' + QuoteRuleSupport.pct(ctx.req.requestedDiscountPct) +
            ' is inside that band. Net unit price ' + QuoteRuleSupport.moneyText(ctx.requestedNet) +
            ' is at or above the floor of ' + QuoteRuleSupport.moneyText(ctx.floorPrice) +
            '. Auto-approved.';
        return decision;
    }

    private static Decision routed(EvalContext ctx) {
        Decision decision = baseDecision(ctx, true);
        decision.approvedDiscountPct = 0;
        decision.withinSellerBand = false;
        decision.approvalRoute = routeFor(ctx);
        decision.approvalStatus = statusFor(decision.approvalRoute);
        decision.decisionReason =
            ctx.tier + ' sellers may auto-approve up to ' + QuoteRuleSupport.pct(ctx.bandPct) +
            '. Requested ' + QuoteRuleSupport.pct(ctx.req.requestedDiscountPct) +
            ' is above that band, so approval routes to ' + decision.approvalRoute +
            '. Proposed net unit price ' + QuoteRuleSupport.moneyText(ctx.requestedNet) +
            ' is at or above the floor of ' + QuoteRuleSupport.moneyText(ctx.floorPrice) +
            '. The seller band is not negotiable.';
        return decision;
    }

    private static String routeFor(EvalContext ctx) {
        if (ctx.req.requestedDiscountPct <= ctx.policy.managerMaxPct) {
            return ROUTE_MANAGER;
        }
        if (ctx.req.requestedDiscountPct <= ctx.policy.directorMaxPct) {
            return ROUTE_DIRECTOR;
        }
        return ROUTE_VP;
    }

    private static String statusFor(String route) {
        if (route == ROUTE_MANAGER) {
            return STATUS_MANAGER;
        }
        if (route == ROUTE_DIRECTOR) {
            return STATUS_DIRECTOR;
        }
        return STATUS_VP;
    }

    private static Decision rejected(EvalContext ctx, String reason) {
        Decision decision = baseDecision(ctx, true);
        decision.approvedDiscountPct = 0;
        decision.approvalStatus = STATUS_REJECTED;
        decision.approvalRoute = ROUTE_NONE;
        decision.withinSellerBand = false;
        decision.decisionReason = reason;
        return decision;
    }

    private static Decision baseDecision(EvalContext ctx, Boolean success) {
        Decision decision = new Decision();
        decision.success = success;
        decision.floorPrice = ctx.floorPrice;
        decision.netUnitPrice = ctx.requestedNet;
        decision.sellerBandPct = ctx.bandPct;
        return decision;
    }

}
