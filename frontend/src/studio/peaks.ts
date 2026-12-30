import { queryOptions, useQuery } from "@tanstack/react-query";
import { assetAudio } from "../api/queries.ts";

const COUNT = 160;

/** The loudest moment of each of a fixed number of slices, from 0 to 1. */
export function peaksOf(samples: Float32Array, count = COUNT): number[] {
  const size = samples.length / count;
  return Array.from({ length: count }, (_, slice) => {
    let peak = 0;
    const end = Math.min(Math.ceil((slice + 1) * size), samples.length);
    for (let index = Math.floor(slice * size); index < end; index++)
      peak = Math.max(peak, Math.abs(samples[index] as number));
    return Math.min(peak, 1);
  });
}

/** An outline of the peaks around the middle of a box as wide as their number and 2 high. */
export function outline(peaks: number[]): string {
  // Speech is mostly quiet, so draw quiet parts larger than they are.
  const heights = peaks.map((peak) => Math.max(Math.sqrt(peak), 0.03));
  const top = heights.map((height, x) => `${x + 0.5} ${(1 - height).toFixed(2)}`);
  const bottom = heights.map((height, x) => `${x + 0.5} ${(1 + height).toFixed(2)}`).toReversed();
  return `M${[...top, ...bottom].join("L")}Z`;
}

const assetOutline = (assetId: string) =>
  queryOptions({
    queryKey: ["asset-outline", assetId],
    queryFn: async ({ client }) => {
      const blob = await client.fetchQuery(assetAudio(assetId));
      const audio = await new OfflineAudioContext(1, 1, 44_100).decodeAudioData(await blob.arrayBuffer());
      return outline(peaksOf(audio.getChannelData(0)));
    },
    staleTime: Number.POSITIVE_INFINITY,
    retry: false,
  });

/** The shape of an asset's sound, as an SVG path. Missing while it loads, or when it can't be read. */
export const useOutline = (assetId: string) => useQuery(assetOutline(assetId)).data;
