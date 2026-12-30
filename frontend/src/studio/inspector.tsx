import { Download, History, type LucideIcon, Mic, Sparkles, Workflow } from "lucide-react";
import { type KeyboardEvent, type ReactNode, useRef } from "react";
import { useSearchParams } from "react-router";
import { useAgentSessions, useSpeakers, useWorkflowRuns } from "../api/queries.ts";
import type { Project } from "../api/types.ts";
import { ErrorNote } from "../components.tsx";
import { AgentPanel } from "./agent-panel.tsx";
import { ExportPanel } from "./export-panel.tsx";
import { HistoryPanel } from "./history-panel.tsx";
import { PronunciationsPanel } from "./pronunciations-panel.tsx";
import { SpeakersPanel } from "./speakers-panel.tsx";
import { WorkflowPanel } from "./workflow-panel.tsx";

const TOOLS = [
  { name: "assistant", label: "Assistant", Icon: Sparkles },
  { name: "speakers", label: "Speakers", Icon: Mic },
  { name: "workflows", label: "Workflows", Icon: Workflow },
  { name: "export", label: "Export", Icon: Download },
  { name: "history", label: "History", Icon: History },
] as const satisfies { name: string; label: string; Icon: LucideIcon }[];

type Tool = (typeof TOOLS)[number]["name"];

/**
 * The project's tools, one at a time. The address says which, so a link can lead to one.
 * The others stay mounted, because they keep what was typed in them and follow work on the server.
 */
export function Inspector({ project }: { project: Project }) {
  const [params, setParams] = useSearchParams();
  const speakers = useSpeakers(project.workspace_id);
  const waiting = {
    assistant: useAgentSessions(project.id).data?.[0]?.status === "awaiting_approval",
    workflows: useWorkflowRuns(project.id).data?.[0]?.status === "awaiting_approval",
  };
  const tabs = useRef<HTMLDivElement>(null);
  const asked = params.get("tool");
  const open = TOOLS.find(({ name }) => name === asked)?.name ?? (project.can_edit ? "assistant" : "history");

  const show = (tool: Tool) =>
    setParams(
      (current) => {
        current.set("tool", tool);
        return current;
      },
      { replace: true },
    );
  const onKeyDown = (event: KeyboardEvent) => {
    const step = { ArrowRight: 1, ArrowLeft: -1 }[event.key];
    if (!step) return;
    event.preventDefault();
    const next = (TOOLS.findIndex(({ name }) => name === open) + step + TOOLS.length) % TOOLS.length;
    show((TOOLS[next] as (typeof TOOLS)[number]).name);
    tabs.current?.querySelectorAll("button")[next]?.focus();
  };

  const panels: Record<Tool, ReactNode> = {
    assistant: <AgentPanel project={project} speakers={speakers.data ?? []} />,
    speakers: (
      <>
        <SpeakersPanel workspaceId={project.workspace_id} speakers={speakers.data ?? []} />
        <PronunciationsPanel project={project} speakers={speakers.data ?? []} />
      </>
    ),
    workflows: <WorkflowPanel project={project} />,
    export: <ExportPanel project={project} />,
    history: <HistoryPanel project={project} />,
  };

  return (
    <aside className="inspector" aria-label="Tools">
      <div ref={tabs} className="tabs" role="tablist" aria-label="Tools" onKeyDown={onKeyDown}>
        {TOOLS.map(({ name, label, Icon }) => (
          <button
            key={name}
            type="button"
            role="tab"
            id={`tab-${name}`}
            aria-controls={`tool-${name}`}
            aria-selected={name === open}
            tabIndex={name === open ? 0 : -1}
            onClick={() => show(name)}
          >
            <Icon size={18} aria-hidden="true" />
            {label}
            {(name === "assistant" || name === "workflows") && waiting[name] && (
              <span className="dot" role="img" aria-label="waits for your approval" />
            )}
          </button>
        ))}
      </div>
      {TOOLS.map(({ name }) => (
        <div
          key={name}
          className="tool"
          role="tabpanel"
          id={`tool-${name}`}
          aria-labelledby={`tab-${name}`}
          hidden={name !== open}
        >
          <ErrorNote error={speakers.error} />
          {panels[name]}
        </div>
      ))}
    </aside>
  );
}
