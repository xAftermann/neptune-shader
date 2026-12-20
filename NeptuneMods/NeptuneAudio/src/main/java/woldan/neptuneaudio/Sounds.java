/*
 * Neptune Shader
 * woldan wno91x xafterman xaeonn
 * Copyright 2026. All rights reserved.
 */
package woldan.neptuneaudio;

import net.minecraft.client.Minecraft;
import net.minecraft.client.resources.sounds.SimpleSoundInstance;
import net.minecraft.client.resources.sounds.SoundInstance;
import net.minecraft.resources.ResourceLocation;
import net.minecraft.sounds.SoundEvent;
import net.minecraft.sounds.SoundSource;
import net.minecraft.util.Mth;
import net.minecraft.util.RandomSource;

/** Plays the sounds of this mod. Only call this from the client thread. */
final class Sounds {
    private static final RandomSource RANDOM = RandomSource.create();

    private Sounds() {
    }

    /** Events are played by id and never registered, so the registry of a server still matches. */
    static SoundEvent event(String path) {
        return SoundEvent.createVariableRangeEvent(ResourceLocation.fromNamespaceAndPath(NeptuneAudio.ID, path));
    }

    static void at(SoundEvent event, SoundSource source, float volume, float pitch, double x, double y, double z,
            int delay) {
        float loud = Mth.clamp(volume, 0.0F, 1.0F);
        if (loud > 0.0F) {
            start(new SimpleSoundInstance(event, source, loud, vary(pitch), RandomSource.create(RANDOM.nextLong()),
                    x, y, z), delay);
        }
    }

    /** Sticks to the listener. */
    static void inEar(SoundEvent event, SoundSource source, float volume, float pitch) {
        float loud = Mth.clamp(volume, 0.0F, 1.0F);
        if (loud > 0.0F) {
            start(new SimpleSoundInstance(event.getLocation(), source, loud, vary(pitch),
                    RandomSource.create(RANDOM.nextLong()), false, 0, SoundInstance.Attenuation.NONE, 0.0, 0.0, 0.0,
                    true), 0);
        }
    }

    private static float vary(float pitch) {
        return Mth.clamp(pitch * (0.94F + 0.12F * RANDOM.nextFloat()), 0.5F, 2.0F);
    }

    private static void start(SoundInstance sound, int delay) {
        if (delay > 0) {
            Minecraft.getInstance().getSoundManager().playDelayed(sound, delay);
        } else {
            Minecraft.getInstance().getSoundManager().play(sound);
        }
    }
}
