import React from 'react';
import { AbsoluteFill } from 'remotion';
import { colors } from '../brand';

/**
 * Navy ground with the eight-pointed star lattice — the same ornament the app
 * paints behind its hero and course covers (StarLatticePainter in
 * app/lib/core/widgets/brand.dart), with the same geometry.
 */
export const Backdrop: React.FC<{ cell?: number; drift?: number }> = ({ cell = 132, drift = 0 }) => {
  const outer = cell * 0.5;
  const inner = outer * 0.5412;
  const points = Array.from({ length: 16 }, (_, i) => {
    const radius = i % 2 === 0 ? outer : inner;
    const angle = (i * Math.PI) / 8;
    return `${cell / 2 + radius * Math.cos(angle)},${cell / 2 + radius * Math.sin(angle)}`;
  }).join(' ');

  return (
    <AbsoluteFill style={{ background: `linear-gradient(200deg, ${colors.navy} 0%, ${colors.navyDeep} 62%)` }}>
      <svg width="100%" height="100%" style={{ position: 'absolute', inset: 0 }}>
        <defs>
          <pattern id="lattice" width={cell} height={cell} patternUnits="userSpaceOnUse" patternTransform={`translate(0 ${-drift})`}>
            <polygon points={points} fill="none" stroke={colors.brassSoft} strokeOpacity={0.15} strokeWidth={2} />
          </pattern>
        </defs>
        <rect width="100%" height="100%" fill="url(#lattice)" />
      </svg>
    </AbsoluteFill>
  );
};
