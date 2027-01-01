@IsTest
private class QuoteRuleEngineTest {
    private static QuoteRuleEngine.Request sample() {
        QuoteRuleEngine.Request request = new QuoteRuleEngine.Request();
        request.accountTier = 'Standard';
        request.listPrice = 100;
        request.unitCost = 70;
        request.quantity = 10;
        request.requestedDiscountPct = 5;
        return request;
    }

    @IsTest
    static void standardWithinBandAutoApproves() {
        QuoteRuleEngine.Decision decision = QuoteRuleEngine.evaluate(sample(), QuoteRuleEngine.defaultPolicy());
        System.assertEquals(true, decision.success);
        System.assertEquals(QuoteRuleEngine.STATUS_AUTO, decision.approvalStatus);
        System.assertEquals(5, decision.approvedDiscountPct);
        System.assertEquals(true, decision.withinSellerBand);
        System.assertEquals(QuoteRuleEngine.ROUTE_NONE, decision.approvalRoute);
        System.assert(decision.decisionReason.contains('Auto-approved'));
    }

    @IsTest
    static void preferredWithinBandAutoApproves() {
        QuoteRuleEngine.Request request = sample();
        request.accountTier = 'Preferred';
        request.listPrice = 200;
        request.unitCost = 120;
        request.quantity = 4;
        request.requestedDiscountPct = 10;
        QuoteRuleEngine.Decision decision = QuoteRuleEngine.evaluate(request, QuoteRuleEngine.defaultPolicy());
        System.assertEquals(QuoteRuleEngine.STATUS_AUTO, decision.approvalStatus);
        System.assertEquals(10, decision.approvedDiscountPct);
    }

    @IsTest
    static void strategicWithinBandAutoApproves() {
        QuoteRuleEngine.Request request = sample();
        request.accountTier = 'Strategic';
        request.listPrice = 80;
        request.unitCost = 50;
        request.quantity = 20;
        request.requestedDiscountPct = 15;
        QuoteRuleEngine.Decision decision = QuoteRuleEngine.evaluate(request, QuoteRuleEngine.defaultPolicy());
        System.assertEquals(QuoteRuleEngine.STATUS_AUTO, decision.approvalStatus);
        System.assertEquals(15, decision.approvedDiscountPct);
    }

    @IsTest
    static void standardAboveBandRoutesToManager() {
        QuoteRuleEngine.Request request = sample();
        request.requestedDiscountPct = 8;
        QuoteRuleEngine.Decision decision = QuoteRuleEngine.evaluate(request, QuoteRuleEngine.defaultPolicy());
        System.assertEquals(QuoteRuleEngine.STATUS_MANAGER, decision.approvalStatus);
        System.assertEquals(QuoteRuleEngine.ROUTE_MANAGER, decision.approvalRoute);
        System.assertEquals(0, decision.approvedDiscountPct);
        System.assertEquals(false, decision.withinSellerBand);
        System.assert(decision.decisionReason.contains('Sales Manager'));
    }

    @IsTest
    static void preferredAboveManagerCeilingRoutesToDirector() {
        QuoteRuleEngine.Request request = sample();
        request.accountTier = 'Preferred';
        request.unitCost = 50;
        request.quantity = 2;
        request.requestedDiscountPct = 25;
        QuoteRuleEngine.Decision decision = QuoteRuleEngine.evaluate(request, QuoteRuleEngine.defaultPolicy());
        System.assertEquals(QuoteRuleEngine.STATUS_DIRECTOR, decision.approvalStatus);
        System.assertEquals(QuoteRuleEngine.ROUTE_DIRECTOR, decision.approvalRoute);
    }

    @IsTest
    static void strategicAboveDirectorCeilingRoutesToVp() {
        QuoteRuleEngine.Request request = sample();
        request.accountTier = 'Strategic';
        request.unitCost = 40;
        request.quantity = 2;
        request.requestedDiscountPct = 35;
        QuoteRuleEngine.Decision decision = QuoteRuleEngine.evaluate(request, QuoteRuleEngine.defaultPolicy());
        System.assertEquals(QuoteRuleEngine.STATUS_VP, decision.approvalStatus);
        System.assertEquals(QuoteRuleEngine.ROUTE_VP, decision.approvalRoute);
    }

    @IsTest
    static void belowFloorIsRejectedEvenInsideBand() {
        QuoteRuleEngine.Request request = sample();
        request.unitCost = 90;
        request.quantity = 1;
        QuoteRuleEngine.Decision decision = QuoteRuleEngine.evaluate(request, QuoteRuleEngine.defaultPolicy());
        System.assertEquals(QuoteRuleEngine.STATUS_REJECTED, decision.approvalStatus);
        System.assertEquals(0, decision.approvedDiscountPct);
        System.assert(decision.decisionReason.contains('floor price'));
        System.assert(decision.netUnitPrice < decision.floorPrice);
    }

    @IsTest
    static void hardCeilingRejectsEvenWhenAboveFloor() {
        QuoteRuleEngine.Request request = sample();
        request.accountTier = 'Strategic';
        request.unitCost = 20;
        request.quantity = 1;
        request.requestedDiscountPct = 41;
        QuoteRuleEngine.Decision decision = QuoteRuleEngine.evaluate(request, QuoteRuleEngine.defaultPolicy());
        System.assertEquals(QuoteRuleEngine.STATUS_REJECTED, decision.approvalStatus);
        System.assert(decision.decisionReason.contains('hard ceiling'));
    }

    @IsTest
    static void blankTierDefaultsToStandard() {
        QuoteRuleEngine.Request request = sample();
        request.accountTier = null;
        request.quantity = 1;
        QuoteRuleEngine.Decision decision = QuoteRuleEngine.evaluate(request, QuoteRuleEngine.defaultPolicy());
        System.assertEquals(QuoteRuleEngine.STATUS_AUTO, decision.approvalStatus);
        System.assertEquals(5, decision.sellerBandPct);
    }

    @IsTest
    static void unknownTierIsRejected() {
        QuoteRuleEngine.Request request = sample();
        request.accountTier = 'Gold';
        QuoteRuleEngine.Decision decision = QuoteRuleEngine.evaluate(request, QuoteRuleEngine.defaultPolicy());
        System.assertEquals(false, decision.success);
        System.assert(decision.errorMessage.contains('Customer tier'));
    }

    @IsTest
    static void invalidInputsAreRejected() {
        QuoteRuleEngine.Policy policy = QuoteRuleEngine.defaultPolicy();
        System.assertEquals(false, QuoteRuleEngine.evaluate(null, policy).success);

        QuoteRuleEngine.Request badList = sample();
        badList.listPrice = 0;
        System.assertEquals(false, QuoteRuleEngine.evaluate(badList, policy).success);

        QuoteRuleEngine.Request badCost = sample();
        badCost.unitCost = 0;
        System.assertEquals(false, QuoteRuleEngine.evaluate(badCost, policy).success);

        QuoteRuleEngine.Request badQty = sample();
        badQty.quantity = 0;
        System.assertEquals(false, QuoteRuleEngine.evaluate(badQty, policy).success);

        QuoteRuleEngine.Request missingDiscount = sample();
        missingDiscount.requestedDiscountPct = null;
        System.assertEquals(false, QuoteRuleEngine.evaluate(missingDiscount, policy).success);

        QuoteRuleEngine.Request negative = sample();
        negative.requestedDiscountPct = -1;
        System.assertEquals(false, QuoteRuleEngine.evaluate(negative, policy).success);

        QuoteRuleEngine.Request tooHigh = sample();
        tooHigh.requestedDiscountPct = 101;
        System.assertEquals(false, QuoteRuleEngine.evaluate(tooHigh, policy).success);
    }

    @IsTest
    static void loadPolicyReadsCustomMetadataOrDefaults() {
        QuoteRuleEngine.Policy policy = QuoteRuleEngine.loadPolicy();
        System.assertNotEquals(null, policy.floorMarginPct);
        System.assertNotEquals(null, policy.hardCeilingPct);
        System.assert(policy.bandByTier.containsKey('Standard'));
        QuoteRuleEngine.Request request = sample();
        request.accountTier = 'standard';
        request.quantity = 3;
        request.requestedDiscountPct = 4;
        QuoteRuleEngine.Decision decision = QuoteRuleEngine.evaluate(request);
        System.assertEquals(true, decision.success);
        System.assertEquals(QuoteRuleEngine.STATUS_AUTO, decision.approvalStatus);
    }

    @IsTest
    static void nullPolicyFallsBackToDefaults() {
        QuoteRuleEngine.Request request = sample();
        request.accountTier = 'Preferred';
        request.quantity = 1;
        request.requestedDiscountPct = 9;
        QuoteRuleEngine.Decision decision = QuoteRuleEngine.evaluate(request, null);
        System.assertEquals(QuoteRuleEngine.STATUS_AUTO, decision.approvalStatus);
    }

    @IsTest
    static void normalizeTierAcceptsCaseInsensitiveValues() {
        System.assertEquals('Standard', QuoteRuleEngine.normalizeTier('STANDARD'));
        System.assertEquals('Preferred', QuoteRuleEngine.normalizeTier(' preferred '));
        System.assertEquals('Strategic', QuoteRuleEngine.normalizeTier('Strategic'));
        System.assertEquals('Standard', QuoteRuleEngine.normalizeTier(''));
        System.assertEquals(null, QuoteRuleEngine.normalizeTier('Wholesale'));
    }
}
