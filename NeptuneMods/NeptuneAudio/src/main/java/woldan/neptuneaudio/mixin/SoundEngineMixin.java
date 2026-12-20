/*
 * Neptune Shader
 * woldan wno91x xafterman xaeonn
 * Copyright 2026. All rights reserved.
 */
package woldan.neptuneaudio.mixin;

import java.util.Map;
import net.minecraft.client.resources.sounds.SoundInstance;
import net.minecraft.client.sounds.ChannelAccess;
import net.minecraft.client.sounds.SoundEngine;
import org.spongepowered.asm.mixin.Final;
import org.spongepowered.asm.mixin.Mixin;
import org.spongepowered.asm.mixin.Shadow;
import org.spongepowered.asm.mixin.injection.At;
import org.spongepowered.asm.mixin.injection.Inject;
import org.spongepowered.asm.mixin.injection.callback.CallbackInfo;
import woldan.neptuneaudio.SoundSwap;
import woldan.neptuneaudio.WaterAcoustics;

@Mixin(SoundEngine.class)
abstract class SoundEngineMixin {
    @Shadow
    @Final
    private Map<SoundInstance, ChannelAccess.ChannelHandle> instanceToChannel;

    @Shadow
    private int tickCount;

    @Inject(method = "play", at = @At("HEAD"), cancellable = true)
    private void neptune$replace(SoundInstance sound, CallbackInfo ci) {
        if (SoundSwap.replace(sound)) {
            ci.cancel();
        }
    }

    // Before the game fills the channel, so the very first sample is already muffled
    @Inject(method = "play", at = @At(value = "INVOKE", ordinal = 0,
            target = "Lnet/minecraft/client/sounds/ChannelAccess$ChannelHandle;execute(Ljava/util/function/Consumer;)V"))
    private void neptune$start(SoundInstance sound, CallbackInfo ci) {
        WaterAcoustics.update(sound, instanceToChannel.get(sound), true);
    }

    @Inject(method = "tickNonPaused", at = @At("TAIL"))
    private void neptune$follow(CallbackInfo ci) {
        if (tickCount % 2 == 0) {
            instanceToChannel.forEach((sound, handle) -> WaterAcoustics.update(sound, handle, false));
        }
    }
}
