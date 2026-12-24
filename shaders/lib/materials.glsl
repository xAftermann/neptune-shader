// Neptune Shader
// woldan wno91x xafterman xaeonn
// Copyright 2026. All rights reserved.

// What blocks, items and mobs are made of. Works without a resource pack, LabPBR textures replace the automatic values.
// Needs common, packing, color, pbr and lighting. The rules are looked up once per vertex.

//////////////////// Kind of material ////////////////////

// Number for colortex2
// The first lines of the lists send most blocks away early
int materialOf(int id) {
    if (id < 100 || id >= 400) {
        // Stone, soil, wood and everything without a number
        return id == 519 || id == 521 || id == 529 || id == 551 ? SOFT : id == 600 ? UNLIT : SOLID;
    }
    switch (id) {
        case 100: case 101: case 102: case 103: case 104: case 106: case 107: case 108: case 109: case 110: case 111:
        case 112: case 113: case 114: case 115: case 116: case 130: case 131: case 132: case 151: case 152: return PLANT;
        case 105: case 150: return LEAVES;
        case 200: case 209: return WATER;
        case 201: case 207: case 250: return STAINED_GLASS;
        case 202: return TINTED_GLASS;
        case 203: return ICE;
        case 204: return SLIME;
        case 205: return HONEY;
        case 206: return NETHER_PORTAL;
        case 350: return LAVA;
        case 121: case 122: case 123: return GLOWING;
        default: return id >= 300 && id < 400 ? GLOWING : SOLID;
    }
    return SOLID;
}


//////////////////// Glow ////////////////////

// Which part of a texture glows: strength, start and end of the range, kind of value
const float BY_PEAK = 0.0;    // strongest channel
const float BY_COLOR = 1.0;   // distance to gray
const float BY_LIGHT = 2.0;   // brightness for the eye
const float BY_COLD = 3.0;    // more green or blue than red
const float BY_WARM = 4.0;    // more red than green

#ifdef FAIR_PLAY
const float oreGlow = 0.0;
#elif GLOWING_ORES == 2
const float oreGlow = 3.0;
#else
const float oreGlow = float(GLOWING_ORES);
#endif

vec4 glowRule(int id) {
    if (id < 121 || (id > 132 && id < 300) || id > 450) {
        return vec4(0.0);
    }
    switch (id) {
#ifdef LIVING_FIRE
        // Only the embers between the logs, the flames get their glow from flame.glsl
        case 307: return vec4(0.90, 0.50, 0.80, BY_COLOR);
        case 313: return vec4(0.90, 0.25, 0.60, BY_COLD);
#else
        case 307: return vec4(1.00, 0.60, 0.85, BY_PEAK);                         // campfire
        case 313: return vec4(1.00, 0.55, 0.85, BY_LIGHT);                        // soul campfire
#endif
        case 300: case 302: return vec4(1.00, 0.60, 0.85, BY_PEAK);               // torch, fire
        case 121: case 301: return vec4(0.90, 0.50, 0.80, BY_PEAK);               // lantern
        case 303: return vec4(0.22, 0.20, 1.00, BY_LIGHT);                        // candle
        case 304: return vec4(0.90, 0.35, 0.60, BY_COLOR);                        // furnace
        case 305: return vec4(0.95, 0.70, 0.88, BY_LIGHT);                        // jack o'lantern
        case 306: return vec4(0.80, 0.40, 0.90, BY_LIGHT);                        // blaze rod
        case 310: case 312: return vec4(1.00, 0.55, 0.85, BY_LIGHT);              // soul fire
        case 122: case 311: return vec4(0.90, 0.25, 0.60, BY_COLD);               // soul lantern
        case 320: return vec4(1.00, 0.62, 0.88, BY_LIGHT);                        // copper torch
        case 123: case 321: return vec4(0.90, 0.66, 0.88, BY_LIGHT);              // copper lantern
        case 330: case 337: return vec4(0.80, 0.25, 0.85, BY_LIGHT);              // glowstone
        case 331: return vec4(0.80, 0.30, 0.85, BY_LIGHT);                        // shroomlight
        case 332: return vec4(0.85, 0.35, 0.80, BY_LIGHT);                        // redstone lamp
        case 333: return vec4(0.90, 0.60, 0.85, BY_LIGHT);                        // copper bulbs
        case 334: return vec4(0.75, 0.58, 0.82, BY_LIGHT);
        case 335: return vec4(0.58, 0.58, 0.80, BY_LIGHT);
        case 336: return vec4(0.42, 0.58, 0.80, BY_LIGHT);
        case 340: return vec4(0.70, 0.45, 0.95, BY_LIGHT);                        // sea lantern
        case 341: return vec4(0.80, 0.30, 0.80, BY_LIGHT);                        // conduit
        case 342: return vec4(0.90, 0.60, 0.92, BY_LIGHT);                        // beacon
        case 343: return vec4(0.50, 0.50, 0.85, BY_LIGHT);                        // sea pickle
        case 344: case 345: return vec4(0.35, 0.35, 0.75, BY_LIGHT);              // glow lichen, glow ink
        case 350: case 351: return vec4(1.00, 0.35, 0.65, BY_COLOR);              // lava
        case 352: case 353: return vec4(0.85, 0.30, 0.62, BY_LIGHT);              // magma
        case 360: return vec4(0.90, 0.50, 0.80, BY_COLOR);                        // redstone torch
        case 361: return vec4(0.75, 0.30, 0.65, BY_COLOR);                        // lit redstone ore
        case 362: return vec4(0.45, 0.45, 1.00, BY_PEAK);                         // redstone wire
        case 363: return vec4(0.80, 0.50, 0.80, BY_COLOR);                        // powered devices
        case 364: case 365: return vec4(0.12, 0.40, 0.90, BY_COLOR);              // redstone block and dust
        case 370: return vec4(0.32, 0.40, 0.95, BY_LIGHT);                        // amethyst
        case 371: return vec4(0.80, 0.35, 0.70, BY_COLOR);                        // crying obsidian
        case 372: return vec4(0.85, 0.40, 0.75, BY_COLOR);                        // respawn anchor
        case 373: return vec4(1.00, 0.68, 0.92, BY_LIGHT);                        // end rod
        case 374: return vec4(0.45, 0.20, 0.50, BY_COLD);                         // enchanting table
        case 375: return vec4(0.50, 0.12, 0.35, BY_COLD);                         // ender chest
        case 376: return vec4(0.40, 0.60, 0.90, BY_LIGHT);                        // chorus flower
        case 377: return vec4(0.40, 0.08, 0.20, BY_COLOR);                        // dragon egg
        case 378: return vec4(0.50, 0.10, 0.30, BY_COLD);                         // eye of ender in its frame
        case 379: return vec4(0.55, 0.55, 0.95, BY_LIGHT);                        // nether star
        case 381: return vec4(1.00, 0.22, 0.55, BY_COLD);                         // triggered sculk sensor
        case 380: case 384: return vec4(0.80, 0.30, 0.60, BY_COLD);               // sculk, catalyst
        case 382: case 383: case 385: return vec4(0.55, 0.30, 0.60, BY_COLD);     // silent sensor, shrieker
        case 390: case 391: case 392: return vec4(0.65, 0.45, 0.92, BY_LIGHT);    // froglights
        case 393: case 395: return vec4(0.90, 0.45, 0.75, BY_COLOR);              // trial spawner, vault
        case 394: case 396: return vec4(0.90, 0.20, 0.50, BY_COLD);               // the same, ominous
        case 397: return vec4(0.90, 0.25, 0.45, BY_WARM);                         // creaking heart
        case 398: return vec4(0.45, 0.50, 0.80, BY_COLOR);                        // brewing stand
        case 399: return vec4(0.50, 0.30, 0.60, BY_COLD);                         // experience bottle
        case 130: return vec4(0.85, 0.15, 0.35, BY_WARM);                         // glow berries
        case 131: return vec4(0.75, 0.20, 0.45, BY_WARM);                         // open eyeblossom
        case 132: return vec4(0.90, 0.70, 0.90, BY_LIGHT);                        // firefly bush
        // Ores carry a minus, they get no lamp color. Without glow the range still marks the polished part.
        case 401: return vec4(-0.06 * oreGlow, 0.12, 0.30, BY_COLOR);             // iron
        case 402: return vec4(-0.08 * oreGlow, 0.22, 0.42, BY_COLOR);             // copper
        case 403: return vec4(-0.10 * oreGlow, 0.35, 0.60, BY_COLOR);             // gold
        case 404: return vec4(-0.16 * oreGlow, 0.35, 0.65, BY_COLOR);             // redstone
        case 405: case 406: return vec4(-0.13 * oreGlow, 0.30, 0.60, BY_COLOR);   // emerald, lapis
        case 407: return vec4(-0.12 * oreGlow, 0.15, 0.40, BY_COLD);              // diamond
        case 408: return vec4(-0.05 * oreGlow, 0.62, 0.85, BY_LIGHT);             // quartz
        case 409: return vec4(-0.10 * oreGlow, 0.14, 0.30, BY_WARM);              // ancient debris
        case 410: return vec4(-0.10 * oreGlow, 0.30, 0.55, BY_COLOR);             // gilded blackstone
        case 450: return vec4(-0.08 * oreGlow, 0.30, 0.55, BY_COLOR);             // other mods
        default: return vec4(0.0);
    }
    return vec4(0.0);
}

// Numbers of entity.properties
vec4 glowRuleEntity(int id) {
    switch (id) {
        case 802: case 812: case 825: return vec4(1.00, 0.00, 0.30, BY_PEAK);     // flames, crystal beam, lightning
        case 811: return vec4(1.00, 0.16, 0.45, BY_COLOR);                        // end crystal
        case 813: case 822: return vec4(1.00, 0.20, 0.70, BY_PEAK);               // fireballs
        case 814: return vec4(0.55, 0.30, 0.80, BY_LIGHT);                        // shulker bullet
        case 815: return vec4(0.40, 0.10, 0.35, BY_COLD);                         // eye of ender, pearl
        case 820: return vec4(0.90, 0.35, 0.85, BY_LIGHT);                        // blaze
        case 821: return vec4(0.80, 0.35, 0.70, BY_COLOR);                        // magma cube
        case 823: return vec4(0.30, 0.40, 0.90, BY_COLOR);                        // firework rocket
        case 826: return vec4(0.40, 0.15, 0.45, BY_COLD);                         // wither
        case 827: return vec4(0.35, 0.08, 0.40, BY_COLD);                         // allay, vex
        case 828: return vec4(0.50, 0.06, 0.35, BY_COLD);                         // breeze
        case 829: return vec4(0.90, 0.30, 0.80, BY_LIGHT);                        // experience
        case 830: return vec4(0.55, 0.40, 0.70, BY_COLOR);                        // spectral arrow
        case 831: return vec4(0.55, 0.10, 0.50, BY_COLD);                         // glow squid
        case 832: return vec4(0.20, 0.50, 0.90, BY_LIGHT);                        // glow item frame
        case 833: return vec4(0.35, 0.70, 0.90, BY_LIGHT);                        // guardian eye, spikes and beam
#ifndef FAIR_PLAY
        case 836: return vec4(0.45, 0.66, 0.85, BY_LIGHT);                        // drowned eyes
#endif
        case 834: return vec4(0.80, 0.25, 0.50, BY_COLD);                         // warden
        case 835: return vec4(1.00, 0.25, 0.50, BY_WARM);                         // creaking
        default: return vec4(0.0);
    }
    return vec4(0.0);
}

// 1 where the texture glows, color is sRGB
float glowMask(vec4 rule, vec3 color) {
    if (rule.z <= 0.0) {
        return 0.0;
    }
    float value = highest(color);
    if (rule.w == BY_COLOR) {
        value -= lowest(color);
    } else if (rule.w == BY_LIGHT) {
        value = luminance(color);
    } else if (rule.w == BY_COLD) {
        value = max(color.g, color.b) - color.r;
    } else if (rule.w == BY_WARM) {
        value = color.r - color.g;
    }
    return smoothstep(rule.y, rule.z, value);
}


//////////////////// Finish ////////////////////

// Automatic LabPBR values: smoothness of dark and of bright texels, reflection, third channel of the specular texture.
// porous and soft build that channel: water gets into the first kind, light shines through the second.
vec4 porous(float dark, float bright, float f0, float share) {
    return vec4(dark, bright, f0, share * 64.0 / 255.0);
}

vec4 soft(float dark, float bright, float f0, float share) {
    return vec4(dark, bright, f0, (65.0 + share * 190.0) / 255.0);
}

vec4 metal(float dark, float bright, float code) {
    return vec4(dark, bright, code / 255.0, 0.0);
}

// Every vertex of the world comes through here, so the list is split up: plants and what hangs, then glass, lamps and
// ores, then stone, wood, soil and metal
vec4 finishOf(int id) {
    if (id >= 100 && id < 200) {
        switch (id) {
            case 100: case 101: case 102: case 103: case 104: case 130: case 131: case 132: case 151: case 152:
                return soft(0.20, 0.38, 0.030, 0.78);                                 // plants
            case 105: case 106: case 107: case 108: case 150: return soft(0.25, 0.45, 0.035, 0.70);
            case 109: case 110: case 111: case 112: case 115: return soft(0.40, 0.60, 0.035, 0.60);
            case 113: case 114: case 116: return soft(0.20, 0.40, 0.030, 0.45);
            case 121: case 122: return porous(0.46, 0.64, 0.180, 0.0);                // lanterns
            case 120: return metal(0.62, 0.84, 230.0);                                // iron
            case 123: return metal(0.58, 0.82, 234.0);                                // copper
            default: break;
        }
    } else if (id >= 200 && id < 500) {
        switch (id) {
            case 203: return soft(0.78, 0.93, 0.020, 0.45);                           // ice
            case 204: case 205: return soft(0.72, 0.88, 0.040, 0.70);                 // slime, honey
            case 201: case 202: case 207: case 250: return porous(0.92, 0.95, 0.043, 0.0);
            case 371: case 372: case 374: case 375: case 377: return porous(0.70, 0.90, 0.050, 0.0);
            case 330: case 331: case 337: case 390: case 391: case 392: return soft(0.40, 0.55, 0.045, 0.50);
            case 332: case 340: case 341: case 342: return porous(0.70, 0.88, 0.045, 0.0);
            case 370: return soft(0.72, 0.90, 0.045, 0.55);                           // amethyst cluster
            case 301: case 311: return porous(0.46, 0.64, 0.180, 0.0);                // lanterns
            case 321: case 333: return metal(0.58, 0.82, 234.0);                      // copper
            case 334: return metal(0.48, 0.68, 234.0);
            case 335: return porous(0.34, 0.54, 0.080, 0.20);
            case 336: return porous(0.24, 0.42, 0.050, 0.40);                         // only the patina is left
            case 400: case 401: case 402: case 403: case 404: case 405: case 406: case 407: case 408: case 361: case 450:
                return porous(0.12, 0.34, 0.040, 0.35);                               // ores
            case 409: case 410: return porous(0.25, 0.55, 0.050, 0.15);
            default: break;
        }
    } else if (id >= 500) {
        switch (id) {
            case 520: return soft(0.78, 0.93, 0.020, 0.45);                           // ice
            case 504: case 527: return metal(0.62, 0.84, 230.0);                      // iron
            case 505: return metal(0.70, 0.92, 231.0);                                // gold
            case 506: return metal(0.58, 0.82, 234.0);                                // copper
            case 507: return metal(0.48, 0.68, 234.0);
            case 508: return porous(0.34, 0.54, 0.080, 0.20);
            case 509: return porous(0.24, 0.42, 0.050, 0.40);                         // only the patina is left
            case 500: return porous(0.46, 0.68, 0.045, 0.12);                         // polished stone
            case 501: return porous(0.50, 0.74, 0.045, 0.06);                         // quartz
            case 502: return porous(0.74, 0.88, 0.050, 0.0);                          // glazed terracotta
            case 503: return porous(0.30, 0.42, 0.040, 0.22);                         // concrete
            case 510: return porous(0.58, 0.80, 0.220, 0.0);                          // netherite
            case 511: case 530: return porous(0.86, 0.95, 0.170, 0.0);                // cut gems
            case 512: return porous(0.50, 0.74, 0.050, 0.05);                         // dull gems
            case 513: return soft(0.66, 0.88, 0.045, 0.35);                           // amethyst
            case 514: return porous(0.58, 0.90, 0.028, 0.0);                          // obsidian
            case 515: case 550: return porous(0.20, 0.40, 0.040, 0.35);               // wood
            case 517: case 553: return porous(0.05, 0.18, 0.030, 0.85);               // soil
            case 518: case 552: return porous(0.10, 0.28, 0.040, 1.0);                // sand
            case 519: return soft(0.30, 0.52, 0.020, 0.62);                           // snow
            case 521: case 551: return soft(0.04, 0.12, 0.030, 0.18);                 // cloth
            case 522: return porous(0.20, 0.42, 0.045, 0.30);                         // end stone
            case 523: return porous(0.44, 0.64, 0.045, 0.10);                         // purpur
            case 524: return porous(0.52, 0.78, 0.045, 0.15);                         // prismarine
            case 525: return porous(0.46, 0.62, 0.045, 0.05);                         // shulker box
            case 526: return porous(0.25, 0.68, 0.300, 0.10);                         // raw metal
            case 528: return porous(0.50, 0.74, 0.030, 0.60);                         // always damp
            case 529: return soft(0.34, 0.54, 0.040, 0.30);                           // waxy
            default: break;
        }
    }
    return porous(0.12, 0.32, 0.040, 0.40);
}

vec4 finishOfEntity(int id) {
    switch (id) {
        case 803: return soft(0.20, 0.38, 0.030, 0.16);                           // player
#if CREATURE_DETAIL > 0
        case 870: case 871: case 872: case 873: case 874: case 875: case 876: case 877: case 878: case 879: case 880:
        case 860: return soft(0.18, 0.36, 0.030, 0.14);                           // fur
        case 861: return soft(0.06, 0.14, 0.030, 0.24);                           // wool
        case 862: case 883: return soft(0.24, 0.46, 0.030, 0.20);                           // feathers
        case 863: case 881: case 882: return soft(0.30, 0.50, 0.030, 0.22);                           // bare skin
        case 836: case 864: return soft(0.14, 0.42, 0.030, 0.10);                 // rotting
        case 865: return soft(0.30, 0.52, 0.040, 0.08);                           // bone
        case 866: return soft(0.52, 0.74, 0.050, 0.06);                           // chitin
        case 867: return soft(0.22, 0.40, 0.030, 0.30);                           // moss
        case 868: return porous(0.44, 0.66, 0.045, 0.0);                          // enderman
        case 869: return soft(0.40, 0.62, 0.045, 0.72);                           // wings of insects
#endif
        case 810: return porous(0.30, 0.58, 0.045, 0.0);                          // ender dragon
        case 811: return porous(0.80, 0.94, 0.060, 0.0);                          // end crystal
        case 840: return porous(0.62, 0.82, 0.030, 0.0);                          // wet skin
        case 841: return soft(0.66, 0.85, 0.040, 0.60);                           // jelly
        case 842: return soft(0.30, 0.52, 0.020, 0.60);                           // snow
        case 843: return porous(0.38, 0.60, 0.120, 0.05);                         // iron golem
        case 844: return metal(0.50, 0.74, 234.0);                                // copper golem
        case 845: return metal(0.46, 0.66, 230.0);                                // minecart
        case 850: return porous(0.22, 0.42, 0.040, 0.30);                         // boat
        default: return porous(0.14, 0.30, 0.030, 0.0);
    }
    return vec4(0.0);
}

// Pure metal has no color of its own and only lives from what it mirrors. Small things like tools, armor and mobs
// would look black in front of a dark wall, they get strong reflections on top of their normal color instead.
vec4 coated(vec4 finish) {
    return finish.z * 255.0 > 229.5 ? vec4(finish.xy * 0.92, 0.30, 0.0) : finish;
}

// Wooden handles of metal tools are dark and brown
bool isHandle(vec3 color) {
    return color.r - color.b > 0.10 && luminance(color) < 0.36;
}


#ifdef FRAGMENT

//////////////////// Textures ////////////////////

// Programs with these textures call the functions below. The specular texture is empty without a resource pack.

// Alpha of 255 means that the pack says nothing about glow, so the automatic glow stays.
// color is the sRGB color of the texel, pack its specular texture.
vec4 materialData(vec4 finish, vec4 rule, vec3 color, vec4 pack) {
    float mask = glowMask(rule, color);
    vec4 data = vec4(0.0, 0.0, 0.0, abs(rule.x) * mask * 0.99607843);
    // Light through leaves and snow does not depend on the option
    data.b = finish.b * 255.0 < 229.5 && finish.a * 255.0 > 64.5 ? finish.a : 0.0;
#ifdef AUTO_PBR
    float smoothness = mix(finish.x, finish.y, smoothstep(0.1, 0.9, luminance(color)));
    // Ore sparkles in the dull stone around it
    smoothness = rule.x < 0.2 ? mix(smoothness, 0.74, mask) : smoothness;
    data.r = min(smoothness * AUTO_PBR_STRENGTH, 0.95);
    data.gb = finish.ba;
#endif
#ifdef LABPBR
#ifdef MC_SPECULAR_MAP
    if (highest(pack.rgb) > 0.0) {
        data.rgb = pack.rgb;
        data.a = pack.a < 0.998 ? pack.a : data.a;
    }
#endif
#endif
    return data;
}

// Lamps get a part of their light color, otherwise a torch and a soul torch would look equally white.
// Works on sRGB colors, hue is linear.
vec3 tintGlow(vec3 color, vec3 hue, float emission) {
    return mix(color, highest(color) * toGamma(hue), 0.5 * emission);
}

// Direction and occlusion from the normal texture of a pack, x and y follow the texture coordinates
vec4 packNormal(vec4 texel) {
    vec2 side = texel.xy * 2.0 - 1.0;
    side = max(abs(side) - 0.006, 0.0) * sign(side) * NORMAL_STRENGTH;
    vec3 normal = normalize(vec3(side, sqrt(max(1.0 - dot(side, side), 0.01))));
    return vec4(normal, texel.z);
}

// Bright texels stand out a little. tile is the middle and half of the size of the texture in the atlas,
// the lookups stay inside of it.
vec3 reliefNormal(sampler2D image, vec2 spot, vec4 tile, float fade) {
    vec2 texel = 1.0 / vec2(textureSize(image, 0));
    vec2 low = tile.xy - max(tile.zw - 0.5 * texel, 0.0);
    vec2 high = tile.xy + max(tile.zw - 0.5 * texel, 0.0);
    float left = luminance(textureLod(image, clamp(spot - vec2(texel.x, 0.0), low, high), 0.0).rgb);
    float right = luminance(textureLod(image, clamp(spot + vec2(texel.x, 0.0), low, high), 0.0).rgb);
    float above = luminance(textureLod(image, clamp(spot - vec2(0.0, texel.y), low, high), 0.0).rgb);
    float below = luminance(textureLod(image, clamp(spot + vec2(0.0, texel.y), low, high), 0.0).rgb);
    vec2 slope = vec2(left - right, above - below) * (1.6 * AUTO_NORMAL_STRENGTH * fade);
    // Hard borders inside of a texture are paint and not a cliff
    slope /= 1.0 + 1.5 * length(slope);
    return normalize(vec3(slope, 1.0));
}

// Tangent space to scene space. w of the tangent tells on which side the third axis lies.
mat3 surfaceFrame(vec3 normal, vec4 tangent) {
    vec3 side = tangent.xyz - normal * dot(tangent.xyz, normal);
    side = dot(side, side) > 1e-4 ? normalize(side) : frameAround(normal)[0];
    return mat3(side, cross(side, normal) * (tangent.w < 0.0 ? -1.0 : 1.0), normal);
}

#endif
