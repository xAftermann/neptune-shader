/*
 * Neptune Shader
 * woldan wno91x xafterman xaeonn
 * Copyright 2026. All rights reserved.
 */
package woldan.neptuneaudio.mixin;

import org.spongepowered.asm.mixin.Mixin;
import org.spongepowered.asm.mixin.Pseudo;
import org.spongepowered.asm.mixin.injection.At;
import org.spongepowered.asm.mixin.injection.ModifyVariable;
import woldan.neptuneaudio.WaterAcoustics;

/** Adjusts the two values of the direct sound before Sound Physics Remastered sets them. Skipped without that mod. */
@Pseudo
@Mixin(targets = "com.sonicether.soundphysics.SoundPhysics", remap = false)
abstract class SoundPhysicsMixin {
    @ModifyVariable(method = "setEnvironment", at = @At("HEAD"), index = 9, argsOnly = true, require = 0, remap = false)
    private static float neptune$high(float high, int source) {
        return WaterAcoustics.tunedHigh(source, high);
    }

    @ModifyVariable(method = "setEnvironment", at = @At("HEAD"), index = 10, argsOnly = true, require = 0, remap = false)
    private static float neptune$gain(float gain, int source) {
        return WaterAcoustics.tunedGain(source, gain);
    }
}
