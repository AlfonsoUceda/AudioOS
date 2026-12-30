import { AudioWaveform, Download, Ear, type LucideIcon, SlidersHorizontal } from "lucide-react";
import type { WorkflowStep } from "../api/types.ts";

const ICONS: Record<WorkflowStep["operation"], LucideIcon> = {
  apply_effects: SlidersHorizontal,
  generate_speech: AudioWaveform,
  request_approval: Ear,
  export: Download,
};

export function StepIcon({ operation }: { operation: WorkflowStep["operation"] }) {
  const Icon = ICONS[operation];
  return <Icon size={17} aria-hidden="true" />;
}
