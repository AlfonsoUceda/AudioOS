export const money = (micros: number, currency: string) => {
  const amount = micros / 1_000_000;
  // Single takes cost fractions of a cent, so do not round those to zero.
  const digits = amount !== 0 && amount < 0.01 ? { maximumSignificantDigits: 1 } : {};
  return new Intl.NumberFormat("en-US", { style: "currency", currency, ...digits }).format(amount);
};

/** What to say about the price of speech before someone approves it. Older estimates have no price. */
export function priceNote({ cost_micros: micros }: { cost_micros?: number | null }) {
  if (micros === 0) return "This is free.";
  if (micros) return `Expected price: ${money(micros, "USD")}.`;
  return "The price is not known. The provider may charge for this.";
}
