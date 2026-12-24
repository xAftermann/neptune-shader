// Neptune Shader
// woldan wno91x xafterman xaeonn
// Copyright 2026. All rights reserved.

// Effects of a film camera: depth of field, motion blur and the streak of an anamorphic lens. All of them are off
// by default. The tone mapping pass collects both kinds of blur in one loop, so no buffer is needed for them.
// Needs common, noise and packing.

#if ANAMORPHIC_FLARE > 0

#ifdef VERTEX

// Place of the sun or of the black hole on the screen, strength in z.
// The picture itself tells how much of it can be seen, so hills and clouds cover it without a test of their own.
vec3 flareSource(float exposure) {
#ifdef NETHER
    return vec3(0.0);
#else
#ifdef END
    vec3 light = normalize(shadowLightPosition);
    const float size = 0.085 * BLACK_HOLE_SIZE;
#else
    vec3 light = normalize(sunPosition);
    const float size = 0.011 * SUN_SIZE;
#endif
    if (light.z > -0.15) {
        return vec3(0.0);
    }
    vec2 middle = viewToScreen(light * 100.0).xy - 0.5 * taaOffset();
    vec2 room = min(middle, 1.0 - middle);
    float inside = smoothstep(-0.05, 0.05, min(room.x, room.y));
    float sum = 0.0;
    for (int i = 0; i < 24; i++) {
        float angle = TAU * GOLDEN * float(i);
        vec2 side = vec2(cos(angle), sin(angle)) * (size * sqrt((float(i) + 0.5) / 24.0));
        vec2 spot = middle + side * 0.5 * vec2(gbufferProjection[0].x, gbufferProjection[1].y);
        if (spot == saturate(spot)) {
            ivec2 pixel = min(ivec2(spot * screenSize), ivec2(screenSize) - 1);
            vec3 color = texelFetch(colortex5, pixel, 0).rgb * exposure;
            sum += texelFetch(depthtex0, renderPixel(pixel), 0).r >= 1.0 ? saturate((highest(color) - 1.5) * 0.25) : 0.0;
        }
    }
    return vec3(middle, inside * sum / 24.0);
#endif
}

#else

// Long thin line through the light, and some faint spots on the other side of the lens
vec3 flareLight(vec2 uv, vec3 source) {
    if (source.z <= 0.002) {
        return vec3(0.0);
    }
    const float power = ANAMORPHIC_FLARE == 2 ? 1.6 : 0.65;
#ifdef END
    const vec3 tint = vec3(1.00, 0.36, 0.72);
#else
    const vec3 tint = vec3(0.30, 0.56, 1.00);
#endif
    vec2 side = vec2(aspectRatio, 1.0);
    vec2 way = abs((uv - source.xy) * side);
    float line = exp(-2.6 * way.x) * exp(-sqr(way.y / 0.0032)) + 0.22 * exp(-1.7 * way.x) * exp(-way.y / 0.012);
    float spots = 0.0;
    for (int i = 0; i < 3; i++) {
        float far = 0.35 + 0.45 * float(i);
        vec2 q = (uv - 0.5 + (source.xy - 0.5) * far) * side / vec2(0.020 + 0.016 * float(i), 0.045 + 0.030 * float(i));
        spots += smoothstep(1.0, 0.7, dot(q, q)) * 0.028;
    }
    return (tint * line + mix(tint, vec3(1.0), 0.3) * spots) * (power * source.z);
}

#endif

#endif


#if DOF_MODE > 0 || MOTION_BLUR > 0

#ifdef FRAGMENT

const int fewestSamples = 14;
const int mostSamples = 48;

// How far a pixel of the world moves while the shutter is open, on the screen. The hand and floating text stay sharp.
vec2 shutterShift(ivec2 pixel) {
#if MOTION_BLUR > 0
    float depth = texelFetch(depthtex0, pixel, 0).r;
    if (isHand(depth) || length(cameraPosition - previousCameraPosition) > 16.0) {
        return vec2(0.0);
    }
    if (unpackSurface(texelFetch(colortex2, pixel, 0)).material == TEXT) {
        return vec2(0.0);
    }
    vec2 uv = (vec2(pixel) + 0.5) * pixelSize;
    vec3 scene = viewToScene(screenToView(vec3(uv, min(depth, 0.99999))));
    vec2 before = depth >= 1.0 ? previousScreenSky(normalize(scene)) : previousScreen(scene).xy;
    if (before.x < -0.9) {
        return vec2(0.0);
    }
    vec2 shift = uv - before - 0.5 * taaOffset();
    // Counted in pictures of a 60 Hz film, so the blur does not depend on the speed of the computer
    const float open = (MOTION_BLUR == 2 ? 0.80 : 0.30) * MOTION_BLUR_STRENGTH;
    const float most = MOTION_BLUR == 2 ? 0.070 : 0.030;
    shift *= open * clamp(0.016667 / max(frameTime, 0.001), 0.25, 6.0);
    float size = length(shift);
    return size > most ? shift * (most / size) : shift;
#else
    return vec2(0.0);
#endif
}

#if DOF_MODE > 0

// The largest blur, as a part of the height of the screen
const float widestBlur = 0.022;

float focusDistance() {
#if DOF_MODE == 1
    return exp2(texelFetch(colortex7, lightTexel(11), 0).y);
#else
    return DOF_FOCUS_DISTANCE;
#endif
}

// Blocks in front of the camera, TAA has left them in the alpha of the picture. Glass counts as air there,
// or every window would blur the view. Only things this close can be the hand.
bool handAt(ivec2 pixel, float away) {
    return away < 2.0 && isHand(texelFetch(depthtex1, renderPixel(pixel), 0).r);
}

// Radius of the disk that a point turns into
float blurSize(float away, float focus) {
    return min(0.040 * DOF_APERTURE * abs(1.0 / focus - 1.0 / max(away, 0.3)), widestBlur);
}

#endif

// The finished picture at uv as the film would see it
vec3 cameraPicture(vec2 uv) {
    ivec2 last = ivec2(screenSize) - 1;
    // Pixel zero holds the exposure instead of a distance, nothing here reads the first row and column
    ivec2 pixel = clamp(ivec2(uv * screenSize), ivec2(1), last);
    vec3 sharp = textureLod(colortex5, uv, 0.0).rgb;
    vec2 shift = shutterShift(renderPixel(pixel));
    float wide = 0.0;
    vec2 disk = vec2(1.0 / aspectRatio, 1.0);
    float dither = blueNoise(ivec2(gl_FragCoord.xy), ditherFrame);
#if DOF_MODE > 0
    float focus = focusDistance();
    float away = texelFetch(colortex5, pixel, 0).a;
#ifdef DOF_KEEP_HAND
    if (handAt(pixel, away)) {
        return sharp;
    }
#endif
    float own = blurSize(away, focus);
    wide = own;
    // Something blurred in front spills over its edges, so the neighborhood decides how far to look
    for (int i = 0; i < 12; i++) {
        float angle = TAU * (GOLDEN * float(i) + dither);
        vec2 side = vec2(cos(angle), sin(angle)) * (widestBlur * (float(i) + 0.5) / 12.0);
        ivec2 spot = clamp(ivec2((uv + side * disk) * screenSize), ivec2(1), last);
        float other = texelFetch(colortex5, spot, 0).a;
        float size = blurSize(other, focus);
#ifdef DOF_KEEP_HAND
        size = handAt(spot, other) ? 0.0 : size;
#endif
        wide = other < away && size > length(side) ? max(wide, size) : wide;
    }
#endif
    if (wide * viewHeight < 0.7 && length(shift * screenSize) < 0.7) {
        return sharp;
    }
    vec3 sum = sharp;
    float total = 1.0;
    // A small disk is full with a few samples
    int count = clamp(int(2.5 * sqr(wide * viewHeight)), fewestSamples, mostSamples);
#if DOF_MODE > 0
    // The middle of a wide disk gets no more than its share
    total = saturate(1.0 / max(sqr(wide * viewHeight) * 3.14 / float(count), 1.0)) + 0.02;
    sum *= total;
#endif
    for (int i = 0; i < count; i++) {
        float part = (float(i) + 0.5) / float(count);
        float angle = TAU * (GOLDEN * float(i) + dither);
        float away2 = wide * sqrt(part);
        vec2 side = vec2(cos(angle), sin(angle)) * away2;
        vec2 spot = uv + side * disk + shift * (fract(GOLDEN * float(i) * 3.0 + dither) - 0.5);
        if (spot != saturate(spot)) {
            continue;
        }
        ivec2 other = clamp(ivec2(spot * screenSize), ivec2(1), last);
        vec4 light = texelFetch(colortex5, other, 0);
        float weight = 1.0;
#if DOF_MODE > 0
        float found = light.a;
        float size = blurSize(found, focus);
        // Things behind a sharp edge may not bleed over it
        size = found > away ? min(size, own) : size;
        weight = saturate((size - away2) * viewHeight + 1.0);
#ifdef DOF_KEEP_HAND
        weight = handAt(other, found) ? 0.0 : weight;
#endif
#endif
#if MOTION_BLUR > 0
        weight = isHand(texelFetch(depthtex0, renderPixel(other), 0).r) ? 0.0 : weight;
#endif
        sum += light.rgb * weight;
        total += weight;
    }
    return sum / max(total, 1e-4);
}

#endif

#endif
