import React from 'react';
import { AbsoluteFill } from 'remotion';
import { colors, fonts, loadBrandFonts } from '../brand';
import { Backdrop } from '../components/Backdrop';
import { Phone } from '../components/Phone';

loadBrandFonts();

/** Cover (thumbnail) for video 2 — a still, 1080×1920. */
export const V2Cover: React.FC = () => (
  <AbsoluteFill style={{ background: colors.navyDeep }}>
    <Backdrop />
    <Phone segments={[{ at: 0, clip: 'v2-flow.mp4', from: 126, frames: 1 }]} camera={[{ f: 0, x: 180, y: 512, zoom: 1.04 }]} />
    <AbsoluteFill
      style={{
        background: `linear-gradient(180deg, rgba(20,36,58,0.96) 0%, rgba(20,36,58,0) 12%, rgba(20,36,58,0) 54%, ${colors.navyDeep} 64%)`,
      }}
    />
    <AbsoluteFill style={{ WebkitMaskImage: 'linear-gradient(180deg, transparent 58%, black 66%)', maskImage: 'linear-gradient(180deg, transparent 58%, black 66%)' }}>
      <Backdrop />
    </AbsoluteFill>
    <div dir="rtl" lang="ar" style={{ position: 'absolute', top: 1190, left: 70, right: 70, textAlign: 'center', color: colors.white }}>
      <div style={{ fontFamily: fonts.display, fontWeight: 700, fontSize: 158, lineHeight: 1.25 }}>
        هذا الدرس <span style={{ color: colors.brassSoft }}>مقفل</span>
      </div>
      <div style={{ fontFamily: fonts.body, fontWeight: 600, fontSize: 58, marginTop: 6, color: 'rgba(255,255,255,0.88)' }}>ولن يُفتح إلا بشرط واحد</div>
    </div>
  </AbsoluteFill>
);
