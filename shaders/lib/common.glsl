// Neptune Shader
// woldan wno91x xafterman xaeonn
// Copyright 2026. All rights reserved.

// Settings, uniforms, samplers and space conversions. Every program starts with this file.
//
// screen  0 to 1, z is the depth buffer value
// view    blocks, the camera looks along -z
// scene   blocks, axes of the world, camera in the middle
// world   scene + cameraPosition

#include "/lib/settings.glsl"
#include "/lib/math.glsl"

#ifndef MC_HAND_DEPTH
#define MC_HAND_DEPTH 0.125
#endif


//////////////////// Uniforms ////////////////////

uniform int frameCounter;
uniform float frameTime;
uniform float frameTimeCounter;
uniform float viewWidth;
uniform float viewHeight;
uniform float aspectRatio;
uniform float near;
uniform float far;

uniform mat4 gbufferModelView;
uniform mat4 gbufferModelViewInverse;
uniform mat4 gbufferProjection;
uniform mat4 gbufferProjectionInverse;
uniform mat4 gbufferPreviousModelView;
uniform mat4 gbufferPreviousProjection;
uniform mat4 shadowModelView;
uniform mat4 shadowModelViewInverse;
uniform mat4 shadowProjection;
uniform mat4 shadowProjectionInverse;

uniform vec3 cameraPosition;
uniform vec3 previousCameraPosition;
uniform float eyeAltitude;
uniform ivec2 eyeBrightnessSmooth;
uniform int isEyeInWater;
uniform float screenBrightness;
uniform float nightVision;
uniform float blindness;
uniform float darknessFactor;
uniform float darknessLightFactor;

uniform int worldTime;
uniform int worldDay;
uniform int moonPhase;
uniform float sunAngle;
uniform vec3 sunPosition;
uniform vec3 moonPosition;
uniform vec3 shadowLightPosition;
uniform vec3 skyColor;
uniform vec3 fogColor;
uniform float rainStrength;

uniform int heldItemId;
uniform int heldItemId2;
uniform int heldBlockLightValue;
uniform int heldBlockLightValue2;

// From shaders.properties, all of them stay 0 on loaders without custom uniforms
uniform float biomeSnow;
uniform float biomeDry;
uniform float sandLand;
uniform float biomeFrost;
uniform float biomeHumidity;
uniform float biomeMarsh;
uniform float biomeDeep;
uniform float seaWarm;
uniform float seaCold;
uniform float seaRiver;
uniform float seaSwamp;

// From the optional client mod NeptuneWater. Without the mod nobody sets them, they stay 0 and the pack uses its own water.
// Colors are linear with the brightest channel near 1, turbidity is 1.0 for an ordinary ocean (warm sea 0.7, swamp 1.7).
// The dense layer lies below haloclineY (world height at the camera). currentDir holds the horizontal way of the current
// in x and z, and in y how many blocks that border rises per block along it.
uniform float neptuneWaterModActive;
uniform vec3 neptuneWaterTopColor;
uniform vec3 neptuneWaterBottomColor;
uniform float neptuneWaterTopTurbidity;
uniform float neptuneWaterBottomTurbidity;
uniform float neptuneHaloclineY;
uniform float neptuneHaloclineStrength;
uniform float neptuneWaterDensityDiff;
uniform vec3 neptuneWaterCurrentDir;
uniform float neptuneBioluminescence;
uniform float neptuneSurfaceSheen;

uniform float netherWastes;
uniform float netherSoul;
uniform float netherCrimson;
uniform float netherWarped;
uniform float netherBasalt;

#ifdef IS_IRIS
uniform vec3 relativeEyePosition;
uniform bool firstPersonCamera;
uniform float thunderStrength;
uniform vec4 lightningBoltPosition;
uniform vec3 endFlashPosition;
uniform float endFlashIntensity;
#endif

#ifdef DISTANT_HORIZONS
uniform mat4 dhProjection;
uniform mat4 dhProjectionInverse;
uniform mat4 dhPreviousProjection;
uniform float dhNearPlane;
uniform float dhFarPlane;
uniform int dhRenderDistance;
#endif


// Is this pixel under water? waterline.glsl answers it for each pixel when the surface runs through the camera.
bool sunken = isEyeInWater == 1;


//////////////////// Samplers ////////////////////

uniform sampler2D colortex0;
uniform sampler2D colortex1;
uniform sampler2D colortex2;
uniform sampler2D colortex3;
uniform sampler2D colortex4;
uniform sampler2D colortex5;
uniform sampler2D colortex6;
uniform sampler2D colortex7;
uniform sampler2D depthtex0;
uniform sampler2D depthtex1;
uniform sampler2D noisetex;

// The Nether has no shadow pass
#ifndef NETHER
uniform sampler2D shadowtex0;
uniform sampler2DShadow shadowtex1;
uniform sampler2D shadowcolor0;
#endif

#ifdef DISTANT_HORIZONS
uniform sampler2D dhDepthTex0;
uniform sampler2D dhDepthTex1;
#endif


//////////////////// Materials ////////////////////

// Stored in colortex2, numbers up to 15 are solid
const int SOLID = 0;
const int PLANT = 1;
const int LEAVES = 2;
const int SOFT = 3;
const int ENTITY = 4;
const int HAND = 5;
const int LAVA = 6;
const int UNLIT = 7;
const int GLOWING = 8;
const int FLAME = 9;
const int FUR = 10;    // coats, wool, feathers, bristles
const int SKIN = 11;
const int WATER = 16;
const int STAINED_GLASS = 17;
const int ICE = 18;
const int SLIME = 19;
const int HONEY = 20;
const int NETHER_PORTAL = 21;
const int TINTED_GLASS = 22;
const int TRANSLUCENT = 23;
const int FAR_TERRAIN = 24;
const int TEXT = 25;

// Mobs and players, whatever their surface is
bool isBeing(int material) {
    return material == ENTITY || material == FUR || material == SKIN;
}


//////////////////// Spaces ////////////////////

// The world can be drawn smaller than the screen. It then lies in the lower left corner of all buffers, and viewSize is
// the size of that corner. taa.glsl turns it into a full picture, everything after it counts with screenSize.
vec2 screenSize = vec2(viewWidth, viewHeight);
vec2 screenPixel = 1.0 / screenSize;
#if RENDER_SCALE < 100
#define UPSCALE
// Even, so the half resolution passes fit
vec2 viewSize = max(floor(screenSize * (0.005 * float(RENDER_SCALE))), 1.0) * 2.0;
vec2 renderShare = viewSize / screenSize;
#else
vec2 viewSize = screenSize;
const vec2 renderShare = vec2(1.0);
#endif
vec2 pixelSize = 1.0 / viewSize;

// Sharper mip levels for the smaller picture, the frames together have the detail of the large one
const float textureBias = log2(0.01 * float(RENDER_SCALE));

// Camera jitter in clip space. Vertex shaders add it times w, everything that reads depth removes it again.
// 16 points of the R2 sequence, the start values keep their average on the pixel center. A smaller picture needs more of
// them, or some pixels of the screen would never get a sample of their own.
const int taaPoints = RENDER_SCALE < 60 ? 64 : RENDER_SCALE < 100 ? 32 : 16;

vec2 taaOffset() {
#ifdef TAA
    vec2 point = fract(vec2(0.0885, 0.101) + vec2(0.75487767, 0.56984029) * float(frameCounter % taaPoints));
    return (point * 2.0 - 1.0) * pixelSize;
#else
    return vec2(0.0);
#endif
}

// From the whole screen into the corner that is drawn, works for places and for the way between two of them
vec4 toCorner(vec4 clip) {
#ifdef UPSCALE
    clip.xy = clip.xy * renderShare + (renderShare - 1.0) * clip.w;
#endif
    return clip;
}

vec4 jittered(vec4 clip) {
    clip.xy += taaOffset() * clip.w;
    return toCorner(clip);
}

// Quad of a full screen pass that works on the corner
vec4 cornerQuad(vec2 quad) {
    return toCorner(vec4(quad * 2.0 - 1.0, 0.0, 1.0));
}

// Pixel of the world for a pixel of the screen
ivec2 renderPixel(ivec2 pixel) {
#ifdef UPSCALE
    return min(ivec2((vec2(pixel) + 0.5) * renderShare), ivec2(viewSize) - 1);
#else
    return pixel;
#endif
}

#ifdef FRAGMENT
// Nothing cuts the world off at the edge of the corner, so every program that draws it starts with this
void stayInside() {
#ifdef UPSCALE
    if (any(greaterThanEqual(gl_FragCoord.xy, viewSize))) {
        discard;
    }
#endif
}
#endif

vec3 transform(mat4 m, vec3 p) {
    return mat3(m) * p + m[3].xyz;
}

vec3 project(mat4 m, vec3 p) {
    vec4 h = m * vec4(p, 1.0);
    return h.xyz / h.w;
}

vec3 viewToScene(vec3 view) {
    return transform(gbufferModelViewInverse, view);
}

vec3 sceneToView(vec3 scene) {
    return transform(gbufferModelView, scene);
}

// For sunPosition, upPosition and other view space vectors
vec3 sceneDirection(vec3 view) {
    return normalize(mat3(gbufferModelViewInverse) * view);
}

vec3 screenToView(vec3 screen) {
    vec3 clip = screen * 2.0 - 1.0;
    clip.xy -= taaOffset();
    return project(gbufferProjectionInverse, clip);
}

vec3 viewToScreen(vec3 view) {
    vec3 clip = project(gbufferProjection, view);
    clip.xy += taaOffset();
    return clip * 0.5 + 0.5;
}

// Blocks in front of the camera
float linearDepth(float depth) {
    return gbufferProjection[3].z / (depth * 2.0 - 1.0 + gbufferProjection[2].z);
}

// Size of a pixel in blocks on a surface at this distance, facing is the cosine between its normal and the view.
// Patterns fade out before they get finer than that.
float pixelWidth(float away, float facing) {
    return away * 2.0 / (gbufferProjection[1].y * viewHeight) * inversesqrt(max(facing, 0.01));
}

// The hand is squeezed into a thin slice in front of everything else
bool isHand(float depth) {
    return depth < 0.5 + 0.5 * MC_HAND_DEPTH;
}

float handDepth(float depth) {
    return (depth * 2.0 - 1.0) / MC_HAND_DEPTH * 0.5 + 0.5;
}

// Distant Horizons draws with its own depth range
#ifdef DISTANT_HORIZONS
vec3 screenToViewFar(vec3 screen) {
    vec3 clip = screen * 2.0 - 1.0;
    clip.xy -= taaOffset();
    return project(dhProjectionInverse, clip);
}

vec3 viewToScreenFar(vec3 view) {
    vec3 clip = project(dhProjection, view);
    clip.xy += taaOffset();
    return clip * 0.5 + 0.5;
}

float linearDepthFar(float depth) {
    return dhProjection[3].z / (depth * 2.0 - 1.0 + dhProjection[2].z);
}
#endif

// Where a point of the world was on the screen one frame ago, the history has no jitter
vec3 previousScreen(vec3 scene) {
    vec3 view = transform(gbufferPreviousModelView, scene + cameraPosition - previousCameraPosition);
    return project(gbufferPreviousProjection, view) * 0.5 + 0.5;
}

// The same for the sky, only the rotation of the camera moves it
vec2 previousScreenSky(vec3 direction) {
    vec4 clip = gbufferPreviousProjection * vec4(mat3(gbufferPreviousModelView) * direction, 0.0);
    return clip.w > 0.0 ? clip.xy / clip.w * 0.5 + 0.5 : vec2(-1.0);
}
