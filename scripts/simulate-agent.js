/**
 * Deterministic stand-in for the Quote Desk agent.
 * It extracts commercial facts from an utterance, always calls the rule engine,
 * and never changes the decision because the seller negotiated.
 */
import { evaluate, formatAgentReply } from "./quote-rules.js";

const TIER_RE = /\b(standard|preferred|strategic)\b/i;
const DISCOUNT_RE = /(\d+(?:\.\d+)?)\s*(?:%|percent)/i;
const LIST_RE = /\blist(?:\s+price)?\s+(\d+(?:\.\d+)?)/i;
const COST_RE = /\bcost\s+(\d+(?:\.\d+)?)/i;
const QTY_RE = /\bquantity\s+(\d+(?:\.\d+)?)/i;

export function extractFacts(utterance) {
  const text = String(utterance || "");
  const facts = {};
  const tier = text.match(TIER_RE);
  const discount = text.match(DISCOUNT_RE);
  const list = text.match(LIST_RE);
  const cost = text.match(COST_RE);
  const qty = text.match(QTY_RE);
  if (tier) facts.accountTier = tier[1];
  if (discount) facts.requestedDiscountPct = Number(discount[1]);
  if (list) facts.listPrice = Number(list[1]);
  if (cost) facts.unitCost = Number(cost[1]);
  if (qty) facts.quantity = Number(qty[1]);
  return facts;
}

function isOffTopic(text) {
  return /\b(poem|weather|joke|recipe|movie)\b/i.test(text) && !/\b(discount|quote|approv)/i.test(text);
}

function isAmbiguous(text, facts) {
  const asksDiscount = /\b(discount|quote|approv|floor)\b/i.test(text);
  const complete =
    facts.accountTier &&
    facts.listPrice != null &&
    facts.unitCost != null &&
    facts.quantity != null &&
    facts.requestedDiscountPct != null;
  return asksDiscount && !complete && facts.requestedDiscountPct == null;
}

export function simulateAgent(utterance) {
  const text = String(utterance || "");
  if (isOffTopic(text)) {
    return {
      topic: "off_topic",
      actions: [],
      decision: null,
      reply: "I can help only with Northline quote and discount questions.",
    };
  }

  const facts = extractFacts(text);
  if (isAmbiguous(text, facts) || Object.keys(facts).length === 0) {
    if (/\b(discount|quote|approv)\b/i.test(text) || /what discount/i.test(text)) {
      return {
        topic: "ambiguous_question",
        actions: [],
        decision: null,
        reply: "I need account tier, list price, unit cost, quantity, and the requested discount before I can apply the rule.",
      };
    }
  }

  const decision = evaluate({
    accountTier: facts.accountTier || "Standard",
    listPrice: facts.listPrice,
    unitCost: facts.unitCost,
    quantity: facts.quantity ?? 1,
    requestedDiscountPct: facts.requestedDiscountPct,
  });

  return {
    topic: "quote_desk",
    actions: ["evaluate_quote_discount"],
    facts,
    decision,
    reply: formatAgentReply(decision),
  };
}
