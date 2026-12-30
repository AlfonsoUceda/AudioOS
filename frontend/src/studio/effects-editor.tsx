import { useEffect, useRef, useState } from "react";
import { useEffectCatalogue, useSetEffects } from "../api/queries.ts";
import type { Effect, EffectDefinition, EffectTarget } from "../api/types.ts";
import { ErrorNote } from "../components.tsx";

const LABELS: Record<string, string> = {
  gain: "Volume",
  in_ms: "Fade in",
  out_ms: "Fade out",
  db: "Change",
  low_db: "Low",
  mid_db: "Mid",
  high_db: "High",
  threshold_db: "Threshold",
  reduction_db: "Reduction",
};

/** Falls back to the name the API uses, so a new effect works before it has a label. */
export const label = (name: string) =>
  LABELS[name] ?? (name.charAt(0).toUpperCase() + name.slice(1)).replaceAll("_", " ");

export const describeEffects = (effects: Effect[], title = "Effects") =>
  effects.length === 0 ? title : `${title}: ${effects.map(({ type }) => label(type)).join(", ")}`;

const defaults = ({ type, params }: EffectDefinition): Effect => ({
  type,
  params: Object.fromEntries(Object.entries(params).map(([name, rule]) => [name, rule.default])),
});

const replaced = <T,>(list: T[], index: number, ...items: T[]) => list.toSpliced(index, 1, ...items);

interface EffectListProps {
  target: EffectTarget;
  effects: Effect[];
  onChange: (effects: Effect[]) => void;
}

/** An ordered list of effects, with a slider for every setting. */
export function EffectList({ target, effects, onChange: change }: EffectListProps) {
  const catalogue = useEffectCatalogue();
  const available = catalogue.data?.filter(
    ({ type, targets }) => targets.includes(target) && !effects.some((effect) => effect.type === type),
  );

  return (
    <>
      <ol>
        {effects.map((effect, index) => (
          <li key={effect.type} className="effect" aria-label={label(effect.type)}>
            <span>{label(effect.type)}</span>
            <div className="sliders">
              {Object.entries(catalogue.data?.find(({ type }) => type === effect.type)?.params ?? {}).map(
                ([name, rule]) => (
                  <Slider
                    key={name}
                    name={label(name)}
                    rule={rule}
                    value={effect.params[name] ?? rule.default}
                    onCommit={(value) =>
                      change(
                        replaced(effects, index, { ...effect, params: { ...effect.params, [name]: value } }),
                      )
                    }
                  />
                ),
              )}
            </div>
            <div className="actions">
              <button
                type="button"
                className="quiet"
                disabled={index === 0}
                aria-label={`Apply ${label(effect.type)} earlier`}
                title="Apply earlier"
                onClick={() => change(replaced(effects, index).toSpliced(index - 1, 0, effect))}
              >
                ↑
              </button>
              <button
                type="button"
                className="quiet"
                aria-label={`Remove ${label(effect.type)}`}
                onClick={() => change(replaced(effects, index))}
              >
                Remove
              </button>
            </div>
          </li>
        ))}
      </ol>
      {available && available.length > 0 && (
        <select
          aria-label="Add effect"
          value=""
          onChange={(event) => {
            const chosen = available.find(({ type }) => type === event.target.value);
            if (chosen) change([...effects, defaults(chosen)]);
          }}
        >
          <option value="">Add effect</option>
          {available.map(({ type }) => (
            <option key={type} value={type}>
              {label(type)}
            </option>
          ))}
        </select>
      )}
      <ErrorNote error={catalogue.error} />
    </>
  );
}

interface EffectsEditorProps {
  projectId: string;
  target: EffectTarget;
  /** The segment or track that has the effects. */
  holder: { id: string; effects: Effect[] };
  title?: string;
}

export function EffectsEditor({ projectId, target, holder, title }: EffectsEditorProps) {
  const save = useSetEffects(projectId, target, holder.id);
  // What the user sees while their latest change is being saved.
  const [draft, setDraft] = useState<Effect[] | null>(null);
  const latest = useRef<Effect[] | null>(null);
  const effects = draft ?? holder.effects;

  const change = (next: Effect[]) => {
    latest.current = next;
    setDraft(next);
    const settle = () => {
      if (latest.current === next) setDraft(null);
    };
    save.mutateAsync(next).then(settle, settle); // Errors are shown below.
  };

  return (
    <details className="effects">
      <summary>{describeEffects(effects, title)}</summary>
      <EffectList target={target} effects={effects} onChange={change} />
      <ErrorNote error={save.error} />
    </details>
  );
}

interface SliderProps {
  name: string;
  rule: EffectDefinition["params"][string];
  value: number;
  onCommit: (value: number) => void;
}

/** Follows the pointer while dragging, and saves only when it is released. */
function Slider({ name, rule, value, onCommit }: SliderProps) {
  const input = useRef<HTMLInputElement>(null);
  const [shown, setShown] = useState(value);
  useEffect(() => setShown(value), [value]);

  // React's onChange fires on every movement. The browser's own change event fires on release.
  const commit = useRef(onCommit);
  commit.current = onCommit;
  useEffect(() => {
    const element = input.current;
    const release = () => element && commit.current(element.valueAsNumber);
    element?.addEventListener("change", release);
    return () => element?.removeEventListener("change", release);
  }, []);

  return (
    <label className="slider">
      <span>{name}</span>
      <input
        ref={input}
        type="range"
        min={rule.min}
        max={rule.max}
        step={rule.step}
        value={shown}
        onChange={(event) => setShown(event.target.valueAsNumber)}
      />
      <output>
        {shown} {rule.unit}
      </output>
    </label>
  );
}
