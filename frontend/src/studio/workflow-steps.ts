import type { WorkflowFact, WorkflowOperation, WorkflowStep } from "../api/types.ts";

type OperationName = WorkflowOperation["operation"];

export const OPERATIONS: Record<OperationName, string> = {
  apply_effects: "Apply effects",
  generate_speech: "Generate speech",
  request_approval: "Ask for a review",
  export: "Export",
};

export const FACTS: Record<WorkflowFact, string> = {
  segments: "Segments",
  segments_to_generate: "Segments to generate",
  characters_to_generate: "Characters to generate",
};

const PARAMS: WorkflowOperation[] = [
  { operation: "apply_effects", params: { effects: [], only: {} } },
  { operation: "generate_speech", params: { provider: null, model: null, options: {}, only: {} } },
  { operation: "request_approval", params: { message: "Listen to the project before it is exported" } },
  { operation: "export", params: { files: "mix", format: "wav", gap_ms: 250, loudness_lufs: null } },
];

export function newStep(name: OperationName): WorkflowStep {
  const operation = PARAMS.find((item) => item.operation === name) as WorkflowOperation;
  return { ...structuredClone(operation), condition: null, on_failure: "stop", retries: 0 };
}

/** The usual way from text to a delivered file. */
export const starterSteps = () => [
  newStep("generate_speech"),
  newStep("request_approval"),
  newStep("export"),
];
