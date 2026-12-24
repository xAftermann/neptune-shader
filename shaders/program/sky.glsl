// Neptune Shader
// woldan wno91x xafterman xaeonn
// Copyright 2026. All rights reserved.

// Sky of modded dimensions. Everywhere else deferred1 draws the sky, so nothing is kept here.
// TEXTURED is set for skies with a texture.

#include "/lib/common.glsl"
#include "/lib/color.glsl"

#ifdef VERTEX

out vec2 uv;
out vec4 tint;
out vec3 scene;

void main() {
#ifdef MODDED
    uv = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
    tint = gl_Color;
    vec3 view = (gl_ModelViewMatrix * gl_Vertex).xyz;
    scene = mat3(gbufferModelViewInverse) * view;
    gl_Position = gl_ProjectionMatrix * vec4(view, 1.0);
    gl_Position = jittered(gl_Position);
#else
    uv = vec2(0.0);
    tint = vec4(0.0);
    scene = vec3(0.0);
    gl_Position = vec4(2.0, 2.0, 2.0, 1.0);
#endif
}

#else

uniform sampler2D gtexture;
#ifdef MC_RENDER_STAGE_SKY
uniform int renderStage;
#endif

in vec2 uv;
in vec4 tint;
in vec3 scene;

layout(location = 0) out vec4 outGlow;

void main() {
    stayInside();
#ifdef MODDED
    vec4 color = tint;
#ifdef TEXTURED
    color *= texture(gtexture, uv, textureBias);
#else
#ifdef MC_RENDER_STAGE_SKY
    if (renderStage == MC_RENDER_STAGE_SKY) {
        // The game blends the dome into the fog at the horizon
        float height = normalize(scene).y;
        color.rgb = mix(fogColor, color.rgb, smoothstep(-0.02, 0.32, height));
    }
#endif
#endif
    if (color.a < 0.004) {
        discard;
    }
    outGlow = vec4(toLinear(color.rgb) * 2.2, color.a);
#else
    discard;
    outGlow = vec4(0.0);
#endif
}

#endif
