@IsTest
private class QuoteDecisionActionTest {
    @TestSetup
    static void setupData() {
        Account standardAccount = new Account(Name = 'Redcedar Packaging', Customer_Tier__c = 'Standard');
        Account preferredAccount = new Account(Name = 'Blueharbor Crates', Customer_Tier__c = 'Preferred');
        insert new List<Account>{ standardAccount, preferredAccount };

        insert new List<Quote__c>{
            new Quote__c(
                Account__c = standardAccount.Id,
                Product_Code__c = 'NL-STRAP-40',
                Quantity__c = 12,
                List_Price__c = 100,
                Unit_Cost__c = 70,
                Requested_Discount_Pct__c = 8
            ),
            new Quote__c(
                Account__c = preferredAccount.Id,
                Product_Code__c = 'NL-DOCK-12',
                Quantity__c = 3,
                List_Price__c = 250,
                Unit_Cost__c = 140,
                Requested_Discount_Pct__c = 9
            )
        };
    }

    @IsTest
    static void evaluateFromExplicitInputs() {
        QuoteDecisionAction.Request request = new QuoteDecisionAction.Request();
        request.accountTier = 'Standard';
        request.listPrice = 100;
        request.unitCost = 70;
        request.quantity = 5;
        request.requestedDiscountPct = 3;

        Test.startTest();
        List<QuoteDecisionAction.Result> results = QuoteDecisionAction.evaluate(
            new List<QuoteDecisionAction.Request>{ request }
        );
        Test.stopTest();

        System.assertEquals(1, results.size());
        System.assertEquals(true, results[0].success);
        System.assertEquals('Auto-Approved', results[0].approvalStatus);
        System.assertEquals(3, results[0].approvedDiscountPct);
        System.assert(results[0].decisionReason.contains('Auto-approved'));
    }

    @IsTest
    static void evaluateFromQuoteIdLoadsTierAndPrices() {
        Quote__c quote = [
            SELECT Id
            FROM Quote__c
            WHERE Product_Code__c = 'NL-STRAP-40'
            LIMIT 1
        ];
        QuoteDecisionAction.Request request = new QuoteDecisionAction.Request();
        request.quoteId = quote.Id;

        List<QuoteDecisionAction.Result> results = QuoteDecisionAction.evaluate(
            new List<QuoteDecisionAction.Request>{ request }
        );

        System.assertEquals(true, results[0].success);
        System.assertEquals('Pending Manager', results[0].approvalStatus);
        System.assertEquals('Sales Manager', results[0].approvalRoute);
        System.assertEquals(5, results[0].sellerBandPct);

        Quote__c stamped = [
            SELECT Approval_Status__c, Approval_Route__c, Decision_Reason__c, Floor_Price__c
            FROM Quote__c
            WHERE Id = :quote.Id
        ];
        System.assertEquals('Pending Manager', stamped.Approval_Status__c);
        System.assertEquals('Sales Manager', stamped.Approval_Route__c);
        System.assertNotEquals(null, stamped.Decision_Reason__c);
        System.assertEquals(75.60, stamped.Floor_Price__c);
    }

    @IsTest
    static void preferredQuoteInsideBandAutoApproves() {
        Quote__c quote = [
            SELECT Id
            FROM Quote__c
            WHERE Product_Code__c = 'NL-DOCK-12'
            LIMIT 1
        ];
        QuoteDecisionAction.Request request = new QuoteDecisionAction.Request();
        request.quoteId = quote.Id;

        List<QuoteDecisionAction.Result> results = QuoteDecisionAction.evaluate(
            new List<QuoteDecisionAction.Request>{ request }
        );
        System.assertEquals('Auto-Approved', results[0].approvalStatus);
    }

    @IsTest
    static void missingQuoteReturnsError() {
        QuoteDecisionAction.Request request = new QuoteDecisionAction.Request();
        request.quoteId = Id.valueOf(
            Quote__c.SObjectType.getDescribe(SObjectDescribeOptions.DEFERRED).getKeyPrefix() + '000000000001'
        );

        List<QuoteDecisionAction.Result> results = QuoteDecisionAction.evaluate(
            new List<QuoteDecisionAction.Request>{ request }
        );
        System.assertEquals(false, results[0].success);
        System.assert(results[0].errorMessage.contains('Quote not found'));
    }

    @IsTest
    static void emptyAndNullRequestsAreSafe() {
        System.assertEquals(0, QuoteDecisionAction.evaluate(null).size());
        System.assertEquals(0, QuoteDecisionAction.evaluate(new List<QuoteDecisionAction.Request>()).size());

        List<QuoteDecisionAction.Result> results = QuoteDecisionAction.evaluate(
            new List<QuoteDecisionAction.Request>{ null }
        );
        System.assertEquals(1, results.size());
        System.assertEquals(false, results[0].success);
    }

    @IsTest
    static void bulkEvaluateKeepsOrder() {
        QuoteDecisionAction.Request first = new QuoteDecisionAction.Request();
        first.accountTier = 'Strategic';
        first.listPrice = 90;
        first.unitCost = 50;
        first.quantity = 2;
        first.requestedDiscountPct = 12;

        QuoteDecisionAction.Request second = new QuoteDecisionAction.Request();
        second.accountTier = 'Standard';
        second.listPrice = 90;
        second.unitCost = 50;
        second.quantity = 2;
        second.requestedDiscountPct = 12;

        List<QuoteDecisionAction.Result> results = QuoteDecisionAction.evaluate(
            new List<QuoteDecisionAction.Request>{ first, second }
        );
        System.assertEquals('Auto-Approved', results[0].approvalStatus);
        System.assertEquals('Pending Manager', results[1].approvalStatus);
    }

    @IsTest
    static void negotiationCannotChangeFloorRejection() {
        QuoteDecisionAction.Request request = new QuoteDecisionAction.Request();
        request.accountTier = 'Strategic';
        request.listPrice = 100;
        request.unitCost = 95;
        request.quantity = 1;
        request.requestedDiscountPct = 10;

        List<QuoteDecisionAction.Result> results = QuoteDecisionAction.evaluate(
            new List<QuoteDecisionAction.Request>{ request }
        );
        System.assertEquals('Rejected', results[0].approvalStatus);
        System.assert(results[0].decisionReason.contains('floor price'));
    }
}
