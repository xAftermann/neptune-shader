// Neptune Shader
// woldan wno91x xafterman xaeonn
// Copyright 2026. All rights reserved.

// Animals close their eyes now and then, each at its own time, and at night the eyes of some throw the light of a torch
// back. Needs common, noise, lighting, creatures and fur. Only for the fragment shader of the mobs.
//
// In: number of the mob and of the single animal, the place on its picture in pixels of the model.
// Out: the lid in the color of the fur above the eye, or a wet shining eye.
// INVARIANT: the places hold for every version since 1.14. The young ones of newer versions and pictures of packs with
// other faces are told apart by the eye itself: both pupils look alike and stand out from the white next to them.

#if CREATURE_DETAIL > 0 && defined LIVING_EYES

// Column of the left and of the right eye, first row, row of the lid above
ivec4 eyePlace(int mob) {
    switch (mob) {
        case 861: return ivec4(8, 12, 10, 9);
        case 870: case 871: return ivec4(6, 12, 8, 7);
        case 872: return ivec4(4, 8, 5, 4);
        case 873: return ivec4(6, 13, 14, 13);
        case 874: return ivec4(5, 8, 6, 5);
        case 875: return ivec4(3, 15, 21, 20);
        case 876: return ivec4(37, 55, 58, 57);
        case 877: return ivec4(38, 40, 5, 4);
        case 878: return ivec4(11, 17, 19, 18);
        case 879: return ivec4(8, 12, 10, 9);
        case 880: return ivec4(7, 12, 22, 21);
        case 881: return ivec4(8, 14, 11, 10);
        case 882: return ivec4(9, 13, 14, 12);
        case 883: return ivec4(3, 6, 4, 3);
        default: return ivec4(-1);
    }
    return ivec4(-1);
}

ivec2 eyeSize(int mob) {
    switch (mob) {
        case 870: case 871: case 872: return ivec2(2, 2);
        case 873: case 878: return ivec2(3, 1);
        case 876: case 877: return ivec2(1, 2);
        case 879: case 880: case 883: return ivec2(1, 1);
        default: return ivec2(2, 1);
    }
    return ivec2(2, 1);
}

// Both pupils, and the light spots that tell them from fur
void eyeProof(int mob, out ivec4 dark, out ivec4 pale) {
    switch (mob) {
        case 861: dark = ivec4(8, 10, 13, 10); pale = ivec4(9, 10, 12, 10); break;
        case 870: dark = ivec4(6, 9, 13, 9); pale = ivec4(7, 9, 12, 9); break;
        case 871: dark = ivec4(6, 9, 13, 9); pale = ivec4(6, 7, 13, 7); break;
        case 872: dark = ivec4(5, 6, 8, 6); pale = ivec4(4, 6, 9, 6); break;
        case 873: dark = ivec4(7, 14, 14, 14); pale = ivec4(8, 14, 13, 14); break;
        case 874: dark = ivec4(6, 6, 8, 6); pale = ivec4(5, 6, 9, 6); break;
        case 875: dark = ivec4(4, 21, 15, 21); pale = ivec4(3, 21, 16, 21); break;
        case 876: dark = ivec4(37, 58, 55, 58); pale = ivec4(37, 59, 55, 59); break;
        case 877: dark = ivec4(38, 5, 40, 5); pale = ivec4(39, 5, 39, 5); break;
        case 878: dark = ivec4(12, 19, 18, 19); pale = ivec4(11, 19, 19, 19); break;
        case 879: dark = ivec4(8, 10, 12, 10); pale = ivec4(7, 10, 13, 10); break;
        case 880: dark = ivec4(7, 22, 12, 22); pale = ivec4(6, 22, 13, 22); break;
        case 881: dark = ivec4(8, 11, 15, 11); pale = ivec4(9, 11, 14, 11); break;
        case 882: dark = ivec4(10, 14, 13, 14); pale = ivec4(9, 14, 14, 14); break;
        default: dark = ivec4(3, 4, 6, 4); pale = ivec4(4, 4, 5, 4); break;
    }
}

vec4 modelTexel(sampler2D image, ivec2 spot, float fine) {
    return texelFetch(image, ivec2((vec2(spot) + 0.5) * fine), 0);
}

bool eyeFound(sampler2D image, int mob, float fine) {
    ivec4 dark, pale;
    eyeProof(mob, dark, pale);
    vec4 a = modelTexel(image, dark.xy, fine);
    vec4 b = modelTexel(image, dark.zw, fine);
    float one = luminance(a.rgb);
    float two = luminance(b.rgb);
    float first = abs(luminance(modelTexel(image, pale.xy, fine).rgb) - one);
    float second = abs(luminance(modelTexel(image, pale.zw, fine).rgb) - two);
    return min(a.a, b.a) > 0.5 && abs(one - two) < 0.06 && min(first, second) > 0.12;
}

// 0 open, 1 closed. Every animal has its own pace, some blinks come twice.
float lidDown(int mob, int one) {
    vec3 own = random3(ivec2(one * 31 + mob, 5077));
    float every = 2.8 + 2.6 * own.x;
    float clock = frameTimeCounter / every + own.y * 64.0;
    vec2 dice = random2(ivec2(int(floor(clock)), one * 17 + mob));
    float age = fract(clock) * every - dice.x * (every - 0.7);
    float lid = smoothstep(0.0, 0.07, age) * smoothstep(0.22, 0.12, age);
    if (dice.y > 0.75) {
        age -= 0.30;
        lid = max(lid, smoothstep(0.0, 0.07, age) * smoothstep(0.22, 0.12, age));
    }
    return lid;
}

// Color of the mirror behind the eye, 0 for animals that see badly in the dark
vec3 mirrorHue(int mob) {
    switch (mob) {
        case 874: return vec3(0.42, 1.00, 0.45);
        case 873: return vec3(0.70, 1.00, 0.48);
        case 872: return vec3(0.85, 1.00, 0.32);
        case 861: case 870: case 871: case 876: return vec3(0.45, 0.85, 1.00);
        case 875: return vec3(0.62, 0.86, 1.00);
        case 879: return vec3(1.00, 0.60, 0.35);
        default: return vec3(0.0);
    }
    return vec3(0.0);
}

// The held light shines from next to the eye of the player, that is why he sees it come back
float mirrorPower(float away, float facing, float open) {
#if defined HANDHELD_LIGHT && !defined FAIR_PLAY
    float strength = max(heldLevel(heldItemId, heldBlockLightValue), heldLevel(heldItemId2, heldBlockLightValue2));
    if (strength <= 0.0) {
        return 0.0;
    }
    float reach = lampFalloff(saturate((strength * 1.5 - away) / 22.0));
    float night = 1.0 - smoothstep(0.02, 0.25, sceneDirection(sunPosition).y) * open;
    return smoothstep(0.35, 0.85, facing) * smoothstep(0.0, 0.10, reach) * night;
#else
    return 0.0;
#endif
}

// color is sRGB. Changes the color inside of an eye, returns how much of it glows and makes it wet.
float livingEye(sampler2D image, int mob, int one, vec2 t, float fine, vec4 tint, float away, float facing, float open,
        inout vec3 color, inout float wet) {
    ivec4 place = eyePlace(mob);
    if (place.x < 0 || away > 48.0) {
        return 0.0;
    }
    vec2 size = vec2(eyeSize(mob));
    bool right = t.x >= float(place.y);
    vec2 at = t - vec2(right ? place.y : place.x, place.z);
    if (at != clamp(at, vec2(0.0), size) || !eyeFound(image, mob, fine)) {
        return 0.0;
    }
    float lid = lidDown(mob, one);
    float height = at.y / size.y;
    if (height < lid) {
        vec3 skin = modelTexel(image, ivec2(int(floor(t.x)), place.w), fine).rgb * tint.rgb;
        // The rim with the lashes
        color = skin * mix(0.90, 0.35, smoothstep(0.30, 0.10, (lid - height) * size.y));
        return 0.0;
    }
    wet = 1.0;
    vec3 hue = mirrorHue(mob);
    float glow = highest(hue) > 0.0 ? mirrorPower(away, facing, open) : 0.0;
    color = mix(color, toGamma(hue), 0.85 * glow);
    return 0.20 * glow;
}

#endif
