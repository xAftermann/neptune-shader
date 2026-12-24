// Neptune Shader
// woldan wno91x xafterman xaeonn
// Copyright 2026. All rights reserved.

// From light to picture: bloom, exposure, tone mapping and the color settings of the menu

#include "/lib/common.glsl"
#include "/lib/noise.glsl"
#include "/lib/packing.glsl"
#include "/lib/color.glsl"
#include "/lib/bloom.glsl"
#include "/lib/lens.glsl"
#include "/lib/cinema.glsl"
#include "/lib/tonemapping.glsl"
#include "/lib/debugview.glsl"

#ifdef VERTEX

flat out float exposure;
flat out vec3 balance;
flat out vec4 lens;
flat out float sway;
flat out float halo;
#if ANAMORPHIC_FLARE > 0
flat out vec3 flare;
#endif
#if ELYTRA_SPEED_LINES > 0
flat out vec3 rush;
#endif

void main() {
    gl_Position = vec4(gl_MultiTexCoord0.xy * 2.0 - 1.0, 0.0, 1.0);
    exposure = texelFetch(colortex5, ivec2(0), 0).a * exp2(EXPOSURE_BIAS);
    balance = whiteBalance(vec3(1.0), float(WHITE_BALANCE));
    lens = texelFetch(colortex7, lightTexel(6), 0);
    sway = texelFetch(colortex7, lightTexel(7), 0).x;
    // Damp air around a lamp glows, but only the night shows it
    halo = 0.0;
#ifdef OVERWORLD
    float night = smoothstep(0.02, -0.12, sceneDirection(sunPosition).y);
    float damp = max(texelFetch(colortex7, lightTexel(11), 0).x, 0.35 + 0.6 * saturate(biomeHumidity));
    halo = 0.10 * LIGHT_HALOS * night * damp * (1.0 - 0.8 * biomeDry) * (isEyeInWater == 0 ? 1.0 : 0.0);
#endif
#if ANAMORPHIC_FLARE > 0
    flare = flareSource(exposure);
#endif
#if ELYTRA_SPEED_LINES > 0
    // Real speed of the camera. A jump of more than 150 blocks a second is a teleport, not a flight.
    vec3 move = cameraPosition - previousCameraPosition;
    float speed = length(move) / max(frameTime, 0.001);
    rush = vec3(0.5, 0.5, smoothstep(20.0, 45.0, speed) * step(speed, 150.0) * (isEyeInWater == 0 ? 1.0 : 0.0));
    // The streaks come out of the point that the camera flies towards
    vec3 ahead = mat3(gbufferModelView) * move;
    if (rush.z > 0.0 && ahead.z < -0.001) {
        vec4 clip = gbufferProjection * vec4(ahead, 1.0);
        rush.xy = clamp(clip.xy / clip.w * 0.5 + 0.5, 0.25, 0.75);
    }
#endif
#ifdef WATER_LENS_DROPLETS
    // Rain only hits the glass when it looks up, and only below the open sky
    float up = -gbufferModelView[1].z;
    float open = linearStep(0.85, 0.98, float(eyeBrightnessSmooth.y) / 240.0) * (1.0 - biomeDry) * (1.0 - biomeSnow);
    float rain = isEyeInWater == 0 ? 0.55 * rainStrength * smoothstep(0.35, 0.85, up) * open : 0.0;
    lens.x = max(lens.x, rain);
#else
    lens.x = 0.0;
#endif
#ifndef WATER_DIVE_SURGE
    lens.y = 0.0;
#endif
}

#else

flat in float exposure;
flat in vec3 balance;
flat in vec4 lens;
flat in float sway;
flat in float halo;
#if ANAMORPHIC_FLARE > 0
flat in vec3 flare;
#endif
#if ELYTRA_SPEED_LINES > 0
flat in vec3 rush;

// Faint streaks that only fill the outer edge of the screen and never the middle
vec3 speedLines(vec3 color, vec2 uv) {
    vec2 offset = (uv - rush.xy) * vec2(viewWidth / viewHeight, 1.0);
    float away = length(offset);
    float edge = smoothstep(0.45, 0.85, away);
    if (edge <= 0.0) {
        return color;
    }
    float angle = atan(offset.y, offset.x);
    float n = valueNoise(vec2(angle * 64.0, away * 2.5 - frameTimeCounter * 7.0));
    float line = smoothstep(0.80, 0.97, n) * edge * rush.z;
    return mix(color, vec3(0.92, 0.96, 1.0), 0.16 * line);
}
#endif

layout(location = 0) out vec4 result;

void main() {
    vec2 uv = gl_FragCoord.xy * screenPixel;
    vec3 color;
    vec3 shine = vec3(0.0);
    if (highest(lens.xyz) > 0.0 || sway > 0.001) {
        vec2 middle = uv - 0.5;
        vec2 bent = clamp(uv + lensShift(uv, lens, sway, shine), screenPixel, 1.0 - screenPixel);
#if DOF_MODE > 0 || MOTION_BLUR > 0
        color = cameraPicture(bent);
#else
        color = textureLod(colortex5, bent, 0.0).rgb;
#endif
        if (shine.y > 0.0) {
            color.r = textureLod(colortex5, clamp(bent - middle * shine.y, screenPixel, 1.0 - screenPixel), 0.0).r;
            color.b = textureLod(colortex5, clamp(bent + middle * shine.y, screenPixel, 1.0 - screenPixel), 0.0).b;
        }
        uv = bent;
    } else {
#if DOF_MODE > 0 || MOTION_BLUR > 0
        color = cameraPicture(uv);
#else
        color = texelFetch(colortex5, ivec2(gl_FragCoord.xy), 0).rgb;
#endif
    }
#ifdef BLOOM
    // Both share the light, the picture does not get brighter as a whole
    vec3 glow = textureLod(colortex0, tileUv(uv, 1), 0.0).rgb;
    // Water scatters the light of lamps, they get a wide halo in there
    float share = min(0.075 * BLOOM_STRENGTH * (1.0 + 1.4 * sway), 0.6);
    color = mix(color, glow, share);
    if (halo > 0.0 && unpackSurface(texelFetch(colortex2, renderPixel(ivec2(gl_FragCoord.xy)), 0)).material != TEXT) {
        // The fourth level is wide and still holds its own part of the bloom. Only lamps are bright enough at night.
        vec3 wide = textureLod(colortex4, tileUv(uv, 4), 0.0).rgb * exposure;
        float bright = highest(wide);
        color += wide * (halo * saturate(bright - 0.15) / (exposure * (1.0 + 0.15 * bright)));
    }
#endif
    color *= exposure * balance;
#if ANAMORPHIC_FLARE > 0
    color += flareLight(uv, flare);
#endif
    color *= 1.0 + shine.x;
    if (shine.z > 0.0) {
        // Violet closes in from the corners, the middle stays clear
        float edge = smoothstep(0.25, 0.85, length(gl_FragCoord.xy * screenPixel - 0.5) * 1.2);
        color *= mix(vec3(1.0), vec3(0.50, 0.26, 0.72), 0.8 * edge * shine.z);
        color += vec3(0.050, 0.010, 0.110) * (edge * shine.z);
    }
    color = contrast(color, CONTRAST);
    color = colorProfile(tonemap(color));
    color = saturation(color, SATURATION);
    color = vibrance(color, VIBRANCE);
    result = vec4(saturate(toGamma(color)), 1.0);
#if ELYTRA_SPEED_LINES > 0
    if (rush.z > 0.0) {
        result.rgb = speedLines(result.rgb, gl_FragCoord.xy * screenPixel);
    }
#endif
#if DEBUG_VIEW > 0
    result.rgb = debugPicture(gl_FragCoord.xy * screenPixel, exposure);
#endif
}

#endif
