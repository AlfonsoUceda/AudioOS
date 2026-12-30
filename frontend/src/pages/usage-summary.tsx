import type { UsageRow } from "../api/types.ts";
import { money } from "../money.ts";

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

/** Requests to the assistant's language model have no characters, and voice previews have no project. */
export function countCalls(rows: UsageRow[]) {
  let takes = 0;
  let previews = 0;
  let requests = 0;
  for (const { project_id, calls, characters } of rows) {
    if (characters === null) requests += calls;
    else if (project_id === null) previews += calls;
    else takes += calls;
  }
  const parts = [];
  if (takes > 0) parts.push(`${takes} ${takes === 1 ? "take" : "takes"}`);
  if (previews > 0) parts.push(`${previews} voice ${previews === 1 ? "preview" : "previews"}`);
  if (requests > 0) parts.push(`${requests} assistant ${requests === 1 ? "request" : "requests"}`);
  return new Intl.ListFormat("en").format(parts);
}

export function UsageSummary({ rows }: { rows: UsageRow[] }) {
  if (rows.length === 0) return null;

  return (
    <details className="usage">
      <summary>
        This month: {countCalls(rows)}, {totalCost(rows)}
      </summary>
      <div className="scroll">
        <table>
          <thead>
            <tr>
              <th scope="col">Project</th>
              <th scope="col">Provider</th>
              <th scope="col">Model</th>
              <th scope="col">Calls</th>
              <th scope="col">Characters</th>
              <th scope="col">Cost</th>
            </tr>
          </thead>
          <tbody>
            {rows.map((row) => (
              <tr key={[row.project_id, row.provider, row.model, row.cost_currency].join()}>
                <td>{row.project_name ?? "Voice previews"}</td>
                <td>{row.provider}</td>
                <td>{row.model}</td>
                <td>{row.calls}</td>
                <td>{row.characters?.toLocaleString("en-US")}</td>
                <td>{cost(row)}</td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>
    </details>
  );
}
