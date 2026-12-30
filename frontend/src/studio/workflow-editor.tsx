import { Trash2 } from "lucide-react";
import { type FormEvent, useRef, useState } from "react";
import { useSaveWorkflow } from "../api/queries.ts";
import type { ExportFormat, Selection, Speaker, Workflow, WorkflowFact, WorkflowStep } from "../api/types.ts";
import { ErrorNote, IconButton, MoveButtons } from "../components.tsx";
import { EffectList } from "./effects-editor.tsx";
import { FilesField, LOUDNESS } from "./export-panel.tsx";
import { StepIcon } from "./step-icon.tsx";
import { FACTS, newStep, OPERATIONS, starterSteps } from "./workflow-steps.ts";

interface EditorProps {
  workspaceId: string;
  /** Null to create one. */
  workflow: Workflow | null;
  speakers: Speaker[];
  onClose: () => void;
}

export function WorkflowEditor({ workspaceId, workflow, speakers, onClose }: EditorProps) {
  const save = useSaveWorkflow(workspaceId);
  const [name, setName] = useState(workflow?.name ?? "");
  const nextKey = useRef(0);
  const keyed = (step: WorkflowStep) => ({ key: nextKey.current++, step });
  const [items, setItems] = useState(() => (workflow?.steps ?? starterSteps()).map(keyed));

  const move = (from: number, to: number) =>
    setItems((list) => list.toSpliced(from, 1).toSpliced(to, 0, ...list.slice(from, from + 1)));

  const submit = (event: FormEvent) => {
    event.preventDefault();
    save.mutate(
      { id: workflow?.id ?? null, name, steps: items.map(({ step }) => step) },
      { onSuccess: onClose },
    );
  };

  return (
    <form className="workflow-editor" aria-label="Workflow" onSubmit={submit}>
      <label>
        <span>Name</span>
        <input value={name} onChange={(event) => setName(event.target.value)} required maxLength={200} />
      </label>
      <ol>
        {items.map(({ key, step }, index) => (
          <li key={key} className="workflow-step" aria-label={`Step ${index + 1}`}>
            <div className="workflow-step-head">
              <strong>
                <StepIcon operation={step.operation} />
                {index + 1}. {OPERATIONS[step.operation]}
              </strong>
              <span>
                <MoveButtons
                  up={index > 0 ? index - 1 : null}
                  down={index < items.length - 1 ? index + 1 : null}
                  disabled={false}
                  onMove={(to) => move(index, to)}
                />
                <IconButton label="Remove step" onClick={() => setItems((list) => list.toSpliced(index, 1))}>
                  <Trash2 size={16} />
                </IconButton>
              </span>
            </div>
            <StepFields
              step={step}
              speakers={speakers}
              onChange={(changed) =>
                setItems((list) => list.map((item) => (item.key === key ? { ...item, step: changed } : item)))
              }
            />
          </li>
        ))}
      </ol>
      <div>
        <select
          aria-label="Add step"
          value=""
          onChange={(event) => {
            const step = newStep(event.target.value as WorkflowStep["operation"]);
            setItems((list) => [...list, keyed(step)]);
          }}
        >
          <option value="">Add step</option>
          {Object.entries(OPERATIONS).map(([operation, label]) => (
            <option key={operation} value={operation}>
              {label}
            </option>
          ))}
        </select>
      </div>
      <ErrorNote error={save.error} />
      <div className="workflow-actions">
        <button type="submit" className="primary" disabled={save.isPending || items.length === 0}>
          Save workflow
        </button>
        <button type="button" onClick={onClose}>
          Close without saving
        </button>
      </div>
    </form>
  );
}

interface FieldsProps {
  step: WorkflowStep;
  speakers: Speaker[];
  onChange: (step: WorkflowStep) => void;
}

function StepFields({ step, speakers, onChange }: FieldsProps) {
  return (
    <>
      {step.operation === "apply_effects" && (
        <div className="effects">
          <EffectList
            target="segment"
            effects={step.params.effects}
            onChange={(effects) => onChange({ ...step, params: { ...step.params, effects } })}
          />
        </div>
      )}
      {step.operation === "generate_speech" && (
        <p className="muted">
          Covers segments without audio or with changes. It always asks before generating.
        </p>
      )}
      {(step.operation === "apply_effects" || step.operation === "generate_speech") && (
        <SelectionFields
          only={step.params.only}
          speakers={speakers}
          onChange={(only) =>
            onChange(
              step.operation === "apply_effects"
                ? { ...step, params: { ...step.params, only } }
                : { ...step, params: { ...step.params, only } },
            )
          }
        />
      )}
      {step.operation === "request_approval" && (
        <label>
          <span>What to review</span>
          <input
            value={step.params.message}
            required
            maxLength={1_000}
            onChange={(event) => onChange({ ...step, params: { message: event.target.value } })}
          />
        </label>
      )}
      {step.operation === "export" && (
        <div className="workflow-fields">
          <FilesField
            value={step.params.files ?? "mix"}
            onChange={(files) => onChange({ ...step, params: { ...step.params, files } })}
          />
          <label>
            <span>Format</span>
            <select
              value={step.params.format}
              onChange={(event) =>
                onChange({ ...step, params: { ...step.params, format: event.target.value as ExportFormat } })
              }
            >
              <option value="wav">WAV</option>
              <option value="flac">FLAC</option>
              <option value="mp3">MP3</option>
            </select>
          </label>
          <LoudnessField
            value={step.params.loudness_lufs}
            onChange={(loudness_lufs) => onChange({ ...step, params: { ...step.params, loudness_lufs } })}
          />
          <NumberField
            label="Gap, ms"
            value={step.params.gap_ms}
            max={10_000}
            onChange={(gap_ms) => onChange({ ...step, params: { ...step.params, gap_ms } })}
          />
          <NumberField
            label="Retries"
            value={step.retries}
            max={3}
            onChange={(retries) => onChange({ ...step, retries })}
          />
        </div>
      )}
      <Conditions step={step} onChange={onChange} />
    </>
  );
}

interface NumberProps {
  label: string;
  value: number;
  max: number;
  onChange: (value: number) => void;
}

const NumberField = ({ label, value, max, onChange }: NumberProps) => (
  <label>
    <span>{label}</span>
    <input
      type="number"
      min={0}
      max={max}
      required
      value={Number.isNaN(value) ? "" : value}
      onChange={(event) => onChange(event.target.valueAsNumber)}
    />
  </label>
);

function LoudnessField({
  value,
  onChange,
}: {
  value: number | null;
  onChange: (value: number | null) => void;
}) {
  const chosen = value === null ? "" : String(value);
  return (
    <label>
      <span>Loudness</span>
      <select
        value={chosen}
        onChange={(event) => onChange(event.target.value === "" ? null : Number(event.target.value))}
      >
        {LOUDNESS.map((option) => (
          <option key={option.value} value={option.value}>
            {option.label}
          </option>
        ))}
        {/* The API accepts values that this list does not offer. */}
        {!LOUDNESS.some((option) => option.value === chosen) && (
          <option value={chosen}>{chosen.replace("-", "−")} LUFS</option>
        )}
      </select>
    </label>
  );
}

interface SelectionProps {
  only: Selection;
  speakers: Speaker[];
  onChange: (only: Selection) => void;
}

function SelectionFields({ only, speakers, onChange }: SelectionProps) {
  const { track = "", speaker_id = "" } = only;
  // Empty means every segment, which the API writes as a missing key.
  const change = (next: Required<Selection>) =>
    onChange(Object.fromEntries(Object.entries(next).filter(([, value]) => value !== "")));

  return (
    <div className="workflow-fields">
      <label>
        <span>Only the track named</span>
        <input
          value={track}
          placeholder="Any track"
          onChange={(event) => change({ track: event.target.value, speaker_id })}
        />
      </label>
      <label>
        <span>Only the speaker</span>
        <select value={speaker_id} onChange={(event) => change({ track, speaker_id: event.target.value })}>
          <option value="">Any speaker</option>
          {speakers.map(({ id, name }) => (
            <option key={id} value={id}>
              {name}
            </option>
          ))}
        </select>
      </label>
    </div>
  );
}

function Conditions({ step, onChange }: { step: WorkflowStep; onChange: (step: WorkflowStep) => void }) {
  const { condition } = step;
  return (
    <details>
      <summary>{condition || step.on_failure === "continue" ? "Conditions: changed" : "Conditions"}</summary>
      <div className="workflow-fields">
        <label>
          <span>Run this step</span>
          <select
            value={condition?.fact ?? ""}
            onChange={(event) => {
              const fact = event.target.value as WorkflowFact | "";
              onChange({
                ...step,
                condition: fact ? { is: "more_than", value: 0, ...condition, fact } : null,
              });
            }}
          >
            <option value="">Always</option>
            {Object.entries(FACTS).map(([fact, label]) => (
              <option key={fact} value={fact}>
                If: {label}
              </option>
            ))}
          </select>
        </label>
        {condition && (
          <>
            <label>
              <span>Compared</span>
              <select
                value={condition.is}
                onChange={(event) =>
                  onChange({
                    ...step,
                    condition: { ...condition, is: event.target.value as "more_than" | "at_most" },
                  })
                }
              >
                <option value="more_than">More than</option>
                <option value="at_most">At most</option>
              </select>
            </label>
            <NumberField
              label="Number"
              value={condition.value}
              max={1_000_000_000}
              onChange={(value) => onChange({ ...step, condition: { ...condition, value } })}
            />
          </>
        )}
        <label className="check">
          <input
            type="checkbox"
            checked={step.on_failure === "continue"}
            onChange={(event) =>
              onChange({ ...step, on_failure: event.target.checked ? "continue" : "stop" })
            }
          />
          Go on if this step fails
        </label>
      </div>
    </details>
  );
}
