// Neptune Shader
// woldan wno91x xafterman xaeonn
// Copyright 2026. All rights reserved.

// Shadow map: blocks, mobs and colored light behind glass

#include "/lib/common.glsl"
#include "/lib/noise.glsl"
#include "/lib/packing.glsl"
#include "/lib/color.glsl"
#include "/lib/pbr.glsl"
#include "/lib/shadows.glsl"
#include "/lib/lighting.glsl"
#include "/lib/water.glsl"

#ifdef VERTEX

// Iris hands the ids of mobs and chests over in the place where blocks have mc_Entity. Read as a block such an id can
// be any plant, so these two programs (OBJECTS) must not look at it.
#ifndef OBJECTS
#include "/lib/waving.glsl"
#include "/lib/flame.glsl"
#include "/lib/foliage.glsl"

in vec2 mc_Entity;
in vec2 mc_midTexCoord;
in vec4 at_midBlock;
#endif

out vec2 uv;
out vec4 tint;
flat out int block;

void main() {
    uv = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
    tint = gl_Color;

    vec3 scene = transform(shadowModelViewInverse, (gl_ModelViewMatrix * gl_Vertex).xyz);
#ifdef OBJECTS
    block = 0;
#else
    block = int(max(mc_Entity.x, 0.0) + 0.5);
    float level = cleanLight((gl_TextureMatrix[1] * gl_MultiTexCoord1).xy).y;
    // The shadow of a single plant is smaller than a pixel far away. Every block has its own limit, so there is no line.
    vec3 middle = scene + at_midBlock.xyz / 64.0;
    if (block >= 100 && block <= 104 && length(middle) > 56.0 + 24.0 * fract(dot(floor(middle + cameraPosition).xz, vec2(0.618, 0.383)))) {
        gl_Position = vec4(2.0, 2.0, 2.0, 1.0);
        return;
    }
    vec3 face = normalize(mat3(shadowModelViewInverse) * (gl_NormalMatrix * gl_Normal));
    scene += plantOffset(block, scene, at_midBlock.xyz / 64.0, gl_MultiTexCoord0.y < mc_midTexCoord.y, level, face);
#endif
    gl_Position = vec4(distortShadow(sceneToShadow(scene)), 1.0);
}

#else

uniform sampler2D gtexture;
uniform int entityId;
uniform float alphaTestRef;

in vec2 uv;
in vec4 tint;
flat in int block;

layout(location = 0) out vec4 result;

void main() {
    // Names, the round blob below mobs, flames, the crystal beam and lightning cast no shadow
    if (entityId == 800 || entityId == 801 || entityId == 802 || entityId == 812 || entityId == 825) {
        discard;
    }
    if (block == 200) {
        result = vec4(1.0, 1.0, 1.0, CASTER_WATER);
        return;
    }
    vec4 color = texture(gtexture, uv);
    color.rgb *= tint.rgb;
    if (color.a < max(alphaTestRef, 0.1)) {
        discard;
    }
    bool clear = block == 201 || block == 250 || (block >= 203 && block <= 206);
    if (clear) {
        // Dense parts of the glass take more out of the light
        vec3 hue = toLinear(color.rgb / max(highest(color.rgb), 0.01));
        result = packTint(mix(vec3(1.0), hue, saturate(1.5 * color.a)) * (1.0 - 0.25 * color.a), CASTER_GLASS);
        return;
    }
    result = vec4(color.rgb, CASTER_SOLID);
}

#endif
