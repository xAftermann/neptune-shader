/*
 * Neptune Shader
 * woldan wno91x xafterman xaeonn
 * Copyright 2026. All rights reserved.
 */
package woldan.neptuneaudio;

import java.util.HashMap;
import java.util.Map;
import net.minecraft.client.Minecraft;
import net.minecraft.client.multiplayer.ClientLevel;
import net.minecraft.client.player.AbstractClientPlayer;
import net.minecraft.sounds.SoundEvent;
import net.minecraft.sounds.SoundSource;
import net.minecraft.util.Mth;
import net.minecraft.world.level.material.FogType;
import net.minecraft.world.phys.Vec3;

/** Players who step, fall or jump into water. */
final class Dive {
    private static final double RANGE = 40.0;
    private static final double TELEPORT = 8.0;
    private static final int DRY_TICKS = 8;
    // A fall of two blocks reaches about 0.55 blocks per tick, one of thirty blocks about 2
    private static final double SOFT = 0.55;
    private static final double HARD = 2.0;

    private static final SoundEvent STEP = Sounds.event("water.light");
    private static final SoundEvent BUBBLES = Sounds.event("water.bubbles");
    private static final SoundEvent IMPACT = Sounds.event("water.dive");
    private static final SoundEvent RUSH = Sounds.event("water.rush");

    private static final Map<Integer, Track> TRACKS = new HashMap<>();
    private static ClientLevel world;
    private static boolean under;
    private static float pressure;

    private static final class Track {
        private Vec3 last;
        private double speed;
        private int dry;
        private boolean seen;
    }

    private Dive() {
    }

    static void tick(Minecraft game) {
        if (game.level != world || !Config.Toggle.DIVE.on()) {
            TRACKS.clear();
            world = game.level;
            pressure = 0.0F;
        }
        if (world == null || game.player == null || game.isPaused() || !Config.Toggle.DIVE.on()) {
            return;
        }
        Vec3 ear = game.gameRenderer.getMainCamera().getPosition();
        for (AbstractClientPlayer player : world.players()) {
            if (!player.isSpectator() && !player.isPassenger() && player.distanceToSqr(ear) < RANGE * RANGE) {
                follow(player, player == game.player);
            }
        }
        TRACKS.values().removeIf(t -> !t.seen);
        TRACKS.values().forEach(t -> t.seen = false);
        listen(game);
    }

    private static void follow(AbstractClientPlayer player, boolean self) {
        Vec3 pos = player.position();
        float depth = Water.depth(world, pos.x, pos.y, pos.z);
        Track track = TRACKS.get(player.getId());
        if (track == null) {
            track = new Track();
            track.dry = depth > 0.0F ? 0 : DRY_TICKS;
            TRACKS.put(player.getId(), track);
        } else {
            boolean jump = track.last.distanceToSqr(pos) > TELEPORT * TELEPORT;
            double speed = jump ? 0.0 : Math.max(track.last.y - pos.y, 0.0);
            if (depth > 0.0F && track.dry >= DRY_TICKS) {
                enter(player, pos, pos.y + depth, Math.max(speed, track.speed), self);
            }
            track.dry = depth > 0.0F ? 0 : track.dry + 1;
            track.speed = speed;
        }
        track.last = pos;
        track.seen = true;
    }

    private static void enter(AbstractClientPlayer player, Vec3 pos, double surface, double speed, boolean self) {
        // The whole block counts as water for Sound Physics Remastered, so the impact sits just above it
        double top = Math.ceil(surface) + 0.02;
        if (speed < SOFT) {
            float loud = player.isShiftKeyDown() ? 0.08F : 0.16F + 0.2F * (float) speed;
            play(STEP, loud, 0.8F, pos.x, top, pos.z, 0);
            return;
        }
        float power = (float) Mth.clamp((speed - SOFT) / (HARD - SOFT), 0.0, 1.0);
        play(IMPACT, 0.35F + 0.65F * power, 1.18F - 0.36F * power, pos.x, top, pos.z, 0);
        play(BUBBLES, 0.3F + 0.5F * power, 0.8F - 0.15F * power, pos.x, surface - 0.8, pos.z, 4);
        Foam.splash(world, pos.x, surface, pos.z, 0.3F + 0.7F * power, 0.5F + 0.5F * power);
        Foam.plume(pos.x, surface, pos.z, 0.35F + 0.65F * power, 0.9F + 0.5F * power);
        if (self) {
            pressure = 0.3F + 0.7F * power;
        }
    }

    /** The rumble in the ears starts when the head goes under, not when the feet touch the water. */
    private static void listen(Minecraft game) {
        boolean now = game.gameRenderer.getMainCamera().getFluidInCamera() == FogType.WATER;
        if (now && !under && pressure > 0.1F) {
            float loud = 0.8F * pressure * Config.Dial.IMPACTS.get();
            Sounds.inEar(RUSH, SoundSource.PLAYERS, loud, 1.1F - 0.25F * pressure);
            pressure = 0.0F;
        }
        under = now;
        pressure *= 0.9F;
    }

    private static void play(SoundEvent event, float volume, float pitch, double x, double y, double z, int delay) {
        Sounds.at(event, SoundSource.PLAYERS, volume * Config.Dial.IMPACTS.get(), pitch, x, y, z, delay);
    }
}
