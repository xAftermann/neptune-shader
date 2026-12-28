// Neptune Shader
// woldan wno91x xafterman xaeonn
// Copyright 2026. All rights reserved.

// Mobs, dropped items, chests, signs and the hand.
// One of ENTITIES, BLOCK or HELD is set. SEETHROUGH marks the programs for see-through layers,
// FORWARD the ones that are drawn after the solid blocks and have to light themselves.

#if defined SEETHROUGH && (defined HELD || (defined IS_IRIS && MC_VERSION >= 11800))
#define FORWARD
#endif

#include "/lib/common.glsl"
#include "/lib/noise.glsl"
#include "/lib/carry.glsl"
#include "/lib/traits.glsl"
#ifndef GEOMETRY
#include "/lib/packing.glsl"
#include "/lib/color.glsl"
#include "/lib/pbr.glsl"
#include "/lib/shadows.glsl"
#include "/lib/lighting.glsl"
#include "/lib/volumetricclouds.glsl"
#include "/lib/netheratmosphere.glsl"
#include "/lib/water.glsl"
#include "/lib/materials.glsl"
#endif
#include "/lib/creatures.glsl"
#include "/lib/fur.glsl"
#if defined FORWARD && !defined GEOMETRY
#include "/lib/forward.glsl"
#endif

#ifdef VERTEX

uniform int entityId;
uniform int blockEntityId;
#ifdef IS_IRIS
uniform int currentRenderedItemId;
#endif
#ifdef ENTITIES
uniform vec4 entityColor;
#endif
#ifndef BLOCK
uniform sampler2D gtexture;
#endif

// Glint and eyes are drawn again at exactly the same depth
invariant gl_Position;

in vec2 mc_midTexCoord;
in vec4 at_tangent;

out Body {
#include "/lib/body.glsl"
};

#ifndef BLOCK
bool oneOf(float size, vec3 sizes) {
    return lowest(abs(vec3(size) - sizes)) < 0.05;
}

// Whether this face shows the skin of a player. Mods draw plates and glasses with the same programs and give them no number.
// Skins are small, and on larger ones every face still lies on the grid of 64 x 64: 8, 4 or 3 wide and 8, 12 or 4 high.
bool isSkin(vec2 middle, vec2 reach) {
    if (textureSize(gtexture, 0).x <= 128) {
        return true;
    }
    vec2 corner = (middle - reach) * 64.0;
    return oneOf(reach.x * 128.0, vec3(8.0, 4.0, 3.0)) && oneOf(reach.y * 128.0, vec3(8.0, 12.0, 4.0)) && highest(abs(corner - round(corner)).xyy) < 0.05;
}
#endif

void main() {
    vec2 uv = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
    vec2 levels = gl_MultiTexCoord1.xy;
    int one = 0;
#if CREATURE_DETAIL > 0 && !defined BLOCK
    // The light levels come in steps of 16, NeptuneAudio writes the number of an animal in between
    vec2 spare = mod(floor(levels + 0.5), 16.0);
    if (spare.y >= 8.0 && spare.y < 12.0) {
        one = 1 + int(spare.x) + 16 * int(spare.y - 8.0);
        levels -= spare;
    }
#endif
    place = vec4(uv, cleanLight((gl_TextureMatrix[1] * vec4(levels, 0.0, 1.0)).xy));
    tint = gl_Color;
    tile = vec4(mc_midTexCoord, abs(uv - mc_midTexCoord));

    vec3 view = (gl_ModelViewMatrix * gl_Vertex).xyz;
    scene = viewToScene(view);
    gl_Position = gl_ProjectionMatrix * vec4(view, 1.0);

    mat3 turn = mat3(gbufferModelViewInverse);
    flatNormal = turn * (gl_NormalMatrix * gl_Normal);
    flatTangent = vec4(turn * (gl_NormalMatrix * at_tangent.xyz), at_tangent.w);

    vec4 finish;
    vec4 glowing;
    vec3 lamp;
    int material;
    int item = 0;
#ifdef IS_IRIS
    item = max(currentRenderedItemId, 0);
#endif
#if defined HELD
    if (item == 0) {
        // Without help from the loader the side of the screen tells the two hands apart
        item = max(view.x >= 0.0 ? heldItemId : heldItemId2, 0);
    }
    bool arm = item == 0 && isSkin(tile.xy, tile.zw);
    material = HAND;
    finish = arm ? finishOfEntity(803) : finishOf(item);
    glowing = glowRule(item);
    lamp = lampHue(item);
#elif defined BLOCK
    material = materialOf(max(blockEntityId, 0));
    material = material >= WATER ? SOLID : material;
    finish = finishOf(blockEntityId);
    glowing = glowRule(blockEntityId);
    lamp = lampHue(blockEntityId);
#else
    // A plate in the hand of a player is no part of the body
    int body = entityId == 803 && item == 0 && !isSkin(tile.xy, tile.zw) ? 0 : entityId;
    material = entityId == 800 ? UNLIT : ENTITY;
    finish = item > 0 ? finishOf(item) : finishOfEntity(body);
    glowing = item > 0 ? glowRule(item) : glowRuleEntity(entityId);
    lamp = item > 0 ? lampHue(item) : vec3(1.0);
#endif

    finish = coated(finish);
    int kind = 0;
    int mob = 0;
    vec4 flash = vec4(0.0);
    coat = vec2(0.0);
#ifdef ENTITIES
    mob = body;
    flash = entityColor;
    // The game adds the sparks of a charged creeper or a young wither on top, with a grey tint and a sliding texture.
    // Written over the body they would be black.
    if ((entityId == 867 || entityId == 826) && highest(abs(gl_Color.rgb - 0.502)) < 0.01) {
        material = UNLIT;
        mob = 867;
        tint.rgb = vec3(1.0);
    }
#endif
#if CREATURE_DETAIL > 0 && !defined BLOCK
#ifdef HELD
    // The bare arm of the player
    kind = arm ? KIND_SKIN : KIND_NONE;
#else
    kind = item > 0 || material == UNLIT ? KIND_NONE : creatureKind(body);
    material = kindMaterial(kind, material);
#endif
#endif
    traits = packTraits(finish, glowing, lamp, vec3(0.0), material, 0);
    names = packNames(item, kind, mob, one, flash);
    vec2 jitter = taaOffset();
#if defined FORWARD && defined ENTITIES
    // Names and holograms stand still on the screen, a smaller picture needs the jitter to make them sharp
#ifndef UPSCALE
    jitter = material == UNLIT ? vec2(0.0) : jitter;
#endif
#endif
    gl_Position.xy += jitter * gl_Position.w;
    gl_Position = toCorner(gl_Position);
#ifdef FORWARD
    prepareForward();
#endif
}

#elif defined GEOMETRY

// Without any fur the triangle just passes through
invariant gl_Position;

uniform sampler2D gtexture;

in Body {
#include "/lib/body.glsl"
} from[];

out Body {
#include "/lib/body.glsl"
};

void corner(int i, vec3 way, float height, float share) {
    place = from[i].place;
    tint = from[i].tint;
    scene = from[i].scene + way;
    flatNormal = from[i].flatNormal;
    flatTangent = from[i].flatTangent;
    tile = from[i].tile;
    traits = from[i].traits;
    names = from[i].names;
    coat = vec2(height, share);
    carry(i);
    gl_Position = gl_in[i].gl_Position;
    if (height > 0.0) {
        gl_Position += toCorner(gbufferProjection * vec4(mat3(gbufferModelView) * way, 0.0));
    }
    EmitVertex();
}

void main() {
    float share = 0.0;
#if CREATURE_DETAIL > 0 && FUR_LAYERS > 0
    int item, kind, mob, one;
    vec4 flash;
    unpackNames(from[0].names, item, kind, mob, one, flash);
    float hair = kind == KIND_FUR || kind == KIND_WOOL ? coatLength(mob, kind) : 0.0;

    // Two sides of the triangle are sides of the face, the right angle lies between them
    vec3 a = from[1].scene - from[0].scene;
    vec3 b = from[2].scene - from[1].scene;
    vec3 c = from[0].scene - from[2].scene;
    vec3 around = cross(a, b);
    int right = abs(dot(a, c)) < abs(dot(a, b)) ? 0 : 1;
    right = abs(dot(b, c)) < min(abs(dot(a, c)), abs(dot(a, b))) ? 2 : right;
    int next = (right + 1) % 3;
    int last = (right + 2) % 3;
    // The middle of the whole face, so both of its triangles decide the same
    vec3 middle = 0.5 * (from[next].scene + from[last].scene);
    float away = length(middle);
    share = hair > 0.0 ? linearStep(furAway, 0.55 * furAway, away) : 0.0;
    share = dot(around, around) > 1e-12 ? share : 0.0;
    int level = FUR_LAYERS - gl_InvocationID;
    if (level > 0) {
        vec3 n = from[0].flatNormal;
        n = dot(n, n) > 0.01 ? normalize(n) : normalize(around);
        float facing = dot(n, middle) / max(away, 0.01);
        if (share <= 0.0 || facing > 0.35) {
            return;
        }
        vec3 u = normalize(from[next].scene - from[right].scene);
        vec3 w = normalize(from[last].scene - from[right].scene);
        // Size of one pixel of the model, young animals are smaller
        vec2 size = vec2(textureSize(gtexture, 0));
        vec2 first = (from[1].place.xy - from[0].place.xy) * size;
        vec2 second = (from[2].place.xy - from[1].place.xy) * size;
        float area = abs(first.x * second.y - first.y * second.x);
        float pixel = sqrt(length(around) / max(area, 1e-4)) * max(floor(size.x / pictureWidth(mob) + 0.5), 1.0);
        float reach = hair * min(pixel, 0.12) * mix(0.75, 1.35, one > 0 ? random(ivec2(one, 311)) : 0.42);
        // Fewer copies where nobody can count them. A short coat needs as many as a long one: hairs lie along the body,
        // and with too few copies they fall apart into dots. No hair reaches the full height, so nothing is drawn there.
        float count = ceil(mix(min(4.0, float(FUR_LAYERS)), float(FUR_LAYERS), linearStep(11.0, 3.0, away)));
        if (float(level) >= count) {
            return;
        }
        float height = float(level) / count;
        // It hangs down a little and moves with the air
        float high = reach * share * height;
        vec3 sway = vec3(0.0, -0.30, 0.0);
        sway.xz += 0.22 * sin(vec2(2.1, 1.7) * frameTimeCounter + dot(from[0].scene + cameraPosition, vec3(1.3)));
        vec3 up = n * high + sway * (high * height);
        // The copies of neighboring sides meet at the edges of the box
        vec3 way[3];
        way[right] = up - (u + w) * high;
        way[next] = up + (u - w) * high;
        way[last] = up + (w - u) * high;
        for (int i = 0; i < 3; i++) {
            corner(i, way[i], height, share);
        }
        EndPrimitive();
        return;
    }
#endif
    for (int i = 0; i < 3; i++) {
        corner(i, vec3(0.0), 0.0, share);
    }
    EndPrimitive();
}

#else

#include "/lib/eyes.glsl"
#ifdef BLOCK
#include "/lib/portal.glsl"
#endif

uniform sampler2D gtexture;
uniform sampler2D normals;
uniform sampler2D specular;
uniform float alphaTestRef;

in Body {
#include "/lib/body.glsl"
};

layout(location = 0) out vec4 outFirst;
layout(location = 1) out vec4 outSecond;
#ifndef FORWARD
layout(location = 2) out vec4 outSurface;
layout(location = 3) out vec4 outData;
#endif

void main() {
    stayInside();
    vec2 uv = place.xy;
    vec2 light = place.zw;
    float layer = coat.x;
    float standing = coat.y;
    vec4 finish, glowing, flash;
    vec3 lamp, unused;
    int material, magic, item, kind, mob, one;
    unpackTraits(traits, finish, glowing, lamp, unused, material, magic);
    unpackNames(names, item, kind, mob, one, flash);
    vec3 v = -normalize(scene);
    // Some layers like text come without a normal
    vec3 face = cross(dFdx(scene), dFdy(scene));
    face = dot(flatNormal, flatNormal) > 0.01 ? normalize(flatNormal) : face * inversesqrt(max(dot(face, face), 1e-20));
    bool turned = dot(face, v) < 0.0;
    vec3 front = turned ? -face : face;

#ifdef BLOCK
    if (material == UNLIT) {
        vec3 stars = portalStars(scene, front);
        outFirst = vec4(stars, 1.0);
#ifdef FORWARD
        outSecond = packSurface(front, faceCode(front), light, 1.0, UNLIT);
#else
        outSecond = vec4(0.0, 0.0, 0.0, 1.0);
        outSurface = packSurface(front, faceCode(front), light, 1.0, UNLIT);
        outData = vec4(0.0, 0.0, 0.0, 0.1);
#endif
        return;
    }
#endif

    // A hair takes the color of its root further down
    vec4 color = layer > 0.0 ? vec4(1.0) : texture(gtexture, uv, textureBias);
    float shade = 1.0;
#if CREATURE_DETAIL > 0 && !defined BLOCK
    vec2 size = vec2(textureSize(gtexture, 0));
    float fine = max(floor(size.x / pictureWidth(mob) + 0.5), 1.0);
    vec2 t = uv * size / fine;
    float span = max(length(dFdx(t)), length(dFdy(t)));
    Born born = bornAs(one);
#if FUR_LAYERS > 0
    if (layer > 0.0) {
        vec2 root;
        float tone;
        // Seen at a flat angle the hairs are only squeezed in one direction, they still show
        vec4 slope = vec4(dFdx(t), dFdy(t));
        float squeezed = sqrt(abs(slope.x * slope.w - slope.y * slope.z));
        if (!strandHere(kind, t, layer, born, min(span, 1.25 * squeezed), blueNoise(ivec2(gl_FragCoord.xy), ditherFrame), root, tone)) {
            discard;
        }
        t = root;
        vec2 inner = max(tile.zw - 0.5 / size, 0.0);
        color = textureLod(gtexture, clamp(root * fine / size, tile.xy - inner, tile.xy + inner), 0.0);
        // Dark between the roots, light at the tips
        shade = tone * mix(0.58, 1.12, layer);
    } else {
        shade = mix(1.0, 0.62, standing);
    }
#endif
#endif
    vec3 plain = color.rgb;
    color *= tint;
#ifdef ENTITIES
    // The flat blob below mobs would be a second shadow
    if (mob == 801) {
        discard;
    }
#endif
    if (color.a < max(alphaTestRef, 0.004)) {
        discard;
    }

    vec4 pack = vec4(0.0);
    vec4 bent = vec4(0.0, 0.0, 1.0, 1.0);
#ifdef LABPBR
#ifdef MC_SPECULAR_MAP
    pack = texture(specular, uv, textureBias);
#endif
#ifdef MC_NORMAL_MAP
    bent = packNormal(texture(normals, uv, textureBias));
#endif
#endif
    // Metal tools have wooden handles
    bool handle = item >= 504 && item <= 511 && isHandle(plain);
    vec2 relief = vec2(0.0);
    float gloss = 0.0;
#if CREATURE_DETAIL > 0 && !defined BLOCK
    float wet = 0.0;
    float shine = 0.0;
    if (kind != KIND_NONE) {
        float bare;
        if (layer > 0.0) {
            bare = hairColor(kind, one, born, t, color.rgb);
            // Hair gets shorter toward a bare spot, noses and eyes have none
            if (bare > 0.65 * (1.0 - layer) + 0.02 || luminance(plain) < 0.035) {
                discard;
            }
            relief = (random3(ivec2(floor(t * 4.0)) + 91).xy - 0.5) * 0.9;
        } else {
            bare = creatureSurface(kind, one, born, t, span, 1.0 - 0.7 * standing, color.rgb, relief, gloss);
            relief += roundEdges(uv, tile, size) * (1.0 - standing);
        }
#ifdef LIVING_EYES
        vec3 fur = color.rgb;
        shine = livingEye(gtexture, mob, one, t, fine, tint, length(scene), dot(front, v), light.y, color.rgb, wet);
        // No hair out of an eye
        if (layer > 0.0 && (wet > 0.0 || fur != color.rgb)) {
            discard;
        }
#endif
        shade = wet > 0.0 ? 1.0 : mix(shade, 1.0, saturate(1.4 * bare));
        color.rgb *= shade;
    }
#endif
    vec4 data = materialData(handle ? finishOf(515) : finish, glowing, color.rgb, pack);
    if (item > 0 && data.a > 0.2 && glowing.x > 0.0) {
        color.rgb = tintGlow(color.rgb, lamp, glowMask(glowing, color.rgb));
    }
    data.r = min(data.r + gloss, 0.95);
#if CREATURE_DETAIL > 0 && !defined BLOCK
    data.r = wet > 0.0 ? 0.88 : data.r;
    data.a = max(data.a, shine);
#endif
#ifdef ENTITIES
    // Red when hurt, white before an explosion
    color.rgb = mix(color.rgb, flash.rgb, flash.a);
    data.a = max(data.a, lowest(flash.rgb) * flash.a * 0.25);
#endif

#ifdef SPECTRAL
    // The game draws the colored line of a team itself, the body only gets a faint rim
    data.a = max(data.a, 0.12 * pow5(1.0 - saturate(dot(front, v))));
#endif

    mat3 frame = surfaceFrame(face, flatTangent);
#ifdef AUTO_PBR
    // Hair of its own needs no painted relief
    if (layer <= 0.0 && AUTO_NORMAL_STRENGTH > 0.0 && bent.z > 0.9999 && highest(pack.rgb) <= 0.0 && tile.x > 0.0) {
        vec2 size = vec2(textureSize(gtexture, 0));
        float fade = linearStep(0.9, 0.3, max(length(dFdx(uv) * size), length(dFdy(uv) * size)));
        // Faces are painted, half the relief is enough for mobs
        bent.xyz = reliefNormal(gtexture, uv, tile, 0.5 * fade);
    }
#endif
    bent.xyz = dot(relief, relief) > 0.0 ? normalize(vec3(bent.xy + relief * bent.z, bent.z)) : bent.xyz;
    vec3 normal = frame * bent.xyz;
    normal = turned ? -normal : normal;
    float back = dot(normal, v);
    normal = back < 0.02 ? normalize(normal + v * (0.02 - back)) : normal;

#ifdef FORWARD
    vec3 base = toLinear(color.rgb);
    Material m = readMaterial(data, base);
    Surface s = Surface(normal, front, light, bent.w, isBeing(material) ? material : TRANSLUCENT);
    vec3 world = scene + cameraPosition;
    KeyLight key = frameKey();
    vec2 noise = blueNoise2(ivec2(gl_FragCoord.xy), ditherFrame);
    Shadow shadow = frameShadow(scene, front, key, m.subsurface > 0.0, light.y, noise);
    vec3 lamps = frameLamps(light.x, scene + cameraPosition);
    vec3 result;
    if (material == UNLIT) {
        // Names look the same by day and by night and never bloom
        result = base * (1.5 / clamp(texelFetch(colortex5, ivec2(0), 0).a, 0.02, 100.0));
    } else {
        result = shadeSurface(s, m, v, key, shadow, frameSky(world, normal), lamps, bent.w);
#ifdef HANDHELD_LIGHT
        result += heldLight(s, m, scene, v);
#endif
    }
    result += glowLight(base, m.emission);
    outFirst = vec4(result * color.a, color.a);
#ifdef HELD
    outSecond = packSurface(normal, faceCode(front), light, 1.0, TRANSLUCENT);
#else
    outSecond = packSurface(normal, faceCode(front), light, 1.0, material == UNLIT ? TEXT : ENTITY);
#endif
#else
    outFirst = vec4(material == UNLIT ? toLinear(color.rgb) * (mob == 867 ? 0.6 * glowPower : 1.0) : vec3(0.0), color.a);
    outSecond = color;
    outSurface = packSurface(normal, faceCode(front), light, bent.w, material);
    outData = data;
#endif
}

#endif
