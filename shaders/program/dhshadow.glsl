// Neptune Shader
// woldan wno91x xafterman xaeonn
// Copyright 2026. All rights reserved.

// Shadow map: distant terrain of Distant Horizons, only with the option for it

#include "/lib/common.glsl"
#include "/lib/packing.glsl"
#include "/lib/shadows.glsl"

#ifdef VERTEX

flat out float caster;

void main() {
    vec3 scene = transform(shadowModelViewInverse, (gl_ModelViewMatrix * gl_Vertex).xyz);
    caster = CASTER_SOLID;
#ifdef DISTANT_HORIZONS
    caster = dhMaterialId == DH_BLOCK_WATER ? CASTER_WATER : CASTER_SOLID;
#endif
    gl_Position = vec4(distortShadow(sceneToShadow(scene)), 1.0);
    // Real chunks cast their own shadows, the rough copy of them would cover gaps and caves
    if (length(scene.xz) < 0.5 * far) {
        gl_Position = vec4(2.0, 2.0, 2.0, 1.0);
    }
}

#else

flat in float caster;

layout(location = 0) out vec4 result;

void main() {
    result = vec4(1.0, 1.0, 1.0, caster);
}

#endif
