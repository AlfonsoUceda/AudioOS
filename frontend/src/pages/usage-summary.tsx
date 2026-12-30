import type { UsageRow } from "../api/types.ts";

const money = (micros: number, currency: string) => {
  const amount = micros / 1_000_000;
  // Single takes cost fractions of a cent, so do not round those to zero.
  const digits = amount !== 0 && amount < 0.01 ? { maximumSignificantDigits: 1 } : {};
  return new Intl.NumberFormat("en-US", { style: "currency", currency, ...digits }).format(amount);
};

const cost = ({ cost_micros, cost_currency }: UsageRow) =>
  cost_micros !== null && cost_currency !== null ? money(cost_micros, cost_currency) : "Unknown";

/** Adds up each currency on its own, and says so when some costs are unknown. */
export function totalCost(rows: UsageRow[]) {
  const totals = new Map<string, number>();
  for (const { cost_micros, cost_currency } of rows) {
    if (cost_micros === null || cost_currency === null) continue;
    totals.set(cost_currency, (totals.get(cost_currency) ?? 0) + cost_micros);
  }
  const known = [...totals].map(([currency, micros]) => money(micros, currency)).join(" + ");
  const hasUnknown = rows.some((row) => row.cost_micros === null);
  if (!known) return "cost unknown";
  return hasUnknown ? `${known} plus unknown costs` : known;
}

export function UsageSummary({ rows }: { rows: UsageRow[] }) {
  if (rows.length === 0) return null;
  const takes = rows.reduce((sum, row) => sum + row.calls, 0);

  return (
    <details className="usage">
      <summary>
        Speech this month: {takes} {takes === 1 ? "take" : "takes"}, {totalCost(rows)}
      </summary>
      <table>
        <thead>
          <tr>
            <th scope="col">Project</th>
            <th scope="col">Provider</th>
            <th scope="col">Model</th>
            <th scope="col">Takes</th>
            <th scope="col">Characters</th>
            <th scope="col">Cost</th>
          </tr>
        </thead>
        <tbody>
          {rows.map((row) => (
            <tr key={[row.project_id, row.provider, row.model, row.cost_currency].join()}>
              <td>{row.project_name}</td>
              <td>{row.provider}</td>
              <td>{row.model}</td>
              <td>{row.calls}</td>
              <td>{row.characters.toLocaleString("en-US")}</td>
              <td>{cost(row)}</td>
            </tr>
          ))}
        </tbody>
      </table>
    </details>
  );
}
