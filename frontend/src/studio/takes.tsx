import { useSelectTake, useTakes } from "../api/queries.ts";
import type { Segment } from "../api/types.ts";
import { ErrorNote } from "../components.tsx";
import { useCanEdit } from "./permissions.ts";
import { Waveform } from "./waveform.tsx";

/** Every finished take of a segment, before effects, newest first. */
interface TakesProps {
  projectId: string;
  segment: Segment;
  voice: string;
}

export function Takes({ projectId, segment, voice }: TakesProps) {
  const takes = useTakes(segment);
  const select = useSelectTake(projectId);
  const canEdit = useCanEdit();
  const finished = takes.data?.filter((take) => take.status === "succeeded");

  return (
    <section className="takes" aria-label="Takes">
      <ErrorNote error={takes.error ?? select.error} />
      {finished?.length === 0 && <p className="muted">No finished takes yet.</p>}
      <ul>
        {finished?.map((take) => {
          const inUse = take.id === segment.current_generation_id;
          return (
            <li key={take.id}>
              <p>
                <span>{take.text === segment.text ? "Current text" : `“${take.text}”`}</span>
                <span className="muted">
                  {take.voice_id},{" "}
                  {new Date(take.created_at).toLocaleString([], { dateStyle: "short", timeStyle: "short" })}
                </span>
                {inUse && <span className="muted">In use</span>}
                {!inUse && canEdit && (
                  <button type="button" disabled={select.isPending} onClick={() => select.mutate(take.id)}>
                    Use this take
                  </button>
                )}
              </p>
              {take.asset_id && <Waveform id={`take-${take.id}`} assetId={take.asset_id} voice={voice} />}
            </li>
          );
        })}
      </ul>
    </section>
  );
}
