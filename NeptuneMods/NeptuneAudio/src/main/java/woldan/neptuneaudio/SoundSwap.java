/*
 * Neptune Shader
 * woldan wno91x xafterman xaeonn
 * Copyright 2026. All rights reserved.
 */
package woldan.neptuneaudio;

import net.minecraft.client.Minecraft;
import net.minecraft.client.resources.sounds.SoundInstance;
import net.minecraft.sounds.SoundEvent;
import net.minecraft.sounds.SoundSource;
import net.minecraft.world.phys.HitResult;
import net.minecraft.world.phys.Vec3;

/** Puts own sounds in the place of a few sounds of the game. */
public final class SoundSwap {
    private static final SoundEvent STRIKE = Sounds.event("fire.strike");
    private static final SoundEvent WHOOSH = Sounds.event("fire.whoosh");
    private static final SoundEvent TRAVEL = Sounds.event("portal.travel");

    private SoundSwap() {
    }

    /** Client thread, before the game looks at the sound. True drops the sound of the game. */
    public static boolean replace(SoundInstance sound) {
        Minecraft game = Minecraft.getInstance();
        if (game.level == null || game.player == null || !"minecraft".equals(sound.getLocation().getNamespace())) {
            return false;
        }
        String path = sound.getLocation().getPath();
        return switch (path) {
            case "item.flintandsteel.use" -> {
                if (!Config.Toggle.FLINT.on()) {
                    yield false;
                }
                strike(game, sound);
                yield true;
            }
            case "block.portal.ambient" -> Config.Toggle.PORTAL.on();
            case "block.portal.trigger" -> {
                if (!Config.Toggle.PORTAL.on()) {
                    yield false;
                }
                Nearby.enter();
                yield true;
            }
            case "block.portal.travel" -> {
                if (!Config.Toggle.PORTAL.on()) {
                    yield false;
                }
                Sounds.inEar(TRAVEL, SoundSource.BLOCKS, 0.6F * Config.Dial.PORTAL.get(), 1.0F);
                yield true;
            }
            default -> Config.Toggle.DAMAGE.on() && HurtSounds.replace(game.player, sound, path);
        };
    }

    private static void strike(Minecraft game, SoundInstance sound) {
        double x = sound.getX();
        double y = sound.getY();
        double z = sound.getZ();
        float loud = Config.Dial.FIRE.get();
        Sounds.at(STRIKE, SoundSource.BLOCKS, 0.85F * loud, 1.0F, x, y, z, 0);
        Sounds.at(WHOOSH, SoundSource.BLOCKS, 0.75F * loud, 1.0F, x, y, z, 2);

        // The sound sits in the middle of the new flame, the own hand struck the face that the crosshair is on
        Vec3 spot = new Vec3(x, y - 0.42, z);
        HitResult aim = game.hitResult;
        if (aim != null && aim.getType() != HitResult.Type.MISS && aim.getLocation().distanceToSqr(x, y, z) < 1.2) {
            spot = aim.getLocation();
        }
        Foam.sparks(game.level, spot.x, spot.y + 0.04, spot.z);
    }
}
