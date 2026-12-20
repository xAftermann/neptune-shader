/*
 * Neptune Shader
 * woldan wno91x xafterman xaeonn
 * Copyright 2026. All rights reserved.
 */
package woldan.neptuneaudio;

import com.mojang.blaze3d.audio.Channel;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;
import net.fabricmc.loader.api.FabricLoader;
import net.minecraft.client.Camera;
import net.minecraft.client.Minecraft;
import net.minecraft.client.resources.sounds.SoundInstance;
import net.minecraft.client.sounds.ChannelAccess;
import net.minecraft.sounds.SoundSource;
import net.minecraft.util.Mth;
import net.minecraft.world.level.material.FogType;
import net.minecraft.world.phys.Vec3;
import woldan.neptuneaudio.mixin.ChannelSource;

/** Decides how water between a sound and the listener changes it. */
public final class WaterAcoustics {
    /** Volume, share of the high frequencies and amount of echo. */
    record Mix(float gain, float high, float echo) {
        static final Mix DRY = new Mix(1.0F, 1.0F, 0.0F);

        Mix toward(Mix goal, float t) {
            Mix m = new Mix(Mth.lerp(t, gain, goal.gain), Mth.lerp(t, high, goal.high), Mth.lerp(t, echo, goal.echo));
            float left = Math.abs(m.gain - goal.gain) + Math.abs(m.high - goal.high) + Math.abs(m.echo - goal.echo);
            return left < 0.01F ? goal : m;
        }
    }

    private static final float SMOOTH = 0.4F;
    private static final boolean SOUND_PHYSICS = FabricLoader.getInstance().isModLoaded("sound_physics_remastered");
    private static final Map<Integer, Mix> MIXES = new ConcurrentHashMap<>();

    private WaterAcoustics() {
    }

    static String describe() {
        return !Config.Toggle.ACOUSTICS.on() ? "off" : SOUND_PHYSICS ? "through Sound Physics Remastered" : "with the own filter";
    }

    static boolean ownFilter() {
        return !SOUND_PHYSICS;
    }

    /** Client thread. Works out the mix here and hands it to the sound thread. */
    public static void update(SoundInstance sound, ChannelAccess.ChannelHandle handle, boolean first) {
        Minecraft game = Minecraft.getInstance();
        if (handle == null || game.level == null || !placed(sound)) {
            return;
        }
        Camera camera = game.gameRenderer.getMainCamera();
        Vec3 ear = camera.getPosition();
        float depth = Water.depth(game.level, sound.getX(), sound.getY(), sound.getZ());
        boolean submerged = camera.isInitialized() && camera.getFluidInCamera() == FogType.WATER;
        double distance = Math.sqrt(ear.distanceToSqr(sound.getX(), sound.getY(), sound.getZ()));
        Mix mix = SOUND_PHYSICS ? tune(depth, submerged) : own(depth, submerged, distance);
        Mix goal = Mix.DRY.toward(mix, strength());
        handle.execute(channel -> apply(channel, goal, first));
    }

    // Off is the same as no water, so the switch works while sounds are playing
    private static float strength() {
        return Config.Toggle.ACOUSTICS.on() ? Config.Dial.WATER.get() : 0.0F;
    }

    // Menus, music and sounds that stick to the listener have no place in the world
    private static boolean placed(SoundInstance sound) {
        return !sound.isRelative() && sound.getAttenuation() != SoundInstance.Attenuation.NONE
                && sound.getSource() != SoundSource.MUSIC && sound.getSource() != SoundSource.MASTER;
    }

    private static Mix own(float depth, boolean submerged, double distance) {
        float deep = depth / Water.DEEP;
        if (submerged && depth > 0.0F) {
            float far = (float) Math.min(distance / 24.0, 1.0);
            return new Mix(0.95F, 0.32F * (1.0F - 0.5F * far), 0.45F + 0.3F * far);
        }
        if (submerged) {
            return new Mix(0.45F, 0.03F, 0.2F);
        }
        // Steps in a puddle stay clear, the full effect starts about a block and a half below the surface
        Mix below = new Mix(0.75F - 0.2F * deep, 0.1F - 0.06F * deep, 0.12F);
        return Mix.DRY.toward(below, Mth.clamp(depth / 1.5F, 0.0F, 1.0F));
    }

    // Sound Physics Remastered multiplies the highs of every case by the same number, these values bend it
    private static Mix tune(float depth, boolean submerged) {
        if (submerged) {
            return depth > 0.0F ? new Mix(1.0F, 2.8F, 0.0F) : new Mix(0.6F, 0.4F, 0.0F);
        }
        float deep = depth / Water.DEEP;
        float shallow = depth > 0.0F ? 1.0F - Mth.clamp(depth / 1.5F, 0.0F, 1.0F) : 0.0F;
        return new Mix(1.0F - 0.3F * deep, 1.0F - 0.5F * deep + 4.0F * shallow, 0.0F);
    }

    // Sound thread
    private static void apply(Channel channel, Mix goal, boolean first) {
        int source = ((ChannelSource) channel).neptune$source();
        Mix old = MIXES.getOrDefault(source, Mix.DRY);
        Mix next = first || SOUND_PHYSICS ? goal : old.toward(goal, SMOOTH);
        if (next.equals(old) && !first) {
            return;
        }
        MIXES.put(source, next);
        if (!SOUND_PHYSICS) {
            WaterFilter.apply(source, next);
        }
    }

    public static float tunedHigh(int source, float high) {
        return Mth.clamp(high * MIXES.getOrDefault(source, Mix.DRY).high, 0.0F, 1.0F);
    }

    public static float tunedGain(int source, float gain) {
        return Mth.clamp(gain * MIXES.getOrDefault(source, Mix.DRY).gain, 0.0F, 1.0F);
    }

    public static void forget(int source) {
        MIXES.remove(source);
    }

    static void clear() {
        MIXES.clear();
    }
}
