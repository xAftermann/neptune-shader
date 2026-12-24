// Neptune Shader
// woldan wno91x xafterman xaeonn
// Copyright 2026. All rights reserved.

// Living leaves and meadows. Every block of leaves is lit like a round bush made of clusters that lean their own way,
// no two trees are quite the same green, plants are dark at their feet and catch dew in the morning.
// Needs common, noise. Only for the fragment shader of the solid blocks.
//
// In: inside is the place seen from the middle of the block, rest the place in the world without the wind.
// Out: changes the color, the normal and the material data.
// INVARIANT: everything hangs on rest, so nothing swims over the leaves while they wave.

#if LUSH_FOLIAGE > 0

const float lushStrength = LUSH_FOLIAGE == 2 ? 1.0 : 0.55;

// How much the texture ends next to this texel, those rims of the leaves let the most light through.
// wide is the size of a pixel. Where a texel is smaller than that, the usual share of rims stands in.
float leafRim(sampler2D image, vec2 spot, vec4 tile, float cut, float wide) {
    float near = linearStep(0.110, 0.070, wide);
    if (near <= 0.0) {
        return 0.45;
    }
    vec2 texel = 1.0 / vec2(textureSize(image, 0));
    vec2 low = tile.xy - max(tile.zw - 0.5 * texel, 0.0);
    vec2 high = tile.xy + max(tile.zw - 0.5 * texel, 0.0);
    float open = textureLod(image, clamp(spot + vec2(texel.x, 0.0), low, high), 0.0).a;
    open = min(open, textureLod(image, clamp(spot - vec2(texel.x, 0.0), low, high), 0.0).a);
    open = min(open, textureLod(image, clamp(spot + vec2(0.0, texel.y), low, high), 0.0).a);
    open = min(open, textureLod(image, clamp(spot - vec2(0.0, texel.y), low, high), 0.0).a);
    return mix(0.45, open < cut ? 1.0 : 0.0, near);
}

// Light passes through more of it, share from 0 to 1
void thinner(inout vec4 data, float share) {
    if (data.b * 255.0 > 64.5) {
        data.b = mix(data.b, 250.0 / 255.0, saturate(share));
    }
}

// Drops of dew sit on single texels in the first hour of a dry day and flash when the sun hits them
void morningDew(inout vec4 data, vec3 rest) {
    float morning = smoothstep(0.0, 0.015, sunAngle) * smoothstep(0.10, 0.05, sunAngle) * (1.0 - rainStrength);
    if (morning > 0.0 && random(ivec3(floor(rest * 16.0))) > 0.955) {
        data.r = max(data.r, 0.74 * morning);
        data.g = max(data.g, 0.09 * morning);
    }
}

void lushLeaves(inout vec3 color, inout vec3 normal, inout vec4 data, vec3 face, vec3 v, vec3 inside, vec3 rest,
        float rim, float wide) {
    const float power = lushStrength;
    float fade = linearStep(0.20, 0.06, wide);
    vec3 dice = random3(ivec3(floor((rest - face * 0.03) * 3.0)));
    // A round bush instead of a box, and clusters of leaves that each lean another way
    if (dot(inside, inside) > 0.01) {
        normal = normalize(mix(normal, normalize(inside + 0.25 * face), 0.60 * power));
    }
    normal = normalize(normal + (dice - 0.5) * (1.1 * power * fade));
    float back = dot(normal, v);
    normal = back < 0.05 ? normalize(normal + v * (0.05 - back)) : normal;

    // Some trees are warmer and some cooler, single clusters lighter or darker
    float green = smoothstep(0.0, 0.06, color.g - max(color.r, color.b));
    float tree = smoothstep(0.25, 0.75, valueNoise(rest.xz * 0.075 + 3.0));
    vec3 hue = mix(vec3(0.88, 0.98, 0.99), vec3(1.11, 1.05, 0.78), tree);
    color *= mix(vec3(1.0), hue, 0.85 * green * power);
    color *= 1.0 + (dice.x - 0.45) * (0.55 * power * mix(0.35, 1.0, fade));

    thinner(data, rim * power);
    // Waxy leaves shine softly, never so smooth that the reflections have to trace them
    data.r = mix(data.r, 0.30 + 0.20 * dice.z, 0.7 * power);
    morningDew(data, rest);
}

// Petals: fine veins run along them, their thin rim is paler and lets light through, they shine like satin and each
// flower has a shade of its own. t is the place on the texture in texels.
void petals(inout vec3 color, inout vec3 normal, inout vec4 data, vec3 rest, vec3 inside, vec2 t, float rim, float wide) {
    const float power = lushStrength;
    float fade = linearStep(0.10, 0.03, wide);
    float vein = valueNoise(vec2(t.x * 3.3 + 1.5 * valueNoise(t * 0.7), t.y * 0.8));
    color *= 1.0 + 0.55 * power * fade * (vein - 0.5);
    // Darker toward the heart, pale at the thin edge
    color *= 1.0 + power * (0.28 * rim - 0.07);
    vec3 own = random3(ivec2(floor((rest - inside).xz)) + 37);
    color *= 1.0 + (own - 0.5) * (0.40 * power);
    // Each petal is cupped a little and catches the light in its own way
    vec3 cup = random3(ivec2(floor(t * 0.75))) - 0.5;
    normal = normalize(normal + cup * (1.0 * power * fade));
    data.r = mix(data.r, 0.34 + 0.12 * vein, power);
    thinner(data, 0.60 * power);
}

// grow turns the height inside of the block into the height of the whole plant from 0 at the ground to 1 at the tip,
// its z is 1 for plants that bloom
void lushPlant(inout vec3 color, inout vec3 normal, inout float occlusion, inout vec4 data, vec3 inside, vec3 rest,
        vec3 grow, vec2 t, float rim, float wide) {
    const float power = lushStrength;
    float height = saturate((inside.y + 0.5) * grow.y + grow.x);
    if (grow.y > 0.0) {
        // The blades at the feet shade each other
        occlusion *= mix(1.0, mix(0.34, 1.06, smoothstep(0.0, 0.75, height)), power);
    }
    // Each plant has its own shade, between juicy and nearly dry
    vec3 dice = random3(ivec2(floor((rest - inside).xz)));
    float green = smoothstep(0.0, 0.06, color.g - max(color.r, color.b));
    vec3 hue = mix(vec3(0.89, 0.99, 0.95), vec3(1.14, 1.05, 0.76), dice.x * dice.x);
    color *= mix(vec3(1.0), hue * (0.90 + 0.18 * dice.y), green * power);
    thinner(data, smoothstep(0.35, 1.0, height) * 0.6 * power);
    // Whatever is not green on a blooming plant is the flower itself
    if (grow.z > 0.5 && green < 0.5) {
        petals(color, normal, data, rest, inside, t, rim, wide);
    }
    morningDew(data, rest);
}

// The lawn is never one green, broad patches of it are fresher or drier
void lushGrass(inout vec3 color, inout vec4 data, vec3 rest) {
    const float power = lushStrength;
    float broad = smoothstep(0.30, 0.72, valueNoise(rest.xz * 0.085));
    float small = valueNoise(rest.xz * 0.9 + 21.0);
    vec3 hue = mix(vec3(0.91, 0.97, 0.96), vec3(1.07, 1.025, 0.88), broad) * (0.94 + 0.11 * small);
    color *= mix(vec3(1.0), hue, power);
    morningDew(data, rest);
}

#endif
