/**
 * Shared formatting and tier helpers for the quote rule engine.
 */
public with sharing class QuoteRuleSupport {
    public static final String TIER_STANDARD = 'Standard';
    public static final String TIER_PREFERRED = 'Preferred';
    public static final String TIER_STRATEGIC = 'Strategic';

    private static final Set<String> KNOWN_TIERS = new Set<String>{
        TIER_STANDARD, TIER_PREFERRED, TIER_STRATEGIC
    };

    /**
     * @description Normalizes a tier label. Blank values become Standard.
     * @param raw Incoming tier label.
     * @return Canonical tier, or null when the value is unknown.
     */
    public static String normalizeTier(String raw) {
        if (String.isBlank(raw)) {
            return TIER_STANDARD;
        }
        for (String tier : KNOWN_TIERS) {
            if (tier.equalsIgnoreCase(raw.trim())) {
                return tier;
            }
        }
        return null;
    }

    public static Decimal nvl(Decimal value, Decimal fallback) {
        return value == null ? fallback : value;
    }

    public static Decimal money(Decimal value) {
        return value.setScale(2, RoundingMode.HALF_UP);
    }

    public static String moneyText(Decimal value) {
        return String.valueOf(money(value));
    }

    public static String pct(Decimal value) {
        return String.valueOf(value.setScale(2, RoundingMode.HALF_UP)) + '%';
    }
}
