/*
 * Neptune Shader
 * woldan wno91x xafterman xaeonn
 * Copyright 2026. All rights reserved.
 */
package woldan.neptuneaudio;

import org.lwjgl.openal.AL10;
import org.lwjgl.openal.AL11;
import org.lwjgl.openal.ALC10;
import org.lwjgl.openal.EXTEfx;

/** The own OpenAL filter and echo. Never created while Sound Physics Remastered is installed. */
public final class WaterFilter {
    private static volatile boolean ready;
    private static boolean echo;
    private static int direct;
    private static int send;
    private static int slot;

    private WaterFilter() {
    }

    /** Runs right after the game created its sound context, also after a change of the output device. */
    public static void setup() {
        ready = false;
        WaterAcoustics.clear();
        if (!WaterAcoustics.ownFilter()) {
            return;
        }
        long device = ALC10.alcGetContextsDevice(ALC10.alcGetCurrentContext());
        if (device == 0L || !ALC10.alcIsExtensionPresent(device, "ALC_EXT_EFX")) {
            NeptuneAudio.LOG.warn("This sound device has no EFX, water will not muffle sounds");
            return;
        }
        AL10.alGetError();
        direct = lowpass();
        send = lowpass();
        echo = ALC10.alcGetInteger(device, EXTEfx.ALC_MAX_AUXILIARY_SENDS) > 0;
        if (echo) {
            int effect = EXTEfx.alGenEffects();
            EXTEfx.alEffecti(effect, EXTEfx.AL_EFFECT_TYPE, EXTEfx.AL_EFFECT_REVERB);
            EXTEfx.alEffectf(effect, EXTEfx.AL_REVERB_DENSITY, 1.0F);
            EXTEfx.alEffectf(effect, EXTEfx.AL_REVERB_DIFFUSION, 0.9F);
            EXTEfx.alEffectf(effect, EXTEfx.AL_REVERB_GAIN, 0.45F);
            EXTEfx.alEffectf(effect, EXTEfx.AL_REVERB_GAINHF, 0.12F);
            EXTEfx.alEffectf(effect, EXTEfx.AL_REVERB_DECAY_TIME, 1.9F);
            EXTEfx.alEffectf(effect, EXTEfx.AL_REVERB_DECAY_HFRATIO, 0.25F);
            EXTEfx.alEffectf(effect, EXTEfx.AL_REVERB_REFLECTIONS_GAIN, 0.5F);
            EXTEfx.alEffectf(effect, EXTEfx.AL_REVERB_REFLECTIONS_DELAY, 0.01F);
            EXTEfx.alEffectf(effect, EXTEfx.AL_REVERB_LATE_REVERB_GAIN, 1.1F);
            EXTEfx.alEffectf(effect, EXTEfx.AL_REVERB_LATE_REVERB_DELAY, 0.025F);
            slot = EXTEfx.alGenAuxiliaryEffectSlots();
            EXTEfx.alAuxiliaryEffectSloti(slot, EXTEfx.AL_EFFECTSLOT_EFFECT, effect);
            // The slot keeps its own copy of the effect
            EXTEfx.alDeleteEffects(effect);
        }
        int error = AL10.alGetError();
        ready = error == AL10.AL_NO_ERROR;
        if (ready) {
            NeptuneAudio.LOG.info("Water filter ready, echo {}", echo ? "on" : "not supported");
        } else {
            NeptuneAudio.LOG.warn("Water filter is off, OpenAL error {}", error);
        }
    }

    /** The filters belong to the context and are gone with it. */
    public static void close() {
        ready = false;
        WaterAcoustics.clear();
    }

    private static int lowpass() {
        int filter = EXTEfx.alGenFilters();
        EXTEfx.alFilteri(filter, EXTEfx.AL_FILTER_TYPE, EXTEfx.AL_FILTER_LOWPASS);
        return filter;
    }

    // Sources copy the filter when it is attached, so one filter serves all of them
    static void apply(int source, WaterAcoustics.Mix mix) {
        if (!ready) {
            return;
        }
        if (mix.gain() >= 1.0F && mix.high() >= 1.0F) {
            AL10.alSourcei(source, EXTEfx.AL_DIRECT_FILTER, EXTEfx.AL_FILTER_NULL);
        } else {
            EXTEfx.alFilterf(direct, EXTEfx.AL_LOWPASS_GAIN, mix.gain());
            EXTEfx.alFilterf(direct, EXTEfx.AL_LOWPASS_GAINHF, mix.high());
            AL10.alSourcei(source, EXTEfx.AL_DIRECT_FILTER, direct);
        }
        if (echo) {
            if (mix.echo() > 0.0F) {
                EXTEfx.alFilterf(send, EXTEfx.AL_LOWPASS_GAIN, mix.echo());
                EXTEfx.alFilterf(send, EXTEfx.AL_LOWPASS_GAINHF, 0.3F);
                AL11.alSource3i(source, EXTEfx.AL_AUXILIARY_SEND_FILTER, slot, 0, send);
            } else {
                AL11.alSource3i(source, EXTEfx.AL_AUXILIARY_SEND_FILTER, EXTEfx.AL_EFFECTSLOT_NULL, 0, EXTEfx.AL_FILTER_NULL);
            }
        }
        // The game would report an open error as its own
        int error = AL10.alGetError();
        if (error != AL10.AL_NO_ERROR) {
            NeptuneAudio.LOG.debug("OpenAL error {} on source {}", error, source);
        }
    }
}
