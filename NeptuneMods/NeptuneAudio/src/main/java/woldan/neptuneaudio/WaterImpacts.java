/*
 * Neptune Shader
 * woldan wno91x xafterman xaeonn
 * Copyright 2026. All rights reserved.
 */
package woldan.neptuneaudio;

import java.util.ArrayList;
import java.util.Comparator;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import net.minecraft.client.Minecraft;
import net.minecraft.client.multiplayer.ClientLevel;
import net.minecraft.client.resources.sounds.SimpleSoundInstance;
import net.minecraft.resources.ResourceLocation;
import net.minecraft.sounds.SoundEvent;
import net.minecraft.sounds.SoundSource;
import net.minecraft.util.Mth;
import net.minecraft.util.RandomSource;
import net.minecraft.world.entity.Entity;
import net.minecraft.world.entity.item.FallingBlockEntity;
import net.minecraft.world.entity.item.ItemEntity;
import net.minecraft.world.entity.item.PrimedTnt;
import net.minecraft.world.entity.projectile.FishingHook;
import net.minecraft.world.entity.projectile.Projectile;
import net.minecraft.world.entity.vehicle.VehicleEntity;
import net.minecraft.world.phys.Vec3;

/** Watches the entities the client already knows and plays a local sound when one of them enters water. */
public final class WaterImpacts {
    private static final double RANGE = 32.0;
    private static final int PER_TICK = 6;
    private static final int DRY_TICKS = 8;
    private static final double SLOWEST = 0.05;
    private static final double HARDEST = 1.4;

    // Events are played by id and never registered, so the registry of a server still matches
    private static final SoundEvent LIGHT = event("water.light");
    private static final SoundEvent MEDIUM = event("water.medium");
    private static final SoundEvent HEAVY = event("water.heavy");
    private static final SoundEvent SPLASH = event("water.splash");
    private static final SoundEvent BUBBLES = event("water.bubbles");

    private static final Map<Integer, Track> TRACKS = new HashMap<>();
    private static ClientLevel world;

    private static final class Track {
        private final Entity entity;
        private Vec3 last;
        private double speed;
        private int dry;
        private boolean wet;
        private boolean seen;

        private Track(Entity entity) {
            this.entity = entity;
        }
    }

    private record Impact(Entity entity, float depth, double speed, double distance) {
    }

    private WaterImpacts() {
    }

    private static SoundEvent event(String path) {
        return SoundEvent.createVariableRangeEvent(ResourceLocation.fromNamespaceAndPath(NeptuneAudio.ID, path));
    }

    static void tick(Minecraft game) {
        if (game.level != world) {
            TRACKS.clear();
            world = game.level;
        }
        if (world == null || game.isPaused() || !Config.impacts || Config.impactVolume <= 0.0F) {
            return;
        }
        Vec3 ear = game.gameRenderer.getMainCamera().getPosition();
        List<Impact> impacts = new ArrayList<>();
        for (Entity entity : world.entitiesForRendering()) {
            if (falls(entity) && entity.distanceToSqr(ear) < RANGE * RANGE) {
                follow(entity, ear, impacts);
            }
        }
        TRACKS.values().removeIf(t -> !t.seen);
        TRACKS.values().forEach(t -> t.seen = false);

        impacts.sort(Comparator.comparingDouble(Impact::distance));
        for (Impact impact : impacts.subList(0, Math.min(PER_TICK, impacts.size()))) {
            play(game, impact);
        }
    }

    private static boolean falls(Entity entity) {
        return entity instanceof ItemEntity || entity instanceof FallingBlockEntity || entity instanceof PrimedTnt
                || entity instanceof VehicleEntity || entity instanceof Projectile && !(entity instanceof FishingHook);
    }

    private static void follow(Entity entity, Vec3 ear, List<Impact> impacts) {
        Vec3 pos = entity.position();
        float depth = Water.depth(world, pos.x, pos.y, pos.z);
        boolean wet = depth > 0.0F;
        double speed = entity.getDeltaMovement().length();
        Track track = TRACKS.get(entity.getId());
        if (track == null || track.entity != entity) {
            track = new Track(entity);
            track.dry = wet ? 0 : DRY_TICKS;
            TRACKS.put(entity.getId(), track);
        } else {
            speed = Math.max(speed, pos.distanceTo(track.last));
            // Water brakes within the first tick, so the speed from before the contact counts too
            double hit = Math.max(speed, track.speed);
            if (wet && !track.wet && track.dry >= DRY_TICKS && hit > SLOWEST) {
                impacts.add(new Impact(entity, depth, hit, pos.distanceToSqr(ear)));
            }
            track.dry = wet ? 0 : track.dry + 1;
        }
        track.wet = wet;
        track.speed = speed;
        track.last = pos;
        track.seen = true;
    }

    private static void play(Minecraft game, Impact impact) {
        RandomSource random = game.level.getRandom();
        float weight = Weight.of(impact.entity);
        float hit = (float) Math.min(impact.speed / HARDEST, 1.0);
        double x = impact.entity.getX();
        double z = impact.entity.getZ();
        double surface = impact.entity.getY() + impact.depth;
        // The whole block counts as water for Sound Physics Remastered, so the impact sits just above it
        double top = Math.ceil(surface) + 0.02;

        SoundEvent plop = weight < 0.3F ? LIGHT : weight < 0.62F ? MEDIUM : HEAVY;
        float volume = 0.14F + 0.1F * weight + 0.75F * (float) Math.pow(hit, 0.8) * (0.5F + 0.5F * weight);
        float pitch = Mth.lerp(weight, 1.25F, 0.82F) * (1.06F - 0.12F * hit);
        start(game, plop, volume, pitch, x, top, z, random, 0);

        float slap = hit * (0.45F + 0.75F * weight);
        if (slap > 0.25F) {
            start(game, SPLASH, slap, Mth.lerp(weight, 1.2F, 0.8F), x, top, z, random, 0);
        }
        float air = 0.1F + 0.3F * weight + 0.4F * hit;
        start(game, BUBBLES, air, Mth.lerp(weight, 1.3F, 0.75F), x, surface - 0.4, z, random, 2 + random.nextInt(3));
    }

    private static void start(Minecraft game, SoundEvent event, float volume, float pitch, double x, double y, double z,
            RandomSource random, int delay) {
        float loud = Mth.clamp(volume * Config.impactVolume, 0.0F, 1.0F);
        float tone = Mth.clamp(pitch * (0.94F + 0.12F * random.nextFloat()), 0.5F, 2.0F);
        SimpleSoundInstance sound = new SimpleSoundInstance(event, SoundSource.NEUTRAL, loud, tone,
                RandomSource.create(random.nextLong()), x, y, z);
        if (delay > 0) {
            game.getSoundManager().playDelayed(sound, delay);
        } else {
            game.getSoundManager().play(sound);
        }
    }
}
