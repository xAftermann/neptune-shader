// Neptune Shader
// woldan wno91x xafterman xaeonn
// Copyright 2026. All rights reserved.

// Cracks on a block that is being mined, blended as 2 * crack * color below.
// OptiFine draws them before the lighting and Iris after it, so both the albedo and the scene get darker.

#include "/lib/common.glsl"

#ifdef VERTEX

out vec2 uv;

void main() {
    uv = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
    vec3 scene = transform(gbufferModelViewInverse, (gl_ModelViewMatrix * gl_Vertex).xyz);
    gl_Position = gl_ProjectionMatrix * vec4(sceneToView(scene), 1.0);
    gl_Position = jittered(gl_Position);
}

#else

uniform sampler2D gtexture;

in vec2 uv;

layout(location = 0) out vec4 outScene;
layout(location = 1) out vec4 outColor;

void main() {
    stayInside();
    vec4 color = texture(gtexture, uv, textureBias);
    if (color.a < 0.1) {
        discard;
    }
    // The scene is linear, the factor of the blending has to follow the same curve
    outScene = vec4(0.5 * pow(2.0 * color.rgb, vec3(2.2)), 1.0);
    outColor = vec4(color.rgb, 1.0);
}

#endif
