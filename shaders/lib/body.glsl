// Neptune Shader
// woldan wno91x xafterman xaeonn
// Copyright 2026. All rights reserved.

// What the vertex shader of objects.glsl tells about a mob, the inside of an interface block.
// objects.glsl reads this file once for every side of a stage. The geometry shader copies all of it for every layer of
// fur, so it is packed as tight as it gets.

vec4 place;         // on the texture, light of the game
vec4 tint;
vec3 scene;
vec3 flatNormal;
flat vec4 flatTangent;
flat vec4 tile;
flat uvec4 traits;  // packTraits
flat uvec4 names;   // packNames
flat vec2 coat;     // height inside of the fur, 0 on the body and 1 at the tips, and how much of the hair really stands out
