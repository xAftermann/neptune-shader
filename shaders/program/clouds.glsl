// Neptune Shader
// woldan wno91x xafterman xaeonn
// Copyright 2026. All rights reserved.

// Clouds of the game, only drawn when the volumetric clouds are switched off

#include "/lib/common.glsl"
#include "/lib/noise.glsl"
#include "/lib/packing.glsl"
#include "/lib/color.glsl"
#include "/lib/pbr.glsl"
#include "/lib/shadows.glsl"
#include "/lib/lighting.glsl"
#include "/lib/volumetricclouds.glsl"
#include "/lib/netheratmosphere.glsl"
#include "/lib/water.glsl"
#include "/lib/forward.glsl"

#if defined VOLUMETRIC_CLOUDS && defined OVERWORLD && !defined MODDED
#define HIDDEN
#endif

#ifdef VERTEX

out vec2 uv;
out vec4 tint;
out vec3 scene;
out vec3 flatNormal;

void main() {
#ifdef HIDDEN
    uv = vec2(0.0);
    tint = vec4(0.0);
    scene = vec3(0.0);
    flatNormal = vec3(0.0);
    gl_Position = vec4(2.0, 2.0, 2.0, 1.0);
#else
    uv = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
    tint = gl_Color;
    vec3 view = (gl_ModelViewMatrix * gl_Vertex).xyz;
    scene = viewToScene(view);
    flatNormal = mat3(gbufferModelViewInverse) * (gl_NormalMatrix * gl_Normal);
    gl_Position = gl_ProjectionMatrix * vec4(view, 1.0);
    gl_Position = jittered(gl_Position);
#endif
    prepareForward();
}

#else

uniform sampler2D gtexture;

in vec2 uv;
in vec4 tint;
in vec3 scene;
in vec3 flatNormal;

layout(location = 0) out vec4 outColor;

void main() {
    stayInside();
#ifdef HIDDEN
    discard;
    outColor = vec4(0.0);
#else
    vec4 color = texture(gtexture, uv, textureBias) * tint;
    if (color.a < 0.1) {
        discard;
    }
    // Newer versions send no normal
    vec3 n = cross(dFdx(scene), dFdy(scene));
    n = dot(flatNormal, flatNormal) > 0.01 ? normalize(flatNormal) : n * inversesqrt(max(dot(n, n), 1e-20));
    vec3 v = -normalize(scene);
    n = dot(n, v) < 0.0 ? -n : n;
    KeyLight key = frameKey();
    float front = 0.45 + 0.35 * dot(n, key.direction);
    float through = 0.8 * PI * phase(-dot(v, key.direction), 0.65);
    vec3 result = key.color * (front + through) + skyLight(frameSky(scene + cameraPosition, n), n);
    // They melt into the air far away
    float cover = 0.8 * color.a * linearStep(1600.0, 500.0, length(scene.xz));
    outColor = vec4(result * 0.8 * cover, cover);
#endif
}

#endif
