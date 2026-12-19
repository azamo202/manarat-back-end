import React from 'react';
import { Easing, interpolate, useCurrentFrame } from 'remotion';
import { colors, fonts } from '../brand';

/** One subtitle chunk: two to five words, on screen while they are spoken. */
export type Caption = { from: number; to: number; text: string; accent?: string };

/**
 * Large burned-in Arabic subtitles. They sit in the lower-middle of the frame,
 * above the area the Instagram / TikTok caption and buttons cover.
 */
export const Captions: React.FC<{ captions: Caption[]; top?: number }> = ({ captions, top = 1290 }) => {
  const frame = useCurrentFrame();
  const current = captions.find((c) => frame >= c.from && frame < c.to);
  if (!current) return null;

  const enter = interpolate(frame, [current.from, current.from + 6], [0, 1], { extrapolateRight: 'clamp', easing: Easing.out(Easing.cubic) });
  const leave = interpolate(frame, [current.to - 4, current.to], [1, 0], { extrapolateLeft: 'clamp' });
  const words = current.text.split(' ');

  return (
    <div
      dir="rtl"
      lang="ar"
      style={{
        position: 'absolute',
        top,
        left: 90,
        right: 90,
        height: 220,
        display: 'flex',
        alignItems: 'center',
        justifyContent: 'center',
        textAlign: 'center',
        fontFamily: fonts.body,
        fontWeight: 700,
        fontSize: 82,
        lineHeight: 1.35,
        color: colors.white,
        opacity: enter * leave,
        transform: `translateY(${(1 - enter) * 22}px)`,
        textShadow: '0 4px 24px rgba(8,14,24,0.75)',
      }}
    >
      <span>
        {words.map((word, i) => (
          <React.Fragment key={i}>
            <span style={{ color: current.accent && current.accent.split(' ').includes(word) ? colors.brassSoft : undefined }}>{word}</span>
            {i < words.length - 1 ? ' ' : null}
          </React.Fragment>
        ))}
      </span>
    </div>
  );
};
