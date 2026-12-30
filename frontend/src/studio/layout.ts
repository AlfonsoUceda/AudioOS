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
  /** How much it is lowered while others have sound. */
  duckDb: number;
  clips: Clip[];
  /** Segments with nothing to play yet. They take no time. */
  silent: number;
}

/** Tracks play together from zero. Within a track, segments follow each other with a gap,
 * unless they have a pause of their own. */
export function layOut(project: Project): { lanes: Lane[]; durationMs: number } {
  const lanes = project.tracks.map((track) => {
    let cursor = 0;
    const clips: Clip[] = [];
    for (const segment of track.segments) {
      const { asset_id: assetId, duration_ms: durationMs } = segment.playback;
      if (!assetId || !durationMs) continue;
      const startMs = cursor + (segment.pause_before_ms ?? (clips.length === 0 ? 0 : GAP_MS));
      clips.push({ segment, assetId, startMs, durationMs });
      cursor = startMs + durationMs;
    }
    return {
      trackId: track.id,
      name: track.name,
      duckDb: track.duck_db,
      clips,
      silent: track.segments.length - clips.length,
    };
  });
  const ends = lanes.flatMap((lane) => lane.clips.map((clip) => clip.startMs + clip.durationMs));
  return { lanes, durationMs: Math.max(0, ...ends) };
}
