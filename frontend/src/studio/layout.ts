import type { Project, Segment } from "../api/types.ts";

/** Silence between segments of a track. Matches the default of the export. */
export const GAP_MS = 250;

export interface Clip {
  segment: Segment;
  assetId: string;
  startMs: number;
  durationMs: number;
}

export interface Lane {
  trackId: string;
  name: string;
  clips: Clip[];
  /** Segments with nothing to play yet. They take no time. */
  silent: number;
}

/** Tracks play together from zero. Within a track, segments follow each other with a fixed gap. */
export function layOut(project: Project): { lanes: Lane[]; durationMs: number } {
  const lanes = project.tracks.map((track) => {
    let cursor = 0;
    const clips: Clip[] = [];
    for (const segment of track.segments) {
      const { asset_id: assetId, duration_ms: durationMs } = segment.playback;
      if (!assetId || !durationMs) continue;
      clips.push({ segment, assetId, startMs: cursor, durationMs });
      cursor += durationMs + GAP_MS;
    }
    return { trackId: track.id, name: track.name, clips, silent: track.segments.length - clips.length };
  });
  const ends = lanes.flatMap((lane) => lane.clips.map((clip) => clip.startMs + clip.durationMs));
  return { lanes, durationMs: Math.max(0, ...ends) };
}
