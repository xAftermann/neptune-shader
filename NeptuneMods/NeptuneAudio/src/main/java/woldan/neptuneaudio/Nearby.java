/*
 * Neptune Shader
 * woldan wno91x xafterman xaeonn
 * Copyright 2026. All rights reserved.
 */
package woldan.neptuneaudio;

import java.util.Arrays;
import java.util.function.Predicate;
import net.minecraft.client.Minecraft;
import net.minecraft.client.multiplayer.ClientLevel;
import net.minecraft.client.player.LocalPlayer;
import net.minecraft.core.SectionPos;
import net.minecraft.sounds.SoundSource;
import net.minecraft.world.level.block.BaseFireBlock;
import net.minecraft.world.level.block.Blocks;
import net.minecraft.world.level.block.CampfireBlock;
import net.minecraft.world.level.block.state.BlockState;
import net.minecraft.world.level.chunk.LevelChunk;
import net.minecraft.world.level.chunk.LevelChunkSection;
import net.minecraft.world.phys.Vec3;

/** Fires and portals around the listener, each kind heard as one voice at its nearest part. */
final class Nearby {
    private static final int SIDE = 3;
    private static final int SECTIONS = SIDE * SIDE * SIDE;
    private static final int PER_TICK = 3;

    private static final Loop CRACKLE = new Loop("fire.crackle", SoundSource.BLOCKS, true, true, 0.12F);
    private static final Loop ROAR = new Loop("fire.roar", SoundSource.BLOCKS, true, true, 0.12F);
    private static final Loop FAR = new Loop("portal.far", SoundSource.BLOCKS, true, true, 0.08F);
    private static final Loop NEAR = new Loop("portal.near", SoundSource.BLOCKS, true, true, 0.08F);
    private static final Loop BEND = new Loop("portal.enter", SoundSource.BLOCKS, false, false, 0.12F);

    private static final Field FIRES = new Field(14.0F, state -> state.getBlock() instanceof BaseFireBlock
            || state.getBlock() instanceof CampfireBlock && state.getValue(CampfireBlock.LIT));
    private static final Field PORTALS = new Field(24.0F, state -> state.is(Blocks.NETHER_PORTAL));
    private static ClientLevel world;
    private static int turn;

    /** The blocks of one kind in the 27 sections around the listener. */
    private static final class Field {
        private static final int MOST = 128;

        private final float range;
        private final Predicate<BlockState> wanted;
        private final long[] owner = new long[SECTIONS];
        private final int[] count = new int[SECTIONS];
        private final short[][] found = new short[SECTIONS][MOST];
        private float crowd;
        private Vec3 middle = Vec3.ZERO;

        private Field(float range, Predicate<BlockState> wanted) {
            this.range = range;
            this.wanted = wanted;
        }

        private void clear() {
            Arrays.fill(count, 0);
            crowd = 0.0F;
        }

        private void scan(int slot, long key, LevelChunkSection section) {
            owner[slot] = key;
            count[slot] = 0;
            // The palette answers for the whole section, most of them stop here
            if (section == null || section.hasOnlyAir() || !section.maybeHas(wanted)) {
                return;
            }
            for (int i = 0; i < 4096 && count[slot] < MOST; i++) {
                if (wanted.test(section.getBlockState(i & 15, i >> 8, i >> 4 & 15))) {
                    found[slot][count[slot]++] = (short) i;
                }
            }
        }

        /** Near blocks pull harder, so the voice stays at the closest one and glides between two. */
        private void gather(Vec3 ear) {
            double x = 0.0;
            double y = 0.0;
            double z = 0.0;
            double all = 0.0;
            crowd = 0.0F;
            for (int slot = 0; slot < SECTIONS; slot++) {
                SectionPos at = SectionPos.of(owner[slot]);
                for (int i = 0; i < count[slot]; i++) {
                    int block = found[slot][i];
                    double bx = at.minBlockX() + (block & 15) + 0.5;
                    double by = at.minBlockY() + (block >> 8 & 15) + 0.5;
                    double bz = at.minBlockZ() + (block >> 4 & 15) + 0.5;
                    double square = ear.distanceToSqr(bx, by, bz);
                    if (square < range * range) {
                        double pull = 1.0 / (square * square + 0.5);
                        x += bx * pull;
                        y += by * pull;
                        z += bz * pull;
                        all += pull;
                        crowd += 1.0F - (float) Math.sqrt(square) / range;
                    }
                }
            }
            if (all > 0.0) {
                middle = new Vec3(x / all, y / all, z / all);
            }
        }
    }

    private Nearby() {
    }

    static void tick(Minecraft game) {
        if (game.level != world) {
            world = game.level;
            FIRES.clear();
            PORTALS.clear();
        }
        if (world == null || game.player == null || game.isPaused()) {
            return;
        }
        Vec3 ear = game.gameRenderer.getMainCamera().getPosition();
        for (int i = 0; i < PER_TICK; i++) {
            scan(ear);
        }
        burn(ear);
        hum(game.player, ear);
    }

    private static void scan(Vec3 ear) {
        int slot = turn;
        turn = (turn + 1) % SECTIONS;
        int x = SectionPos.blockToSectionCoord(ear.x) + slot % SIDE - 1;
        int y = SectionPos.blockToSectionCoord(ear.y) + slot / SIDE % SIDE - 1;
        int z = SectionPos.blockToSectionCoord(ear.z) + slot / (SIDE * SIDE) - 1;
        LevelChunkSection section = null;
        int index = world.getSectionIndexFromSectionY(y);
        if (index >= 0 && index < world.getSectionsCount() && world.hasChunk(x, z)) {
            LevelChunk chunk = world.getChunk(x, z);
            section = chunk.getSection(index);
        }
        long key = SectionPos.asLong(x, y, z);
        if (Config.Toggle.FIRE.on()) {
            FIRES.scan(slot, key, section);
        }
        if (Config.Toggle.PORTAL.on()) {
            PORTALS.scan(slot, key, section);
        }
    }

    private static void burn(Vec3 ear) {
        float loud = 0.0F;
        if (Config.Toggle.FIRE.on()) {
            FIRES.gather(ear);
            loud = FIRES.crowd > 0.0F ? Config.Dial.FIRE.get() : 0.0F;
        }
        float many = 1.0F - (float) Math.exp(-FIRES.crowd / 3.0F);
        Vec3 at = FIRES.middle;
        CRACKLE.move(at.x, at.y, at.z);
        ROAR.move(at.x, at.y, at.z);
        CRACKLE.aim(loud * (0.4F + 0.35F * many));
        ROAR.aim(loud * (0.3F + 0.55F * many));
    }

    private static void hum(LocalPlayer player, Vec3 ear) {
        boolean on = Config.Toggle.PORTAL.on();
        float loud = 0.0F;
        if (on) {
            PORTALS.gather(ear);
            loud = PORTALS.crowd > 0.0F ? Config.Dial.PORTAL.get() : 0.0F;
        }
        Vec3 at = PORTALS.middle;
        FAR.move(at.x, at.y, at.z);
        NEAR.move(at.x, at.y, at.z);
        FAR.aim(loud * 0.38F);
        NEAR.aim(loud * 0.6F);
        // Whoever steps back out takes the bend with them
        boolean inside = player.spinningEffectIntensity > 0.0F
                && player.spinningEffectIntensity >= player.oSpinningEffectIntensity;
        BEND.aim(on && inside ? 0.7F * Config.Dial.PORTAL.get() : 0.0F);
    }

    /** The player stepped into a portal. */
    static void enter() {
        BEND.once(0.7F * Config.Dial.PORTAL.get());
    }
}
