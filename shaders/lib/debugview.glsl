// Neptune Shader
// woldan wno91x xafterman xaeonn
// Copyright 2026. All rights reserved.

// Looks into the buffers while the game runs, for DEBUG_VIEW. Needs common, color and packing.
// Runs in composite14, after that the G-buffer is gone.

#ifdef FRAGMENT
#if DEBUG_VIEW > 0

vec3 debugPicture(vec2 uv, float exposure) {
    ivec2 pixel = ivec2(uv * viewSize);
    vec3 color = vec3(0.0);
#if DEBUG_VIEW == 1
    color = texelFetch(colortex1, pixel, 0).rgb;
#elif DEBUG_VIEW == 2
    color = unpackSurface(texelFetch(colortex2, pixel, 0)).normal * 0.5 + 0.5;
#elif DEBUG_VIEW == 3
    // Roughness is red, metal green, everything that glows blue
    vec4 data = texelFetch(colortex3, pixel, 0);
    color = vec3(1.0 - data.r, data.g * 255.0 > 229.5 ? 1.0 : 0.0, data.a < 0.998 ? data.a : 0.0);
#elif DEBUG_VIEW == 4
    // Near is white, black starts at 1000 blocks
    color = vec3(1.0 - saturate(log2(1.0 + texelFetch(colortex5, ivec2(uv * screenSize), 0).a) / 10.0));
#elif DEBUG_VIEW == 5
#ifndef NETHER
    vec2 spot = (uv - 0.5) * vec2(aspectRatio, 1.0) + 0.5;
    if (spot == saturate(spot)) {
        color = textureLod(shadowtex0, spot, 0.0).r * textureLod(shadowcolor0, spot, 0.0).rgb;
    }
#endif
#elif DEBUG_VIEW == 6
    color = vec3(textureLod(colortex6, openUv(uv), 0.0).a);
#elif DEBUG_VIEW == 7
    // Lamps are red, the sky is green
    color = vec3(unpackSurface(texelFetch(colortex2, pixel, 0)).light, 0.0);
#elif DEBUG_VIEW == 8
    color = toGamma(saturate(textureLod(colortex7, fogUv(uv), 0.0).rgb * exposure));
#else
#ifdef SSGI
    color = toGamma(saturate(textureLod(colortex6, bounceUv(uv), 0.0).rgb * exposure));
#endif
#endif
    return color;
}

#endif
#endif
