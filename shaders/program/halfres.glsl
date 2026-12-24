// Neptune Shader
// woldan wno91x xafterman xaeonn
// Copyright 2026. All rights reserved.

// Half resolution: clouds, ambient occlusion and bounced light, all of them gather over several frames

#include "/lib/common.glsl"
#include "/lib/noise.glsl"
#include "/lib/packing.glsl"
#include "/lib/color.glsl"
#include "/lib/pbr.glsl"
#include "/lib/shadows.glsl"
#include "/lib/lighting.glsl"
#include "/lib/volumetricclouds.glsl"
#include "/lib/overworldsky.glsl"
#include "/lib/endsky.glsl"
#include "/lib/netheratmosphere.glsl"
#include "/lib/water.glsl"
#include "/lib/gbuffer.glsl"
#include "/lib/ambientocclusion.glsl"
#include "/lib/bouncedlight.glsl"

#ifdef VERTEX

void main() {
    gl_Position = vec4(gl_MultiTexCoord0.xy * 2.0 - 1.0, 0.0, 1.0);
    prepareSky();
}

#else

layout(location = 0) out vec4 result;

#if defined OVERWORLD && !defined MODDED && defined VOLUMETRIC_CLOUDS
#define DRAW_CLOUDS
#endif

#ifdef DRAW_CLOUDS

// Pixels that show the sky, or fade into it at the edge of the world
bool openPixel(ivec2 pixel) {
    pixel = min(pixel, ivec2(viewSize) - 1);
#ifdef BORDER_FOG
    float edge = far;
#ifdef DISTANT_HORIZONS
    edge = max(edge, float(dhRenderDistance));
#endif
    return solidAway(pixel) > 0.45 * edge;
#else
    return solidAway(pixel) >= skyAway;
#endif
}

// Clouds in rgb. Where no sky is visible the last channel is 2 larger, so the two kinds never get mixed.
vec3 clouds(ivec2 pixel, Spot spot, float noise) {
    // Center of the four pixels
    vec2 uv = (vec2(pixel) + 1.0) * pixelSize;
    vec3 direction = normalize(mat3(gbufferModelViewInverse) * screenToView(vec3(uv, 0.5)));
    bool open = openPixel(pixel) || openPixel(pixel + ivec2(1, 0)) || openPixel(pixel + ivec2(0, 1)) || openPixel(pixel + ivec2(1, 1));
    vec3 now = renderClouds(direction, open ? 1e6 : length(spot.scene), cloudLight(sunVector), noise);
    float mark = open ? 0.0 : 2.0;

    vec2 before = historyUv(cloudAnchor(direction));
    vec3 ahead = mat3(gbufferPreviousModelView) * direction;
    if (ahead.z < -0.05 && before == saturate(before)) {
        // Filtered by hand, only with pixels of the same kind
        vec2 place = before * viewSize * 0.5 - 0.5;
        ivec2 corner = ivec2(floor(place));
        vec2 part = place - vec2(corner);
        ivec2 last = ivec2(viewSize * 0.5) - 1;
        vec4 sum = vec4(0.0);
        for (int i = 0; i < 4; i++) {
            ivec2 side = ivec2(i & 1, i >> 1);
            vec3 old = texelFetch(colortex6, clamp(corner + side, ivec2(0), last), 0).rgb;
            vec2 share = mix(1.0 - part, part, vec2(side));
            float weight = (old.b > 1.5) == open ? 0.0 : share.x * share.y;
            sum += vec4(old - vec3(0.0, 0.0, mark), 1.0) * weight;
        }
        if (sum.a > 0.1 && texelFetch(colortex5, ivec2(before * screenSize), 0).a > 0.0) {
            // While the camera moves the old picture gets softer, so it counts less
            float motion = length((before - uv) * viewSize);
            now = mix(sum.rgb / sum.a, now, mix(0.07, 0.16, saturate(motion * 0.25)));
        }
    }
    return now + vec3(0.0, 0.0, mark);
}

#endif

void main() {
    ivec2 low = ivec2(gl_FragCoord.xy);
#ifdef UPSCALE
    vec2 corner = low.y >= bounceCorner().y ? vec2(bounceCorner()) : vec2(0.0);
    if (any(greaterThanEqual(gl_FragCoord.xy - corner, 0.5 * viewSize))) {
        result = vec4(0.0, 0.0, 1.0, 1.0);
        return;
    }
#endif
#ifdef SSGI
    if (low.y >= bounceCorner().y) {
        result = bouncedLight(low - bounceCorner());
        return;
    }
#endif
    ivec2 pixel = fullPixel(low);
    Spot spot = readSpot(pixel, false);
    vec2 noise = blueNoise2(low, ditherFrame);
    result = vec4(0.0, 0.0, 1.0, 1.0);

#ifdef DRAW_CLOUDS
    result.rgb = clouds(pixel, spot, noise.x);
#endif

#ifdef GTAO
    if (!spot.sky) {
        Surface s = unpackSurface(texelFetch(colortex2, pixel, 0));
        if (s.material != HAND) {
            vec3 normal = mat3(gbufferModelView) * s.flatNormal;
            // Crossed plants count as ground, seen from the side that normal would point away from the eye
            float facing = dot(normal, normalize(-spot.view));
            normal = facing < 0.05 ? normalize(normal + normalize(-spot.view) * (0.06 - facing)) : normal;
            result.a = openSky(spot, normal, noise);
            vec2 before = historyUv(spot.scene);
            if (remembered(spot, before)) {
                result.a = mix(textureLod(colortex6, openUv(before), 0.0).a, result.a, 0.10);
            }
        }
    }
#endif
}

#endif
