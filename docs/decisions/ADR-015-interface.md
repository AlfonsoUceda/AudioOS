# ADR-015: The interface is neutral, and colour says whose voice it is

**Status:** accepted, 2026-12-30

## Decision

- Surfaces, text and buttons are neutral grey. Colour means a speaker, or that something needs attention.
- Each speaker has one of seven colours, by the order in which speakers were added, so a new speaker never changes the others. Later speakers are grey. The name is always next to the colour. The same colour marks the speaker's lines, waveforms and clips.
- Spoken words are set in a serif typeface, Newsreader, and everything else in Instrument Sans. Both are bundled, so no page asks another server for a font.
- The studio fills the window: script in the middle, one tool at a time on the right, playback and timeline at the bottom. The address has the open tool in `?tool=`.
- A workspace has its own address and navigation. `/` opens the first one.
- Plain CSS in three layers, `base`, `pages` and `studio`. A later layer wins whatever the selector, which is why Biome's rule about selector order is off. Light and dark come from `light-dark()`.
- Icons come from Lucide. Dialogs, selects and disclosures are the browser's own, so there is still no component library.

## Why

- A script with several voices is hard to scan by name alone, and the timeline had no way to show who speaks.
- All the tools in one column pushed history and export below the fold.
- The seven colours stay apart for colour-blind readers in the order used, in both themes. Red is left out because it means failure.

## Guidance used

Read as reference and not installed: Anthropic's [frontend-design](https://www.skills.sh/anthropics/skills/frontend-design) skill, Vercel's [Web Interface Guidelines](https://vercel.com/design/guidelines), and Vercel's skills on [React performance](https://www.skills.sh/vercel-labs/agent-skills/vercel-react-best-practices) and [composition](https://www.skills.sh/vercel-labs/agent-skills/vercel-composition-patterns).

## Consequences

- Closed tools stay mounted, because they keep what was typed and follow work on the server.
- The timeline decodes every clip to draw its shape, on top of the waveform in the script. Long projects may need the server to send peaks.
