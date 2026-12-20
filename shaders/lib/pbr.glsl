// Neptune Shader
// woldan wno91x xafterman xaeonn
// Copyright 2026. All rights reserved.

// LabPBR 1.3 materials and how they reflect light. Needs common.glsl.
// Light colors are irradiance divided by PI, a white wall that faces the light returns exactly the light color.

struct Material {
    vec3 albedo;      // color of the scattered light, black for metals
    vec3 f0;          // reflection when looking straight at the surface
    float roughness;  // 1 - smoothness of the texture
    float alpha;      // roughness squared, width of the highlight
    float porosity;
    float subsurface;
    float emission;
};


//////////////////// LabPBR ////////////////////

// From the n and k values of the LabPBR table: ((n - 1)^2 + k^2) / ((n + 1)^2 + k^2)
vec3 metalColor(int code, vec3 albedo) {
    vec3 color;
    switch (code) {
        case 230: color = vec3(0.531, 0.512, 0.496); break; // iron
        case 231: color = vec3(0.944, 0.776, 0.373); break; // gold
        case 232: color = vec3(0.912, 0.914, 0.920); break; // aluminum
        case 233: color = vec3(0.556, 0.555, 0.555); break; // chrome
        case 234: color = vec3(0.926, 0.721, 0.504); break; // copper
        case 235: color = vec3(0.632, 0.626, 0.641); break; // lead
        case 236: color = vec3(0.679, 0.642, 0.588); break; // platinum
        case 237: color = vec3(0.962, 0.949, 0.922); break; // silver
        default: return albedo;
    }
    // The texture only tints a known metal, the full albedo would count its color twice
    return color * sqrt(albedo);
}

// data holds the four channels of the specular texture, albedo is linear
Material readMaterial(vec4 data, vec3 albedo) {
    vec3 bytes = floor(data.gba * 255.0 + 0.5);
    bool metal = bytes.x > 229.5;
    Material m;
    m.albedo = metal ? vec3(0.0) : albedo;
    m.f0 = metal ? metalColor(int(bytes.x), albedo) : vec3(data.g);
    m.roughness = clamp(1.0 - data.r, 0.03, 1.0);
    m.alpha = m.roughness * m.roughness;
    m.porosity = bytes.y < 64.5 ? bytes.y / 64.0 : 0.0;
    m.subsurface = bytes.y < 64.5 ? 0.0 : (bytes.y - 65.0) / 190.0;
    m.emission = bytes.z < 254.5 ? bytes.z / 254.0 : 0.0;
    return m;
}

// Wet ground, both values from 0 to 1. A puddle is a closed film of water, damp only means soaked.
void addWater(inout Material m, float damp, float puddle) {
    // Light that leaves the pores is partly thrown back by the water and gets absorbed a second time
    float trapped = 0.65 * m.porosity * max(damp, puddle);
    m.albedo *= (1.0 - trapped) / (1.0 - trapped * m.albedo);
    float film = max(puddle, damp * (0.45 - 0.35 * m.porosity));
    m.roughness = mix(m.roughness, min(m.roughness, 0.06), film);
    m.alpha = m.roughness * m.roughness;
    m.f0 = max(m.f0, vec3(0.02) * film);
}


//////////////////// Reflection ////////////////////

// Share of light from all directions that a rough surface reflects towards the eye:
// x times f0 plus y, z is the part that single scattering loses between the facets.
// Fitted to a numerical integration of the functions below, less than 2 percent off above 6 degrees.
vec3 reflectedShare(float nv, float roughness) {
    float a = roughness * roughness;
    float u = nv / (nv + a);
    float lost = roughness * (0.022 + u * (1.1023 - 1.2471 * u * u + a * (2.9467 * a - 1.3226))) / (1.0 - 0.8901 * u * a);
    lost = max(lost, 0.0);
    float bias = pow5(1.0 - nv) * (1.0 - 0.1995 * a) / (1.0 + a * (16.5234 - 28.8469 * nv / (nv + roughness)));
    return vec3(1.0 / (1.0 + lost) - bias, bias, lost);
}

// The reflected share of a finished material, share comes from reflectedShare.
// Light that bounces between the facets comes back, so rough metal keeps its brightness.
vec3 mirrorShare(vec3 f0, vec3 share) {
    // Nothing real reflects less than 2 percent, below that the edge glow fades out as well
    float edge = saturate(50.0 * f0.g);
    return min((f0 * share.x + edge * share.y) * (1.0 + f0 * share.z), vec3(1.0));
}

vec3 schlick(vec3 f0, float cosine) {
    float edge = saturate(50.0 * f0.g);
    return f0 + (max(vec3(edge), f0) - f0) * pow5(1.0 - cosine);
}

// Cook-Torrance highlight with GGX and height correlated Smith masking, already multiplied with the cosine.
// size is the radius of the light divided by its distance: 0.005 for the real sun, 0 for a point.
vec3 highlight(Material m, vec3 share, vec3 n, vec3 v, vec3 l, float size) {
    // The light is a disk, the spot on it that is closest to the mirror direction shines into the eye
    vec3 mirror = reflect(-v, n);
    vec3 towards = mirror - l * dot(mirror, l);
    float middle = dot(n, l);
    l = normalize(l + towards * min(size * inversesqrt(dot(towards, towards) + 1e-8), 1.0));

    vec3 h = v + l;
    h *= inversesqrt(max(dot(h, h), 1e-8));
    // A light that is about to set behind the surface fades out instead of being cut off
    float nl = clamp(dot(n, l), 0.0, max(2.0 * middle, 0.0));
    float nv = max(dot(n, v), 0.001);
    float nh = saturate(dot(n, h));
    float vh = saturate(dot(v, h));
    float a2 = m.alpha * m.alpha;
    // 1 - nh * nh from the cross product, the plain difference is too coarse for polished surfaces
    vec3 side = cross(n, h);
    float spread = dot(side, side) + a2 * nh * nh;
    // The disk blurs the highlight by half its size, across the view even more. The same light on a larger spot
    // has to get darker, a mirror shows the light at its true brightness then.
    vec2 blur = size * vec2(0.5, 0.5 / max(vh, 0.01));
    float facets = a2 * a2 / (spread * spread * (a2 + 0.7854 * m.alpha * (blur.x + blur.y) + blur.x * blur.y));
    float open = 0.5 / (nl * sqrt(nv * nv * (1.0 - a2) + a2) + nv * sqrt(nl * nl * (1.0 - a2) + a2) + 1e-5);
    return schlick(m.f0, vh) * (1.0 + m.f0 * share.z) * (facets * open * nl);
}

// Scattered light is what the surface does not reflect, on the way in and on the way out.
// Multiply with the light, the cosine and the albedo.
float matte(Material m, vec3 share, float nl) {
    float f0 = m.f0.g;
    float entering = 1.0 - mirrorShare(vec3(f0), reflectedShare(nl, m.roughness)).g;
    float leaving = 1.0 - mirrorShare(vec3(f0), share).g;
    float average = saturate(50.0 * f0) * (0.05 - 0.048 * m.roughness) + f0 * (1.0 - 0.55 * m.alpha);
    return entering * leaving / max(1.0 - average, 0.05);
}

// Random facet that the eye can see, for rough reflections. Reflecting v on it gives the ray.
vec3 visibleFacet(vec3 n, vec3 v, float alpha, vec2 noise) {
    mat3 frame = frameAround(n);
    vec3 eye = v * frame;
    eye = normalize(vec3(eye.xy * alpha, max(eye.z, 0.001)));
    // Seen from the eye the half sphere of facets is a cap of a sphere, pick a point on it
    float z = (1.0 - noise.x) * (1.0 + eye.z) - eye.z;
    float angle = noise.y * TAU;
    vec3 facet = vec3(sqrt(saturate(1.0 - z * z)) * vec2(cos(angle), sin(angle)), z) + eye;
    return frame * normalize(vec3(facet.xy * alpha, max(facet.z, 1e-4)));
}
