import React from 'react';
import { Composition } from 'remotion';
import { FPS, HEIGHT, WIDTH } from './brand';
import { V1Cover, V1Resume, V1_FRAMES } from './videos/V1Resume';
import { V2Cover } from './videos/V2Cover';
import { V2LockedLesson, V2_FRAMES } from './videos/V2LockedLesson';
import { V3Cover, V3Notes, V3_FRAMES } from './videos/V3Notes';
import { V4Cover, V4Quiz, V4_FRAMES } from './videos/V4Quiz';
import { V5Cover, V5Why, V5_FRAMES } from './videos/V5Why';

const size = { fps: FPS, width: WIDTH, height: HEIGHT };

export const Root: React.FC = () => (
  <>
    <Composition id="V1Resume" component={V1Resume} durationInFrames={V1_FRAMES} {...size} />
    <Composition id="V2LockedLesson" component={V2LockedLesson} durationInFrames={V2_FRAMES} {...size} />
    <Composition id="V3Notes" component={V3Notes} durationInFrames={V3_FRAMES} {...size} />
    <Composition id="V4Quiz" component={V4Quiz} durationInFrames={V4_FRAMES} {...size} />
    <Composition id="V5Why" component={V5Why} durationInFrames={V5_FRAMES} {...size} />
    {/* Covers: one-frame compositions (not <Still>) so recorded clips are addressed at 30 fps. */}
    <Composition id="V1Cover" component={V1Cover} durationInFrames={1} {...size} />
    <Composition id="V2Cover" component={V2Cover} durationInFrames={1} {...size} />
    <Composition id="V3Cover" component={V3Cover} durationInFrames={1} {...size} />
    <Composition id="V4Cover" component={V4Cover} durationInFrames={1} {...size} />
    <Composition id="V5Cover" component={V5Cover} durationInFrames={1} {...size} />
  </>
);
