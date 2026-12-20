/*
 * Neptune Shader
 * woldan wno91x xafterman xaeonn
 * Copyright 2026. All rights reserved.
 */
package woldan.neptuneaudio;

import java.util.ArrayList;
import java.util.List;
import net.minecraft.client.Minecraft;
import net.minecraft.client.ParticleStatus;
import net.minecraft.client.multiplayer.ClientLevel;
import net.minecraft.client.particle.Particle;
import net.minecraft.core.particles.BlockParticleOption;
import net.minecraft.core.particles.ParticleOptions;
import net.minecraft.core.particles.ParticleTypes;
import net.minecraft.util.Mth;
import net.minecraft.util.RandomSource;
import net.minecraft.world.level.block.state.BlockState;

/** Splashes, bubbles and sparks made of the particles that the game already has. */
final class Foam {
    private static final int MOST = 24;
    private static final List<Plume> PLUMES = new ArrayList<>();

    /** Air that rises for a while after something heavy went down. */
    private static final class Plume {
        private final double x;
        private final double surface;
        private final double z;
        private final float power;
        private final float width;
        private final int life;
        private int age;

        private Plume(double x, double surface, double z, float power, float width) {
            this.x = x;
            this.surface = surface;
            this.z = z;
            this.power = power;
            this.width = width;
            this.life = 8 + Math.round(26.0F * power);
        }
    }

    private Foam() {
    }

    /** Throws water up. power runs from 0 to 1, width is the radius in blocks. */
    static void splash(ClientLevel level, double x, double surface, double z, float power, float width) {
        RandomSource random = level.getRandom();
        int drops = amount(8.0F + 70.0F * power);
        for (int i = 0; i < drops; i++) {
            double turn = random.nextDouble() * Mth.TWO_PI;
            double far = width * Math.sqrt(random.nextDouble());
            double out = (0.04 + 0.16 * power) * (0.4 + random.nextDouble());
            double up = (0.12 + 0.42 * power) * (0.35 + 0.65 * random.nextDouble());
            Particle drop = spawn(ParticleTypes.SPLASH, x + Math.cos(turn) * far, surface + 0.08,
                    z + Math.sin(turn) * far);
            if (drop != null) {
                drop.setParticleSpeed(Math.cos(turn) * out, up, Math.sin(turn) * out);
            }
        }
    }

    static void plume(double x, double surface, double z, float power, float width) {
        if (PLUMES.size() >= MOST) {
            PLUMES.remove(0);
        }
        PLUMES.add(new Plume(x, surface, z, power, width));
    }

    /** Grains that drift away in the water. */
    static void cloud(ClientLevel level, double x, double surface, double z, BlockState state) {
        RandomSource random = level.getRandom();
        BlockParticleOption dust = new BlockParticleOption(ParticleTypes.FALLING_DUST, state);
        int grains = amount(26.0F);
        for (int i = 0; i < grains; i++) {
            spawn(dust, x + (random.nextDouble() - 0.5) * 1.3, surface - 0.1 - random.nextDouble() * 0.9,
                    z + (random.nextDouble() - 0.5) * 1.3);
        }
    }

    /** Bright, very small sparks that are gone within half a second. */
    static void sparks(ClientLevel level, double x, double y, double z) {
        RandomSource random = level.getRandom();
        int count = amount(16.0F + random.nextInt(8));
        for (int i = 0; i < count; i++) {
            Particle spark = spawn(ParticleTypes.FIREWORK, x, y, z);
            if (spark == null) {
                continue;
            }
            double turn = random.nextDouble() * Mth.TWO_PI;
            double out = 0.07 + 0.2 * random.nextDouble();
            spark.setParticleSpeed(Math.cos(turn) * out, 0.06 + 0.24 * random.nextDouble(), Math.sin(turn) * out);
            spark.scale(0.36F + 0.34F * random.nextFloat());
            float heat = random.nextFloat();
            spark.setColor(1.0F, 0.62F + 0.36F * heat, 0.18F + 0.6F * heat * heat);
            spark.setLifetime(5 + random.nextInt(8));
        }
    }

    static void tick(ClientLevel level) {
        PLUMES.removeIf(p -> p.age >= p.life);
        RandomSource random = level.getRandom();
        for (Plume plume : PLUMES) {
            float left = 1.0F - (float) plume.age / plume.life;
            double deep = Math.min(0.3 + plume.age * 0.22, 1.0 + 3.0 * plume.power);
            int count = amount(1.0F + 9.0F * plume.power * left);
            for (int i = 0; i < count; i++) {
                double x = plume.x + random.nextGaussian() * plume.width * 0.5;
                double y = plume.surface - 0.15 - random.nextDouble() * deep;
                double z = plume.z + random.nextGaussian() * plume.width * 0.5;
                if (Water.depth(level, x, y, z) > 0.0F) {
                    spawn(random.nextInt(3) == 0 ? ParticleTypes.BUBBLE : ParticleTypes.BUBBLE_COLUMN_UP, x, y, z);
                }
            }
            plume.age++;
        }
    }

    static void clear() {
        PLUMES.clear();
    }

    private static int amount(float count) {
        ParticleStatus status = Minecraft.getInstance().options.particles().get();
        float share = status == ParticleStatus.ALL ? 1.0F : status == ParticleStatus.DECREASED ? 0.45F : 0.12F;
        return Math.round(count * share);
    }

    private static Particle spawn(ParticleOptions type, double x, double y, double z) {
        return Minecraft.getInstance().particleEngine.createParticle(type, x, y, z, 0.0, 0.0, 0.0);
    }
}
