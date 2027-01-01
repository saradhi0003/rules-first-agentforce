/**
 * Input validation for quote decisions. Kept separate so the rule engine
 * stays focused on bands, floor price, and approval routing.
 */
public with sharing class QuoteRuleValidator {
    /**
     * @description Returns a failed decision when inputs are incomplete or illegal.
     * @param req Commercial inputs for one quote.
     * @return Null when the request is valid; otherwise a failed decision.
     */
    public static QuoteRuleEngine.Decision validate(QuoteRuleEngine.Request req) {
        if (req == null) {
            return failed('Quote inputs are required.');
        }
        if (QuoteRuleSupport.normalizeTier(req.accountTier) == null) {
            return failed('Customer tier must be Standard, Preferred, or Strategic.');
        }
        String priceError = priceError(req);
        if (priceError != null) {
            return failed(priceError);
        }
        if (req.requestedDiscountPct == null) {
            return failed('Requested discount is required.');
        }
        if (req.requestedDiscountPct < 0 || req.requestedDiscountPct > 100) {
            return failed('Requested discount must be between 0 and 100 percent.');
        }
        return null;
    }

    private static String priceError(QuoteRuleEngine.Request req) {
        if (req.listPrice == null || req.listPrice <= 0) {
            return 'List price must be greater than zero.';
        }
        if (req.unitCost == null || req.unitCost <= 0) {
            return 'Unit cost must be greater than zero.';
        }
        if (req.quantity == null || req.quantity <= 0) {
            return 'Quantity must be greater than zero.';
        }
        return null;
    }

    private static QuoteRuleEngine.Decision failed(String message) {
        QuoteRuleEngine.Decision decision = new QuoteRuleEngine.Decision();
        decision.success = false;
        decision.errorMessage = message;
        decision.decisionReason = message;
        decision.approvalStatus = QuoteRuleEngine.STATUS_REJECTED;
        decision.approvalRoute = QuoteRuleEngine.ROUTE_NONE;
        decision.approvedDiscountPct = 0;
        decision.withinSellerBand = false;
        return decision;
    }
}
