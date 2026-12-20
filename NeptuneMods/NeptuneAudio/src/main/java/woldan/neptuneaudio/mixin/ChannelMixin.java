/*
 * Neptune Shader
 * woldan wno91x xafterman xaeonn
 * Copyright 2026. All rights reserved.
 */
package woldan.neptuneaudio.mixin;

import com.mojang.blaze3d.audio.Channel;
import org.spongepowered.asm.mixin.Final;
import org.spongepowered.asm.mixin.Mixin;
import org.spongepowered.asm.mixin.Shadow;
import org.spongepowered.asm.mixin.injection.At;
import org.spongepowered.asm.mixin.injection.Inject;
import org.spongepowered.asm.mixin.injection.callback.CallbackInfo;
import woldan.neptuneaudio.WaterAcoustics;

@Mixin(Channel.class)
abstract class ChannelMixin {
    @Shadow
    @Final
    private int source;

    // OpenAL hands out the same numbers again
    @Inject(method = "destroy", at = @At("HEAD"))
    private void neptune$forget(CallbackInfo ci) {
        WaterAcoustics.forget(source);
    }
}
