// Neptune Shader
// woldan wno91x xafterman xaeonn
// Copyright 2026. All rights reserved.

// Values of the frame that forward.glsl and netheratmosphere.glsl send from the vertex to the fragment shader. A geometry
// shader in between has to hand them on, and it cannot use one name for both sides.
// Stands before those two libraries. The entry files define GROWING for programs with a geometry shader.

#if defined GROWING && defined FORWARD
#ifdef GEOMETRY

flat in vec3 frameWay[];
flat in vec3 frameColor[];
flat in vec3 frameAverage[];
flat in vec3 frameSlopeX[];
flat in vec3 frameSlopeY[];
flat in vec3 frameSlopeZ[];
#ifdef NETHER
flat in vec4 netherMist[];
flat in vec4 netherGlow[];
flat in float netherBand[];
#endif

flat out vec3 frameWayOn;
flat out vec3 frameColorOn;
flat out vec3 frameAverageOn;
flat out vec3 frameSlopeXOn;
flat out vec3 frameSlopeYOn;
flat out vec3 frameSlopeZOn;
#ifdef NETHER
flat out vec4 netherMistOn;
flat out vec4 netherGlowOn;
flat out float netherBandOn;
#endif

void carry(int i) {
    frameWayOn = frameWay[i];
    frameColorOn = frameColor[i];
    frameAverageOn = frameAverage[i];
    frameSlopeXOn = frameSlopeX[i];
    frameSlopeYOn = frameSlopeY[i];
    frameSlopeZOn = frameSlopeZ[i];
#ifdef NETHER
    netherMistOn = netherMist[i];
    netherGlowOn = netherGlow[i];
    netherBandOn = netherBand[i];
#endif
}

#elif defined FRAGMENT

#define frameWay frameWayOn
#define frameColor frameColorOn
#define frameAverage frameAverageOn
#define frameSlopeX frameSlopeXOn
#define frameSlopeY frameSlopeYOn
#define frameSlopeZ frameSlopeZOn
#ifdef NETHER
#define netherMist netherMistOn
#define netherGlow netherGlowOn
#define netherBand netherBandOn
#endif

#endif
#elif defined GEOMETRY

void carry(int i) {
}

#endif
