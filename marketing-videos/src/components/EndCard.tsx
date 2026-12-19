import React from 'react';
import { AbsoluteFill, Easing, Img, interpolate, staticFile, useCurrentFrame } from 'remotion';
import { colors, fonts } from '../brand';

/** Official Arabic badges of the two stores the app is published on (public/brand). */
export const STORE_BADGES = ['google-play-ar.png', 'app-store-ar.svg'];

/**
 * Closing scene: emblem, app name, one line, and the store badge.
 *
 * `badges` lists image files in public/brand (official store badges). List only
 * the stores the app is really on — the card never shows any other.
 */
export const EndCard: React.FC<{ from: number; line: string; cta: string; badges?: string[] }> = ({ from, line, cta, badges = [] }) => {
  const frame = useCurrentFrame() - from;
  if (frame < 0) return null;
  const rise = (delay: number) => {
    const t = interpolate(frame, [delay, delay + 14], [0, 1], { extrapolateLeft: 'clamp', extrapolateRight: 'clamp', easing: Easing.out(Easing.cubic) });
    return { opacity: t, transform: `translateY(${(1 - t) * 36}px)` };
  };
  const ring = interpolate(frame, [0, 18], [0.82, 1], { extrapolateRight: 'clamp', easing: Easing.out(Easing.cubic) });

  return (
    <AbsoluteFill dir="rtl" lang="ar" style={{ alignItems: 'center', color: colors.white }}>
      <div style={{ position: 'absolute', top: 430, ...rise(0) }}>
        <div
          style={{
            width: 340,
            height: 340,
            borderRadius: '50%',
            padding: 12,
            border: `3px solid rgba(217,190,148,0.55)`,
            transform: `scale(${ring})`,
          }}
        >
          <Img src={staticFile('brand/logo.jpeg')} style={{ width: '100%', height: '100%', borderRadius: '50%', objectFit: 'cover' }} />
        </div>
      </div>
      <div style={{ position: 'absolute', top: 850, fontFamily: fonts.display, fontWeight: 700, fontSize: 104, lineHeight: 1.3, ...rise(6) }}>
        منارة التوحيد والسنة
      </div>
      <div style={{ position: 'absolute', top: 1010, fontFamily: fonts.body, fontWeight: 500, fontSize: 48, color: colors.brassSoft, ...rise(12) }}>
        {line}
      </div>
      <div style={{ position: 'absolute', top: 1170, ...rise(20) }}>
        <div
          style={{
            fontFamily: fonts.body,
            fontWeight: 700,
            fontSize: 54,
            padding: '26px 64px',
            borderRadius: 22,
            background: colors.brass,
            color: colors.white,
          }}
        >
          {cta}
        </div>
      </div>
      {badges.length > 0 ? (
        <div style={{ position: 'absolute', top: 1352, display: 'flex', alignItems: 'center', gap: 36, direction: 'ltr', ...rise(26) }}>
          {badges.map((file) => (
            <Img key={file} src={staticFile('brand/' + file)} style={{ height: 104 }} />
          ))}
        </div>
      ) : null}
    </AbsoluteFill>
  );
};
