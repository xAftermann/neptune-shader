/*
 * Neptune Shader
 * woldan wno91x xafterman xaeonn
 * Copyright 2026. All rights reserved.
 */
package woldan.neptuneaudio.mixin;

import com.mojang.blaze3d.audio.Library;
import org.spongepowered.asm.mixin.Mixin;
import org.spongepowered.asm.mixin.injection.At;
import org.spongepowered.asm.mixin.injection.Inject;
import org.spongepowered.asm.mixin.injection.callback.CallbackInfo;
import woldan.neptuneaudio.WaterFilter;

@Mixin(Library.class)
abstract class LibraryMixin {
    @Inject(method = "init", at = @At("TAIL"))
    private void neptune$setup(CallbackInfo ci) {
        WaterFilter.setup();
    }

    @Inject(method = "cleanup", at = @At("HEAD"))
    private void neptune$close(CallbackInfo ci) {
        WaterFilter.close();
    }
}
