import { useState } from "react";
import {
  isRendering,
  segmentsOf,
  useExport,
  useRenders,
  useSaveAsset,
  useSaveSubtitles,
} from "../api/queries.ts";
import type { ExportFiles, ExportFormat, Project, Render } from "../api/types.ts";
import { ErrorNote } from "../components.tsx";
import { GAP_MS } from "./layout.ts";
import { useCanEdit } from "./permissions.ts";

export const LOUDNESS = [
  { value: "", label: "As it is" },
  { value: "-14", label: "Streaming, −14 LUFS" },
  { value: "-16", label: "Podcast, −16 LUFS" },
  { value: "-23", label: "Broadcast, −23 LUFS" },
];

export const FILES: Record<ExportFiles, string> = {
  mix: "One file, mixed",
  tracks: "One file per track, with subtitles",
  segments: "One file per segment",
};

export function FilesField({
  value,
  onChange,
}: {
  value: ExportFiles;
  onChange: (files: ExportFiles) => void;
}) {
  return (
    <label className="wide">
      <span>Files</span>
      <select value={value} onChange={(event) => onChange(event.target.value as ExportFiles)}>
        {Object.entries(FILES).map(([files, label]) => (
          <option key={files} value={files}>
            {label}
          </option>
        ))}
      </select>
    </label>
  );
}

const isMix = ({ settings }: Render) => (settings.files ?? "mix") === "mix";

const describe = ({ revision, settings }: Render) =>
  [
    `Revision ${revision}`,
    settings.files === "tracks" && "separate tracks",
    settings.files === "segments" && "separate segments",
    settings.format.toUpperCase(),
    settings.loudness_lufs !== null && `−${Math.abs(settings.loudness_lufs)} LUFS`,
  ]
    .filter(Boolean)
    .join(", ");

const count = (number: number) => (number === 1 ? "1 segment has" : `${number} segments have`);

export function ExportPanel({ project }: { project: Project }) {
  const renders = useRenders(project.id);
  const start = useExport(project.id);
  const save = useSaveAsset();
  const saveSubtitles = useSaveSubtitles();
  const canEdit = useCanEdit();
  const [files, setFiles] = useState<ExportFiles>("mix");
  const [format, setFormat] = useState<ExportFormat>("wav");
  const [loudness, setLoudness] = useState("");
  const [gap, setGap] = useState(GAP_MS);
  const [acceptOutdated, setAcceptOutdated] = useState(false);

  const segments = segmentsOf(project);
  const missing = segments.filter(({ audio_status }) => audio_status === "missing").length;
  const outdated = segments.filter(({ audio_status }) => audio_status === "stale").length;
  const ready = segments.length > 0 && missing === 0 && (outdated === 0 || acceptOutdated);

  return (
    <section aria-label="Export">
      <h2>Export</h2>
      {!canEdit && renders.data?.length === 0 && <p className="muted">Nothing exported yet.</p>}
      {canEdit && (
        <form
          className="export-options"
          onSubmit={(event) => {
            event.preventDefault();
            start.mutate({
              files,
              format,
              gap_ms: gap,
              loudness_lufs: loudness === "" ? null : Number(loudness),
              include_outdated: outdated > 0 && acceptOutdated,
            });
          }}
        >
          <FilesField value={files} onChange={setFiles} />
          <label>
            <span>Format</span>
            <select value={format} onChange={(event) => setFormat(event.target.value as ExportFormat)}>
              <option value="wav">WAV</option>
              <option value="flac">FLAC</option>
              <option value="mp3">MP3</option>
            </select>
          </label>
          <label>
            <span title="Silence between the segments of a track">Gap, ms</span>
            <input
              type="number"
              min={0}
              max={10_000}
              required
              value={Number.isNaN(gap) ? "" : gap}
              onChange={(event) => setGap(event.target.valueAsNumber)}
            />
          </label>
          <label className="wide">
            <span>Loudness</span>
            <select value={loudness} onChange={(event) => setLoudness(event.target.value)}>
              {LOUDNESS.map((option) => (
                <option key={option.value} value={option.value}>
                  {option.label}
                </option>
              ))}
            </select>
          </label>
          {missing > 0 && <p className="muted wide">{count(missing)} no audio yet.</p>}
          {missing === 0 && outdated > 0 && (
            <label className="check wide">
              <input
                type="checkbox"
                checked={acceptOutdated}
                onChange={(event) => setAcceptOutdated(event.target.checked)}
              />
              {count(outdated)} audio that is out of date. Export anyway
            </label>
          )}
          <button type="submit" className="primary wide" disabled={!ready || start.isPending}>
            Export revision {project.revision}
          </button>
        </form>
      )}
      <ErrorNote error={start.error ?? renders.error ?? save.error ?? saveSubtitles.error} />
      <ol className="renders" aria-label="Exports">
        {renders.data?.map((render) => (
          <li key={render.id}>
            <span>{describe(render)}</span>
            {isRendering(render) && <span className="muted">Exporting</span>}
            {render.asset_id && (
              <span className="actions">
                <button type="button" onClick={() => save.mutate(render.asset_id as string)}>
                  Download
                </button>
                {/* Separate tracks come with their own, and separate segments have no common time. */}
                {render.has_subtitles && isMix(render) && (
                  <button
                    type="button"
                    title="An SRT file in time with this export"
                    onClick={() => saveSubtitles.mutate(render.id)}
                  >
                    Subtitles
                  </button>
                )}
              </span>
            )}
            {render.error && <span className="error">{render.error.message}</span>}
          </li>
        ))}
      </ol>
    </section>
  );
}
