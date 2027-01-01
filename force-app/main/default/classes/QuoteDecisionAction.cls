/**
 * Invocable action used by the Quote Desk agent and by the record-triggered Flow.
 * Field names match the Agent Script action inputs and outputs exactly.
 * When a quote Id is supplied, Apex stamps the decision onto the record so Flow
 * does not update the same record in an after-save path.
 */
public with sharing class QuoteDecisionAction {
    @TestVisible
    private static Boolean skipStamp = false;

    /** Inputs accepted from Agent Script or Flow. */
    public class Request {
        @InvocableVariable(label='Quote Id' description='Optional Quote__c Id. When set, missing inputs are loaded from the record.' required=false)
        public Id quoteId;

        @InvocableVariable(label='Account Tier' description='Standard, Preferred, or Strategic.' required=false)
        public String accountTier;

        @InvocableVariable(label='List Price' description='List unit price before discount.' required=false)
        public Decimal listPrice;

        @InvocableVariable(label='Unit Cost' description='Unit cost used to compute the floor price.' required=false)
        public Decimal unitCost;

        @InvocableVariable(label='Quantity' description='Units requested.' required=false)
        public Decimal quantity;

        @InvocableVariable(label='Requested Discount Pct' description='Discount percent the seller asked for.' required=false)
        public Decimal requestedDiscountPct;
    }

    /** Outputs returned to Agent Script or Flow. */
    public class Result {
        @InvocableVariable(label='Success' description='Whether the rule engine produced a decision.')
        public Boolean success;

        @InvocableVariable(label='Error Message' description='Validation error when success is false.')
        public String errorMessage;

        @InvocableVariable(label='Approved Discount Pct' description='Discount Apex allowed. Zero when pending or rejected.')
        public Decimal approvedDiscountPct;

        @InvocableVariable(label='Net Unit Price' description='List price after the requested discount.')
        public Decimal netUnitPrice;

        @InvocableVariable(label='Floor Price' description='Minimum allowed net unit price.')
        public Decimal floorPrice;

        @InvocableVariable(label='Approval Status' description='Auto-Approved, Pending Manager, Pending Director, Pending VP, or Rejected.')
        public String approvalStatus;

        @InvocableVariable(label='Approval Route' description='None, Sales Manager, Regional Director, or VP Sales.')
        public String approvalRoute;

        @InvocableVariable(label='Decision Reason' description='Rule explanation the agent must relay without rewriting the outcome.')
        public String decisionReason;

        @InvocableVariable(label='Within Seller Band' description='True when the request is inside the seller auto-approval band.')
        public Boolean withinSellerBand;

        @InvocableVariable(label='Seller Band Pct' description='Auto-approval ceiling for the account tier.')
        public Decimal sellerBandPct;
    }

    /**
     * @description Evaluates each request with QuoteRuleEngine and stamps saved quotes.
     * @param requests Quote facts or quote Ids from the agent or Flow.
     * @return One decision per request, in the same order.
     */
    @InvocableMethod(
        label='Evaluate Quote Discount'
        description='Applies Northline discount bands, floor price, and approval routing. The agent must use this result.'
    )
    public static List<Result> evaluate(List<Request> requests) {
        List<Result> results = new List<Result>();
        if (requests == null || requests.isEmpty()) {
            return results;
        }

        Map<Id, Quote__c> quotesById = loadQuotes(requests);
        QuoteRuleEngine.Policy policy = QuoteRuleEngine.loadPolicy();
        List<Quote__c> stamps = new List<Quote__c>();

        for (Request req : requests) {
            QuoteRuleEngine.Decision decision = decide(req, quotesById, policy);
            results.add(toResult(decision));
            Quote__c stamp = buildStamp(req, quotesById, decision);
            if (stamp != null) {
                stamps.add(stamp);
            }
        }

        stampQuotes(stamps);
        return results;
    }

    @TestVisible
    private static QuoteRuleEngine.Decision decide(
        Request req,
        Map<Id, Quote__c> quotesById,
        QuoteRuleEngine.Policy policy
    ) {
        if (req == null) {
            return QuoteRuleEngine.evaluate(null, policy);
        }
        if (req.quoteId != null && (quotesById == null || !quotesById.containsKey(req.quoteId))) {
            return missingQuote();
        }
        return QuoteRuleEngine.evaluate(hydrate(req, quotesById), policy);
    }

    private static Map<Id, Quote__c> loadQuotes(List<Request> requests) {
        Set<Id> quoteIds = new Set<Id>();
        for (Request req : requests) {
            if (req != null && req.quoteId != null) {
                quoteIds.add(req.quoteId);
            }
        }
        if (quoteIds.isEmpty()) {
            return new Map<Id, Quote__c>();
        }
        return new Map<Id, Quote__c>([
            SELECT Id, Account__c, Account__r.Customer_Tier__c, List_Price__c, Unit_Cost__c,
                Quantity__c, Requested_Discount_Pct__c, Approval_Status__c, Decision_Reason__c,
                Floor_Price__c, Net_Unit_Price__c, Approved_Discount_Pct__c, Approval_Route__c,
                Within_Seller_Band__c
            FROM Quote__c
            WHERE Id IN :quoteIds
            WITH USER_MODE
        ]);
    }

    private static QuoteRuleEngine.Request hydrate(Request req, Map<Id, Quote__c> quotesById) {
        QuoteRuleEngine.Request engineReq = new QuoteRuleEngine.Request();
        engineReq.accountTier = req.accountTier;
        engineReq.listPrice = req.listPrice;
        engineReq.unitCost = req.unitCost;
        engineReq.quantity = req.quantity;
        engineReq.requestedDiscountPct = req.requestedDiscountPct;
        if (req.quoteId == null) {
            return engineReq;
        }
        Quote__c quote = quotesById.get(req.quoteId);
        if (String.isBlank(engineReq.accountTier) && quote.Account__r != null) {
            engineReq.accountTier = quote.Account__r.Customer_Tier__c;
        }
        if (engineReq.listPrice == null) {
            engineReq.listPrice = quote.List_Price__c;
        }
        if (engineReq.unitCost == null) {
            engineReq.unitCost = quote.Unit_Cost__c;
        }
        if (engineReq.quantity == null) {
            engineReq.quantity = quote.Quantity__c;
        }
        if (engineReq.requestedDiscountPct == null) {
            engineReq.requestedDiscountPct = quote.Requested_Discount_Pct__c;
        }
        return engineReq;
    }

    private static Quote__c buildStamp(
        Request req,
        Map<Id, Quote__c> quotesById,
        QuoteRuleEngine.Decision decision
    ) {
        if (req == null || req.quoteId == null || quotesById == null || !quotesById.containsKey(req.quoteId)) {
            return null;
        }
        Quote__c current = quotesById.get(req.quoteId);
        if (alreadyStamped(current, decision)) {
            return null;
        }
        return new Quote__c(
            Id = req.quoteId,
            Approved_Discount_Pct__c = decision.approvedDiscountPct,
            Net_Unit_Price__c = decision.netUnitPrice,
            Floor_Price__c = decision.floorPrice,
            Approval_Status__c = decision.approvalStatus,
            Approval_Route__c = decision.approvalRoute,
            Decision_Reason__c = decision.decisionReason,
            Within_Seller_Band__c = decision.withinSellerBand == true
        );
    }

    private static Boolean alreadyStamped(Quote__c current, QuoteRuleEngine.Decision decision) {
        return current.Approval_Status__c == decision.approvalStatus &&
            current.Decision_Reason__c == decision.decisionReason &&
            current.Floor_Price__c == decision.floorPrice &&
            current.Net_Unit_Price__c == decision.netUnitPrice;
    }

    private static void stampQuotes(List<Quote__c> stamps) {
        if (skipStamp || stamps.isEmpty()) {
            return;
        }
        skipStamp = true;
        Database.update(stamps, AccessLevel.SYSTEM_MODE);
        skipStamp = false;
    }

    private static QuoteRuleEngine.Decision missingQuote() {
        QuoteRuleEngine.Decision missing = new QuoteRuleEngine.Decision();
        missing.success = false;
        missing.errorMessage = 'Quote not found or not visible to the running user.';
        missing.decisionReason = missing.errorMessage;
        missing.approvalStatus = QuoteRuleEngine.STATUS_REJECTED;
        missing.approvalRoute = QuoteRuleEngine.ROUTE_NONE;
        missing.approvedDiscountPct = 0;
        missing.withinSellerBand = false;
        return missing;
    }

    private static Result toResult(QuoteRuleEngine.Decision decision) {
        Result result = new Result();
        result.success = decision.success;
        result.errorMessage = decision.errorMessage;
        result.approvedDiscountPct = decision.approvedDiscountPct;
        result.netUnitPrice = decision.netUnitPrice;
        result.floorPrice = decision.floorPrice;
        result.approvalStatus = decision.approvalStatus;
        result.approvalRoute = decision.approvalRoute;
        result.decisionReason = decision.decisionReason;
        result.withinSellerBand = decision.withinSellerBand;
        result.sellerBandPct = decision.sellerBandPct;
        return result;
    }
}
