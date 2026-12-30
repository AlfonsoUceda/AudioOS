/** Three takes of a line, one above the other. */
export const Mark = ({ size = 20 }: { size?: number }) => (
  <svg width={size} height={size} viewBox="0 0 20 20" fill="currentColor" aria-hidden="true">
    <rect x="1" y="2" width="11" height="4" rx="2" />
    <rect x="5" y="8" width="14" height="4" rx="2" />
    <rect x="1" y="14" width="8" height="4" rx="2" />
  </svg>
);
