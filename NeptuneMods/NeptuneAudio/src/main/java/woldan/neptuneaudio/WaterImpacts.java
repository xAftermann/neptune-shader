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
import net.minecraft.core.BlockPos;
import net.minecraft.core.Direction;
import net.minecraft.sounds.SoundEvent;
import net.minecraft.sounds.SoundSource;
import net.minecraft.tags.BlockTags;
import net.minecraft.util.Mth;
import net.minecraft.util.RandomSource;
import net.minecraft.world.entity.Entity;
import net.minecraft.world.entity.item.FallingBlockEntity;
import net.minecraft.world.entity.item.ItemEntity;
import net.minecraft.world.entity.item.PrimedTnt;
import net.minecraft.world.entity.projectile.FishingHook;
import net.minecraft.world.entity.projectile.Projectile;
import net.minecraft.world.entity.vehicle.VehicleEntity;
import net.minecraft.world.level.block.state.BlockState;
import net.minecraft.world.phys.Vec3;

/** Watches the entities the client already knows and plays a local sound when one of them enters water. */
public final class WaterImpacts {
    private static final double RANGE = 32.0;
    private static final int PER_TICK = 6;
    private static final int DRY_TICKS = 8;
    private static final double SLOWEST = 0.05;
    private static final double HARDEST = 1.4;
    private static final double JUMP = 2.5;
    private static final double GRAVITY = 0.04;
    private static final double DRAG = 0.98;

    private static final SoundEvent LIGHT = Sounds.event("water.light");
    private static final SoundEvent MEDIUM = Sounds.event("water.medium");
    private static final SoundEvent HEAVY = Sounds.event("water.heavy");
    private static final SoundEvent SPLASH = Sounds.event("water.splash");
    private static final SoundEvent BUBBLES = Sounds.event("water.bubbles");
    private static final SoundEvent PLUNGE = Sounds.event("water.plunge");
    private static final SoundEvent GRAIN = Sounds.event("water.grain");
    private static final SoundEvent BOTTOM = Sounds.event("water.bottom");

    private static final Map<Integer, Track> TRACKS = new HashMap<>();
    private static ClientLevel world;

    /** What a falling block is made of. */
    private enum Kind {
        OTHER, GRAINS, IRON
    }

    private static final class Track {
        private final Entity entity;
        private final float weight;
        private final Kind kind;
        private Vec3 move = Vec3.ZERO;
        private int sunk;
        private Vec3 last;
        private double speed;
        private double fall;
        private Vec3 real;
        private double drop;
        private int dry;
        private boolean wet;
        private boolean seen;

        private Track(Entity entity) {
            this.entity = entity;
            this.weight = Weight.of(entity);
            this.kind = kind(entity);
        }
    }

    private record Impact(Track track, Vec3 pos, double surface, double speed, double distance) {
    }

    private WaterImpacts() {
    }

    static void tick(Minecraft game) {
        if (game.level != world) {
            TRACKS.clear();
            world = game.level;
        }
        if (world == null || game.isPaused()) {
            return;
        }
        if (!Config.Toggle.IMPACTS.on()) {
            TRACKS.clear();
            return;
        }
        Vec3 ear = game.gameRenderer.getMainCamera().getPosition();
        List<Impact> impacts = new ArrayList<>();
        for (Entity entity : world.entitiesForRendering()) {
            if (falls(entity) && entity.distanceToSqr(ear) < RANGE * RANGE) {
                follow(entity, ear, impacts);
            }
        }
        for (Track track : TRACKS.values()) {
            if (!track.seen) {
                vanish(track, ear, impacts);
            }
        }
        TRACKS.values().removeIf(t -> !t.seen);
        TRACKS.values().forEach(t -> t.seen = false);

        impacts.sort(Comparator.comparingDouble(Impact::distance));
        for (Impact impact : impacts.subList(0, Math.min(PER_TICK, impacts.size()))) {
            play(impact);
        }
    }

    private static boolean falls(Entity entity) {
        return entity instanceof ItemEntity || entity instanceof FallingBlockEntity || entity instanceof PrimedTnt
                || entity instanceof VehicleEntity || entity instanceof Projectile && !(entity instanceof FishingHook);
    }

    private static void follow(Entity entity, Vec3 ear, List<Impact> impacts) {
        Track track = TRACKS.get(entity.getId());
        boolean fresh = track == null || track.entity != entity;
        track = fresh ? new Track(entity) : track;
        Vec3 pos = place(track, fresh);
        float depth = Water.depth(world, pos.x, pos.y, pos.z);
        boolean wet = depth > 0.0F;
        double speed = entity.getDeltaMovement().length();
        if (fresh) {
            track.dry = wet ? 0 : DRY_TICKS;
            TRACKS.put(entity.getId(), track);
        } else {
            // A correction from the server moves it many blocks at once, that is no speed
            double way = pos.distanceTo(track.last);
            speed = way < JUMP ? Math.max(speed, way) : speed;
            // Water brakes within the first tick, so the speed from before the contact counts too
            double hit = Math.max(speed, track.speed);
            if (wet && !track.wet && track.dry >= DRY_TICKS && hit > SLOWEST) {
                impacts.add(new Impact(track, pos, pos.y + depth, hit, pos.distanceToSqr(ear)));
            }
            track.dry = wet ? 0 : track.dry + 1;
            track.move = way < JUMP ? pos.subtract(track.last) : entity.getDeltaMovement();
        }
        track.sunk = wet ? track.sunk + 1 : 0;
        track.wet = wet;
        track.speed = speed;
        // Powder rests on its own block for a tick or two before the entity goes away
        track.fall = Math.max(speed, 0.8 * track.fall);
        track.last = pos;
        track.seen = true;
    }

    /**
     * Where the entity is. Mods that skip the tick of entities out of sight leave a falling block hanging in the air
     * on the client, so its fall goes on here until the real position moves again.
     */
    private static Vec3 place(Track track, boolean fresh) {
        Entity entity = track.entity;
        Vec3 pos = entity.position();
        boolean still = !fresh && pos.equals(track.real);
        track.real = pos;
        if (!(entity instanceof FallingBlockEntity) || entity.isNoGravity()) {
            return pos;
        }
        if (!still) {
            double way = fresh ? 0.0 : track.last.y - pos.y;
            track.drop = way > 0.0 && way < JUMP ? way : Math.max(-entity.getDeltaMovement().y, 0.0);
            return pos;
        }
        track.drop = (track.drop + GRAVITY) * DRAG;
        Vec3 next = track.last.add(0.0, -track.drop, 0.0);
        if (world.getBlockState(BlockPos.containing(next)).blocksMotion()) {
            track.drop = 0.0;
            return track.last;
        }
        return next;
    }

    /** A falling block that is gone has turned into a block, on the ground or as powder right at the water. */
    private static void vanish(Track track, Vec3 ear, List<Impact> impacts) {
        double distance = track.last.distanceToSqr(ear);
        if (!(track.entity instanceof FallingBlockEntity) || distance > (RANGE - 4.0) * (RANGE - 4.0)) {
            return;
        }
        Vec3 pos = track.last;
        if (track.wet) {
            if (track.kind == Kind.IRON && track.sunk > 2) {
                float loud = (0.35F + 0.04F * Math.min(track.sunk, 12)) * Config.Dial.IMPACTS.get();
                Sounds.at(BOTTOM, SoundSource.BLOCKS, loud, 1.0F, pos.x, pos.y + 0.2, pos.z, 1);
                Foam.plume(pos.x, pos.y + 1.2, pos.z, 0.2F, 0.7F);
            }
            return;
        }
        if (track.dry < DRY_TICKS || track.fall <= SLOWEST) {
            return;
        }
        // The server saw the last part of the fall, the client did not
        Vec3 step = track.move.scale(0.4);
        for (int i = 0; i < 9; i++) {
            double y = pos.y - 0.1;
            float depth = Water.depth(world, pos.x, y, pos.z);
            boolean solid = depth <= 0.0F && world.getBlockState(BlockPos.containing(pos.x, y, pos.z)).blocksMotion();
            if (solid) {
                // It already lies there as a block, then the water is beside it and ends a little below the top
                y = Math.floor(y) + 0.5;
                for (Direction side : Direction.Plane.HORIZONTAL) {
                    depth = Math.max(depth, Water.depth(world, pos.x + side.getStepX(), y, pos.z + side.getStepZ()));
                }
            }
            if (depth > 0.0F) {
                impacts.add(new Impact(track, pos, y + depth, track.fall, distance));
                return;
            }
            if (solid) {
                return;
            }
            pos = pos.add(step);
        }
    }

    private static Kind kind(Entity entity) {
        if (!(entity instanceof FallingBlockEntity block)) {
            return Kind.OTHER;
        }
        BlockState state = block.getBlockState();
        if (state.is(BlockTags.ANVIL) || state.requiresCorrectToolForDrops()) {
            return Kind.IRON;
        }
        return state.is(BlockTags.MINEABLE_WITH_SHOVEL) ? Kind.GRAINS : Kind.OTHER;
    }

    private static void play(Impact impact) {
        RandomSource random = world.getRandom();
        Kind kind = impact.track.kind;
        float weight = impact.track.weight;
        float hit = (float) Math.min(impact.speed / HARDEST, 1.0);
        double x = impact.pos.x;
        double z = impact.pos.z;
        // The whole block counts as water for Sound Physics Remastered, so the impact sits just above it
        double top = Math.ceil(impact.surface) + 0.02;

        if (kind == Kind.IRON) {
            start(PLUNGE, 0.5F + 0.5F * hit, 1.1F - 0.22F * hit, x, top, z, 0);
        } else if (kind == Kind.GRAINS) {
            start(GRAIN, 0.4F + 0.45F * hit, 1.1F - 0.15F * hit, x, top, z, 0);
        } else {
            SoundEvent plop = weight < 0.3F ? LIGHT : weight < 0.62F ? MEDIUM : HEAVY;
            float volume = 0.14F + 0.1F * weight + 0.75F * (float) Math.pow(hit, 0.8) * (0.5F + 0.5F * weight);
            start(plop, volume, Mth.lerp(weight, 1.25F, 0.82F) * (1.06F - 0.12F * hit), x, top, z, 0);
        }
        float slap = hit * (kind == Kind.GRAINS ? 0.4F : 0.45F + 0.75F * weight);
        if (slap > 0.25F) {
            start(SPLASH, slap, Mth.lerp(weight, 1.2F, 0.8F), x, top, z, 0);
        }
        float air = 0.1F + 0.3F * weight + 0.4F * hit;
        start(BUBBLES, air, Mth.lerp(weight, 1.3F, 0.75F), x, impact.surface - 0.4, z, 2 + random.nextInt(3));

        // Items and arrows already get their drops from the game
        if (impact.track.entity instanceof FallingBlockEntity block) {
            boolean iron = kind == Kind.IRON;
            float power = iron ? 0.45F + 0.55F * hit : 0.15F + 0.3F * hit;
            Foam.splash(world, x, impact.surface, z, power, 0.6F);
            Foam.plume(x, impact.surface, z, iron ? power : 0.25F, iron ? 0.8F : 0.6F);
            if (kind == Kind.GRAINS) {
                Foam.cloud(world, x, impact.surface, z, block.getBlockState());
            }
        }
    }

    private static void start(SoundEvent event, float volume, float pitch, double x, double y, double z, int delay) {
        Sounds.at(event, SoundSource.NEUTRAL, volume * Config.Dial.IMPACTS.get(), pitch, x, y, z, delay);
    }
}
