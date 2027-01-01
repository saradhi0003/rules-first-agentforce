// Synthetic seed data for a scratch org. No real customers.
Account redcedar = new Account(Name = 'Redcedar Packaging', Customer_Tier__c = 'Standard');
Account blueharbor = new Account(Name = 'Blueharbor Crates', Customer_Tier__c = 'Preferred');
Account northpier = new Account(Name = 'Northpier Warehousing', Customer_Tier__c = 'Strategic');
insert new List<Account>{ redcedar, blueharbor, northpier };

insert new List<Quote__c>{
    new Quote__c(
        Account__c = redcedar.Id,
        Product_Code__c = 'NL-STRAP-40',
        Quantity__c = 12,
        List_Price__c = 100,
        Unit_Cost__c = 70,
        Requested_Discount_Pct__c = 8
    ),
    new Quote__c(
        Account__c = blueharbor.Id,
        Product_Code__c = 'NL-DOCK-12',
        Quantity__c = 3,
        List_Price__c = 250,
        Unit_Cost__c = 140,
        Requested_Discount_Pct__c = 9
    ),
    new Quote__c(
        Account__c = northpier.Id,
        Product_Code__c = 'NL-WRAP-08',
        Quantity__c = 40,
        List_Price__c = 48,
        Unit_Cost__c = 30,
        Requested_Discount_Pct__c = 12
    )
};
