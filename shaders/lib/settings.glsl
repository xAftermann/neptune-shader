// Neptune Shader
// woldan wno91x xafterman xaeonn
// Copyright 2026. All rights reserved.

// Every option of the menu and the constants that the loaders read.
// The loaders rewrite the numbers, so keep one option per line and the lists in order.

#define ABOUT 0 // [0 1]

// Lighting
#define MINIMUM_LIGHT 1.00 // [0.00 0.25 0.50 0.75 1.00 1.50 2.00 3.00]
#define SUNLIGHT_STRENGTH 1.00 // [0.50 0.75 1.00 1.25 1.50 2.00]
#define SKYLIGHT_STRENGTH 1.00 // [0.50 0.75 1.00 1.25 1.50 2.00]

// Shadows
const int shadowMapResolution = 2048; // [1024 1536 2048 3072 4096 6144 8192]
const float shadowDistance = 128.0; // [64.0 80.0 96.0 128.0 160.0 192.0 256.0 320.0 384.0 512.0]
#define SHADOW_SAMPLES 8 // [4 6 8 12 16 24 32]
#define SHADOW_SOFTNESS 1.00 // [0.25 0.50 0.75 1.00 1.25 1.50 2.00 3.00]
#define PCSS
#define CONTACT_SHADOWS
#define COLORED_SHADOWS
#define ENTITY_SHADOWS 2 // [0 1 2]
#define BLOCK_ENTITY_SHADOWS

// Block light
#define BLOCKLIGHT_STRENGTH 1.00 // [0.25 0.50 0.75 1.00 1.25 1.50 2.00 3.00]
#define BLOCKLIGHT_KELVIN 2400 // [1800 2000 2200 2400 2600 2800 3200 4000 5000]
#define COLORED_LIGHTS
#define COLORED_LIGHT_STRENGTH 1.00 // [0.25 0.50 0.75 1.00 1.25 1.50 2.00]
#define VOXEL_LIGHT
#define HANDHELD_LIGHT
#define HANDHELD_STRENGTH 1.00 // [0.25 0.50 0.75 1.00 1.25 1.50 2.00]
#define EMISSION_STRENGTH 1.00 // [0.25 0.50 0.75 1.00 1.25 1.50 2.00 3.00]
#define MODDED_LIGHTS
#define LIGHT_FLICKER 1 // [0 1 2]
#define LIVING_FIRE
#define LIGHT_HALOS 1.00 // [0.00 0.25 0.50 0.75 1.00 1.50 2.00]

// Ambient occlusion
#define GTAO
#define GTAO_STEPS 4 // [2 3 4 6 8 12]
#define GTAO_RADIUS 2.0 // [0.5 1.0 1.5 2.0 3.0 4.0 6.0]
#define GTAO_STRENGTH 1.00 // [0.25 0.50 0.75 1.00 1.25 1.50 2.00]

// Global illumination
//#define SSGI
#define SSGI_STEPS 8 // [4 6 8 12 16 24]
#define SSGI_STRENGTH 1.00 // [0.25 0.50 0.75 1.00 1.25 1.50 2.00]

// The End
#define BLACK_HOLE
#define BLACK_HOLE_STEPS 28 // [12 16 20 28 40 64 96]
#define BLACK_HOLE_SIZE 1.00 // [0.50 0.60 0.70 0.80 0.90 1.00 1.15 1.30 1.50 1.75 2.00]
#define BLACK_HOLE_TILT 18 // [0 5 10 15 18 20 25 30 35 45 60 90]
#define BLACK_HOLE_SPEED 1.00 // [0.00 0.25 0.50 0.75 1.00 1.50 2.00 3.00]
#define BLACK_HOLE_ELEVATION 30 // [15 20 25 30 35 40 45 50 60 75]
#define DISK_BRIGHTNESS 1.00 // [0.25 0.50 0.75 1.00 1.25 1.50 2.00 3.00]
#define DISK_DOPPLER 0.50 // [0.00 0.25 0.50 0.75 1.00]
#define NEBULA_INTENSITY 1.00 // [0.00 0.25 0.50 0.75 1.00 1.25 1.50 2.00 3.00]
#define NEBULA_DETAIL 5 // [3 4 5 6 7]
#define END_STAR_BRIGHTNESS 1.00 // [0.00 0.25 0.50 0.75 1.00 1.25 1.50 2.00]
#define END_FOG_DENSITY 1.00 // [0.00 0.25 0.50 0.75 1.00 1.25 1.50 2.00]
#define END_LIGHT_STRENGTH 1.00 // [0.25 0.50 0.75 1.00 1.25 1.50 2.00]
#define END_AMBIENT 1.00 // [0.50 0.75 1.00 1.25 1.50 2.00]
#define END_RIM_LIGHT 1.00 // [0.00 0.25 0.50 0.75 1.00 1.50 2.00]
#define END_FLASH

// Atmosphere
#define SUN_TILT 35 // [0 10 20 25 30 35 40 45 50 60]
#define SUN_SIZE 1.00 // [0.50 0.75 1.00 1.25 1.50 2.00]
#define FOG_DENSITY 1.00 // [0.00 0.25 0.50 0.75 1.00 1.25 1.50 2.00 3.00]
#define BORDER_FOG
#define BIOME_FOG 1.00 // [0.00 0.50 1.00 1.50 2.00]
#define MORNING_MIST 1.00 // [0.00 0.25 0.50 0.75 1.00 1.50 2.00]
#define VALLEY_MIST
#define MIST_BASE_HEIGHT 63 // [32 48 56 63 70 80 96 128]
#define VOLUMETRIC_LIGHT
#define VOLUMETRIC_STEPS 12 // [4 6 8 12 16 24 32]
#define VOLUMETRIC_STRENGTH 1.00 // [0.25 0.50 0.75 1.00 1.25 1.50 2.00]

// Clouds
#define VOLUMETRIC_CLOUDS
#define CLOUD_STYLE 0 // [0 1]
#define CLOUD_STEPS 24 // [8 12 16 24 32 48 64]
#define CLOUD_COVERAGE 1.00 // [0.50 0.60 0.70 0.80 0.90 1.00 1.10 1.20 1.30 1.40 1.50]
#define CLOUD_DENSITY 1.00 // [0.50 0.75 1.00 1.25 1.50 2.00]
#define CLOUD_ALTITUDE 256 // [128 160 192 224 256 320 384 512]
#define CLOUD_THICKNESS 128 // [64 96 128 160 192 256]
#define CLOUD_SPEED 1.00 // [0.00 0.25 0.50 0.75 1.00 1.50 2.00 4.00]
#define CLOUD_SHADOWS
#define CIRRUS_CLOUDS

// Night sky
#define NIGHT_BRIGHTNESS 1.00 // [0.50 0.75 1.00 1.25 1.50 2.00 3.00]
#define STAR_BRIGHTNESS 1.00 // [0.00 0.25 0.50 0.75 1.00 1.50 2.00 3.00]
#define MILKY_WAY 1.00 // [0.00 0.25 0.50 0.75 1.00 1.50 2.00]
#define MOON_SIZE 1.00 // [0.50 0.75 1.00 1.25 1.50 2.00]
#define NEPTUNE_PLANET
#define SHOOTING_STARS
#define BLOOD_MOON 0 // [0 1 2]
#define SOLAR_ECLIPSE 0 // [0 1 2]
#define AURORA 1 // [0 1 2]
#define AURORA_BRIGHTNESS 1.00 // [0.50 0.75 1.00 1.25 1.50 2.00]

// Seasons
#define SEASONS 1 // [0 1 2 3 4 5]
#define SEASON_DAYS 8 // [2 4 6 8 12 16 24 32]

// Weather
#define STORM_STRENGTH 1.00 // [0.00 0.50 0.75 1.00 1.50 2.00]
#define SNOW_COVER 1.00 // [0.00 0.25 0.50 0.75 1.00]
#define RAIN_PUDDLES 1.00 // [0.00 0.25 0.50 0.75 1.00 1.25 1.50]
#define RAIN_RIPPLES
#define RAIN_FOG 1.00 // [0.00 0.50 1.00 1.50 2.00]
#define RAIN_OPACITY 0.75 // [0.25 0.50 0.75 1.00]
#define POST_RAIN_RAINBOW
#define LIGHTNING_FLASH 1.00 // [0.00 0.25 0.50 0.75 1.00 1.50]

// Water
#define WATER_WAVES
#define WAVE_DETAIL 5 // [3 4 5 6 8]
#define WAVE_HEIGHT 1.00 // [0.25 0.50 0.75 1.00 1.25 1.50 2.00]
#define WAVE_SPEED 1.00 // [0.25 0.50 0.75 1.00 1.25 1.50 2.00]
#define WATER_TINT 0.50 // [0.00 0.25 0.50 0.75 1.00]
#define WATER_FOG 1.00 // [0.10 0.25 0.50 0.75 1.00 1.25 1.50 2.00 3.00]
#define WATER_REFRACTION 1.00 // [0.00 0.25 0.50 0.75 1.00 1.25 1.50 2.00]
#define WATER_CAUSTICS 1.00 // [0.00 0.25 0.50 0.75 1.00 1.25 1.50 2.00]
#define WATER_LENS_DROPLETS
#define WATER_DIVE_SURGE
#define UNDERWATER_DISTORTION 1 // [0 1 2]
#define INTERACTIVE_WATER_PHYSICS 2 // [0 1 2]
#define UNDERWATER_EYE_ADAPTATION
#define UNDERWATER_CLARITY 1 // [0 1 2]
#define UNDERWATER_CAUSTICS 2 // [0 1 2]
#define UNDERWATER_GODRAYS
#define UNDERWATER_MARINE_SNOW 1 // [0 1]
#define WATER_TURBIDITY_BLUR 1 // [0 1 2]
#define HALOCLINE_LAYER
#define SHORELINE_FOAM
#define WATERFALLS
#define NIGHT_BIOLUMINESCENCE
#define SSR
#define SSR_STEPS 16 // [8 12 16 24 32 48]
#define BLOCK_REFLECTIONS
#define WORLD_REFLECTIONS
#define GLASS_REFRACTION

// Nether
#define NETHER_PORTAL_STYLE 0 // [0 1]
#define NETHER_BIOME_COLORS
#define NETHER_FOG_DENSITY 1.00 // [0.25 0.50 0.75 1.00 1.25 1.50 2.00]
#define NETHER_AMBIENT 1.00 // [0.50 0.75 1.00 1.25 1.50 2.00]
#define NETHER_LAVA_GLOW 1.00 // [0.00 0.25 0.50 0.75 1.00 1.50 2.00]
#define LAVA_VEINS
#define LAVA_BRIGHTNESS 1.00 // [0.50 0.75 1.00 1.25 1.50 2.00 3.00]
#define HEAT_SHIMMER 0.50 // [0.00 0.25 0.50 0.75 1.00 1.50 2.00]

// Post-processing
#define TONEMAP 0 // [0 1 2 3]
#define COLOR_PROFILE 0 // [0 1 2 3 4]
#define AUTO_EXPOSURE
#define EXPOSURE_BIAS 0.0 // [-2.0 -1.5 -1.0 -0.75 -0.5 -0.25 0.0 0.25 0.5 0.75 1.0 1.5 2.0]
#define EXPOSURE_SPEED 1.00 // [0.25 0.50 1.00 2.00 4.00]
#define EXPOSURE_MIN -3.0 // [-6.0 -5.0 -4.0 -3.0 -2.0 -1.0 0.0]
#define EXPOSURE_MAX 4.0 // [1.0 2.0 3.0 4.0 5.0 6.0 8.0]
#define BLOOM
#define BLOOM_STRENGTH 1.00 // [0.25 0.50 0.75 1.00 1.25 1.50 2.00 3.00]
#define BLOOM_RADIUS 1.00 // [0.50 0.75 1.00 1.25 1.50]
#define TAA
#define RENDER_SCALE 100 // [50 59 67 75 85 100]
#define SHARPENING 0.50 // [0.00 0.25 0.50 0.75 1.00]
#define SATURATION 1.00 // [0.70 0.80 0.90 1.00 1.10 1.20 1.30 1.40 1.50]
#define VIBRANCE 1.00 // [0.70 0.80 0.90 1.00 1.10 1.20 1.30 1.40 1.50]
#define CONTRAST 1.00 // [0.70 0.80 0.90 1.00 1.10 1.20 1.30 1.40 1.50]
#define WHITE_BALANCE 6500 // [5000 5500 6000 6500 7000 7500 8000]

// Camera effects
#define DOF_MODE 0 // [0 1 2]
#define DOF_APERTURE 1.00 // [0.25 0.50 0.75 1.00 1.50 2.00 3.00]
#define DOF_FOCUS_DISTANCE 8.0 // [1.0 2.0 3.0 4.0 6.0 8.0 12.0 16.0 24.0 32.0 48.0 64.0 96.0 128.0]
#define DOF_KEEP_HAND
#define MOTION_BLUR 0 // [0 1 2]
#define MOTION_BLUR_STRENGTH 1.00 // [0.25 0.50 0.75 1.00 1.25 1.50 2.00]
#define ANAMORPHIC_FLARE 0 // [0 1 2]
#define ELYTRA_SPEED_LINES 1 // [0 1]

// Materials
#define LABPBR
#define NORMAL_STRENGTH 1.00 // [0.25 0.50 0.75 1.00 1.25 1.50 2.00]
#define AUTO_PBR
#define AUTO_PBR_STRENGTH 1.00 // [0.25 0.50 0.75 1.00 1.25 1.50]
#define AUTO_NORMAL_STRENGTH 0.50 // [0.00 0.25 0.50 0.75 1.00]
#define SUBSURFACE 1.00 // [0.00 0.50 1.00 1.50 2.00]
#define GLOWING_ORES 1 // [0 1 2]
//#define FAIR_PLAY
#define PARALLAX_ICE
#define CRYSTAL_IRIDESCENCE
#define SNOW_SPARKLE 1.00 // [0.00 0.50 1.00 1.50 2.00]
#define GLINT_STYLE 1 // [0 1]
#define CREATURE_DETAIL 2 // [0 1 2]
#define FUR_LAYERS 12 // [0 6 9 12 16 24]
#define LIVING_EYES
#define LUSH_FOLIAGE 2 // [0 1 2]
#define FOREST_LIGHT

// Frame around the selected block
#define OUTLINE_STYLE 0 // [0 1 2 3]
#define OUTLINE_WIDTH 1.00 // [0.50 1.00 1.50 2.00 3.00 4.00]
#define OUTLINE_OPACITY 0.40 // [0.10 0.20 0.30 0.40 0.50 0.60 0.80 1.00]

// Parallax
#define POM
#define POM_STEPS 32 // [16 24 32 48 64 96 128]
#define POM_DEPTH 0.25 // [0.10 0.15 0.20 0.25 0.30 0.40 0.50]
#define POM_DISTANCE 32 // [8 16 24 32 48 64]
#define POM_SHADOWS

// Wind
#define WAVING_PLANTS
#define WAVING_LEAVES
#define WAVING_WATERPLANTS
#define WAVING_LANTERNS
#define WIND_STRENGTH 1.00 // [0.25 0.50 0.75 1.00 1.25 1.50 2.00]
#define WIND_SPEED 1.00 // [0.25 0.50 0.75 1.00 1.25 1.50 2.00]
#define INTERACTIVE_FOLIAGE 2 // [0 1 2]

// Distant Horizons
//#define DH_SHADOWS
#define DH_DETAIL

// Shows one buffer instead of the picture
#define DEBUG_VIEW 0 // [0 1 2 3 4 5 6 7 8 9]

// The menu only finds a switch that stands in a line of its own like this somewhere
#ifdef FOREST_LIGHT
#endif
#ifdef BLOCK_ENTITY_SHADOWS
#endif
#ifdef DH_SHADOWS
#endif

// On a server with strict rules nobody may see more than the others
#ifdef FAIR_PLAY
const float caveLight = min(MINIMUM_LIGHT, 1.0);
const float nightLight = min(NIGHT_BRIGHTNESS, 1.0);
#else
const float caveLight = MINIMUM_LIGHT;
const float nightLight = NIGHT_BRIGHTNESS;
#endif

// Tilt of the light path. The loaders need a plain number here, so every step has its own line.
// The light of the End never moves, its tilt is 90 minus the height of the black hole.
#ifdef END
#if BLACK_HOLE_ELEVATION == 15
const float sunPathRotation = 75.0;
#elif BLACK_HOLE_ELEVATION == 20
const float sunPathRotation = 70.0;
#elif BLACK_HOLE_ELEVATION == 25
const float sunPathRotation = 65.0;
#elif BLACK_HOLE_ELEVATION == 35
const float sunPathRotation = 55.0;
#elif BLACK_HOLE_ELEVATION == 40
const float sunPathRotation = 50.0;
#elif BLACK_HOLE_ELEVATION == 45
const float sunPathRotation = 45.0;
#elif BLACK_HOLE_ELEVATION == 50
const float sunPathRotation = 40.0;
#elif BLACK_HOLE_ELEVATION == 60
const float sunPathRotation = 30.0;
#elif BLACK_HOLE_ELEVATION == 75
const float sunPathRotation = 15.0;
#else
const float sunPathRotation = 60.0;
#endif
#else
#if SUN_TILT == 0
const float sunPathRotation = 0.0;
#elif SUN_TILT == 10
const float sunPathRotation = -10.0;
#elif SUN_TILT == 20
const float sunPathRotation = -20.0;
#elif SUN_TILT == 25
const float sunPathRotation = -25.0;
#elif SUN_TILT == 30
const float sunPathRotation = -30.0;
#elif SUN_TILT == 40
const float sunPathRotation = -40.0;
#elif SUN_TILT == 45
const float sunPathRotation = -45.0;
#elif SUN_TILT == 50
const float sunPathRotation = -50.0;
#elif SUN_TILT == 60
const float sunPathRotation = -60.0;
#else
const float sunPathRotation = -35.0;
#endif
#endif

// Shadow map: shadowtex0 stays a plain depth texture, shadowtex1 compares in hardware
const bool shadowHardwareFiltering1 = true;
const float shadowDistanceRenderMul = 1.0;
#if ENTITY_SHADOWS == 1
const float entityShadowDistanceMul = 0.25;
#else
const float entityShadowDistanceMul = 1.0;
#endif
const float shadowIntervalSize = 2.0;
// Blocks around the camera that go into the shadow pass even when nobody sees their shadow, for lampfield.glsl
const float voxelDistance = 64.0;

const int noiseTextureResolution = 256;
const float ambientOcclusionLevel = 1.0;
const float eyeBrightnessHalflife = 8.0;
