#version 330 compatibility
// Neptune Shader
// woldan wno91x xafterman xaeonn
// Copyright 2026. All rights reserved.

#define OVERWORLD
#define MODDED
#define FRAGMENT
#define ENTITIES
#define SEETHROUGH
#define GROWING

#if defined IS_IRIS && MC_VERSION >= 11800
/* DRAWBUFFERS:42 */
#else
/* DRAWBUFFERS:0123 */
#endif

#include "/program/objects.glsl"
