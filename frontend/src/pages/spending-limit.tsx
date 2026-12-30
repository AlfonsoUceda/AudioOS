import { type FormEvent, useState } from "react";
import { useSetSpendingLimit } from "../api/queries.ts";
import type { Spending } from "../api/types.ts";
import { ErrorNote } from "../components.tsx";
import { money } from "./usage-summary.tsx";

interface SpendingLimitProps {
  workspaceId: string;
  spending: Spending;
  canManage: boolean;
}

/** What the workspace may spend per month. Only its owner can change it. */
export function SpendingLimit({ workspaceId, spending, canManage }: SpendingLimitProps) {
  const { limit_micros: limit, spent_micros: spent, reserved_micros: reserved } = spending;
  const [editing, setEditing] = useState(false);
  const setLimit = useSetSpendingLimit(workspaceId);
  if (limit === null && !canManage) return null;

  const save = (micros: number | null) =>
    setLimit.mutate(micros, {
      onSuccess: () => setEditing(false),
    });
  const submit = (event: FormEvent<HTMLFormElement>) => {
    event.preventDefault();
    save(Math.round(Number(new FormData(event.currentTarget).get("dollars")) * 1_000_000));
  };

  return (
    <div className="spending-limit">
      {limit !== null && <Meter limit={limit} spent={spent} reserved={reserved} />}
      {limit !== null && (
        <p className="muted">
          {money(spent, "USD")} of {money(limit, "USD")} spent this month.
          {reserved > 0 && ` Up to ${money(reserved, "USD")} more is set aside for work in progress.`}
          {spent + reserved >= limit && " New paid work is refused."}
        </p>
      )}
      {canManage && !editing && (
        <button type="button" className="quiet" onClick={() => setEditing(true)}>
          {limit === null ? "Set a monthly limit" : "Change limit"}
        </button>
      )}
      {editing && (
        <form className="name-form" onSubmit={submit}>
          <label>
            <span>Monthly limit in US dollars</span>
            <input
              name="dollars"
              type="number"
              min="0"
              max="1000000"
              step="0.01"
              required
              defaultValue={limit === null ? "" : limit / 1_000_000}
            />
          </label>
          <button type="submit" disabled={setLimit.isPending}>
            Save limit
          </button>
          {limit !== null && (
            <button type="button" className="quiet" disabled={setLimit.isPending} onClick={() => save(null)}>
              Remove limit
            </button>
          )}
          <button type="button" className="quiet" onClick={() => setEditing(false)}>
            Cancel
          </button>
          <ErrorNote error={setLimit.error} />
        </form>
      )}
    </div>
  );
}

/** Repeats the sentence below it as a picture, so it is hidden from screen readers. */
function Meter({ limit, spent, reserved }: { limit: number; spent: number; reserved: number }) {
  const share = (micros: number) => (limit === 0 ? 1 : Math.min(micros / limit, 1));
  const used = share(spent + reserved);
  const level = used >= 1 ? "full" : used >= 0.8 ? "near" : undefined;
  return (
    <div className="meter" data-level={level} aria-hidden="true">
      <span className="reserved" style={{ width: `${used * 100}%` }} />
      <span style={{ width: `${share(spent) * 100}%` }} />
    </div>
  );
}
