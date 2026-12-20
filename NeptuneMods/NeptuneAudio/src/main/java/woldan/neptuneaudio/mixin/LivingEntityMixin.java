/*
 * Neptune Shader
 * woldan wno91x xafterman xaeonn
 * Copyright 2026. All rights reserved.
 */
package woldan.neptuneaudio.mixin;

import net.minecraft.world.damagesource.DamageSource;
import net.minecraft.world.entity.LivingEntity;
import org.spongepowered.asm.mixin.Mixin;
import org.spongepowered.asm.mixin.injection.At;
import org.spongepowered.asm.mixin.injection.Inject;
import org.spongepowered.asm.mixin.injection.callback.CallbackInfo;
import woldan.neptuneaudio.HurtSounds;

/** Runs when the client hears of a hit, the only place where it knows the cause. */
@Mixin(LivingEntity.class)
abstract class LivingEntityMixin {
    @Inject(method = "handleDamageEvent", at = @At("HEAD"))
    private void neptune$begin(DamageSource source, CallbackInfo ci) {
        HurtSounds.begin(this, source);
    }

    @Inject(method = "handleDamageEvent", at = @At("RETURN"))
    private void neptune$end(DamageSource source, CallbackInfo ci) {
        HurtSounds.end();
    }
}
