// Neptune Shader
// woldan wno91x xafterman xaeonn
// Copyright 2026. All rights reserved.

// Simple boxes of Distant Horizons, for example beacon beams. Added to the HDR buffer.

#include "/lib/common.glsl"
#include "/lib/color.glsl"

#ifdef VERTEX

out vec4 tint;

void main() {
    tint = gl_Color;
    vec3 view = (gl_ModelViewMatrix * gl_Vertex).xyz;
    gl_Position = gl_ProjectionMatrix * vec4(view, 1.0);
    gl_Position = jittered(gl_Position);
}

#else

in vec4 tint;

layout(location = 0) out vec4 outGlow;

void main() {
    stayInside();
    if (tint.a < 0.004) {
        discard;
    }
    outGlow = vec4(toLinear(tint.rgb) * (tint.a * 4.0 * EMISSION_STRENGTH), 1.0);
}

#endif
