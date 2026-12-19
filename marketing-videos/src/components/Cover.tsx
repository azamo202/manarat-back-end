import React from 'react';
import { AbsoluteFill } from 'remotion';
import { colors, fonts } from '../brand';
import { Backdrop } from './Backdrop';
import { Phone, type CameraKey, type Highlight } from './Phone';
import { stageY } from './Reel';

/** Cover (thumbnail) of a reel — a still, 1080×1920: a real screen and its title. */
export const Cover: React.FC<{
  clip: string;
  frame: number;
  camera: Omit<CameraKey, 'f'>;
  title: string;
  /** Words of the title set in brass. */
  accent?: string;
  subtitle: string;
  /** Close the stage above this line of the recorded screen (see Reel → Band). */
  below?: number;
  highlights?: Omit<Highlight, 'from' | 'to'>[];
  size?: number;
}> = ({ clip, frame, camera, title, accent = '', subtitle, below, highlights = [], size = 150 }) => {
  const height = below === undefined ? 0 : Math.round(stageY(camera, below));
  const mask = below === undefined ? undefined : `linear-gradient(180deg, black ${height}px, transparent ${height + 36}px)`;
  return (
    <AbsoluteFill style={{ background: colors.navyDeep }}>
      <Backdrop />
      <Phone
        segments={[{ at: 0, clip, from: frame, frames: 1 }]}
        camera={[{ f: 0, ...camera }]}
        highlights={highlights.map((h) => ({ ...h, from: -20, to: 20 }))}
      />
      <AbsoluteFill
        style={{
          background: `linear-gradient(180deg, rgba(20,36,58,0.96) 0%, rgba(20,36,58,0) 12%, rgba(20,36,58,0) 54%, ${colors.navyDeep} 64%)`,
        }}
      />
      <AbsoluteFill style={{ WebkitMaskImage: 'linear-gradient(180deg, transparent 58%, black 66%)', maskImage: 'linear-gradient(180deg, transparent 58%, black 66%)' }}>
        <Backdrop />
      </AbsoluteFill>
      {mask ? (
        <AbsoluteFill style={{ WebkitMaskImage: mask, maskImage: mask }}>
          <Backdrop />
        </AbsoluteFill>
      ) : null}
      <div dir="rtl" lang="ar" style={{ position: 'absolute', top: 1190, left: 70, right: 70, textAlign: 'center', color: colors.white }}>
        <div style={{ fontFamily: fonts.display, fontWeight: 700, fontSize: size, lineHeight: 1.25 }}>
          {title.split(' ').map((word, i, all) => (
            <React.Fragment key={i}>
              <span style={{ color: accent.split(' ').includes(word) ? colors.brassSoft : undefined }}>{word}</span>
              {i < all.length - 1 ? ' ' : null}
            </React.Fragment>
          ))}
        </div>
        <div style={{ fontFamily: fonts.body, fontWeight: 600, fontSize: 58, marginTop: 6, color: 'rgba(255,255,255,0.88)' }}>{subtitle}</div>
      </div>
    </AbsoluteFill>
  );
};
