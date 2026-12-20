/*
 * Neptune Shader
 * woldan wno91x xafterman xaeonn
 * Copyright 2026. All rights reserved.
 */
package woldan.neptuneaudio;

import net.minecraft.client.Minecraft;
import net.minecraft.client.player.LocalPlayer;
import net.minecraft.client.resources.sounds.SoundInstance;
import net.minecraft.core.BlockPos;
import net.minecraft.sounds.SoundEvent;
import net.minecraft.sounds.SoundSource;
import net.minecraft.tags.BlockTags;
import net.minecraft.tags.DamageTypeTags;
import net.minecraft.tags.FluidTags;
import net.minecraft.util.Mth;
import net.minecraft.world.damagesource.DamageSource;
import net.minecraft.world.damagesource.DamageTypes;
import net.minecraft.world.effect.MobEffects;
import net.minecraft.world.level.block.Blocks;
import net.minecraft.world.level.block.CampfireBlock;
import net.minecraft.world.level.block.state.BlockState;
import net.minecraft.world.phys.AABB;

/**
 * The own player hears what hurt them. The damage source of the client decides, and where a server only says
 * "generic", the blocks at the body, the last fall and the effects do.
 */
public final class HurtSounds {
    private static final int FALL_TICKS = 8;
    private static final int ARROW_TICKS = 10;

    /** layered keeps the sound of the game below the own one. */
    private enum Kind {
        FIRE("fire", false),
        LAVA("lava", false),
        THORN("thorn", false),
        FALL("fall", false),
        DROWN("drown", false),
        FREEZE("freeze", false),
        ARROW("arrow", false),
        LIGHTNING("lightning", true),
        BLAST("blast", true),
        POISON("poison", true),
        WITHER("wither", true),
        MAGIC("magic", true);

        private final SoundEvent event;
        private final boolean layered;

        Kind(String name, boolean layered) {
            this.event = Sounds.event("hurt." + name);
            this.layered = layered;
        }
    }

    private static LocalPlayer self;
    private static DamageSource source;
    private static boolean open;
    private static double lastY;
    private static double fallSpeed;
    private static int fallAge;
    private static int arrows;
    private static int arrowAge;

    private HurtSounds() {
    }

    /** Remembers what may explain the next hit. */
    static void tick(Minecraft game) {
        LocalPlayer player = game.player;
        if (player == null || game.isPaused()) {
            return;
        }
        if (player != self) {
            self = player;
            lastY = player.getY();
            fallSpeed = 0.0;
            fallAge = FALL_TICKS;
            arrows = player.getArrowCount();
            arrowAge = ARROW_TICKS;
        }
        double speed = lastY - player.getY();
        lastY = player.getY();
        fallAge++;
        // The hit arrives a few ticks after the landing, the fastest moment has to survive until then
        if (speed > 0.0 && speed < 5.0 && (speed >= fallSpeed || fallAge > FALL_TICKS)) {
            fallSpeed = speed;
            fallAge = 0;
        }
        arrowAge++;
        if (player.getArrowCount() > arrows) {
            arrowAge = 0;
        }
        arrows = player.getArrowCount();
    }

    /** The game is about to play the sound of this hit. */
    public static void begin(Object entity, DamageSource cause) {
        open = entity == Minecraft.getInstance().player;
        source = open ? cause : null;
    }

    public static void end() {
        open = false;
        source = null;
    }

    static boolean replace(LocalPlayer player, SoundInstance sound, String path) {
        boolean known = open;
        if (!known) {
            // Some servers send the sound by hand instead of the hit
            boolean here = path.startsWith("entity.player.hurt") && player.hurtTime > 0
                    && player.distanceToSqr(sound.getX(), sound.getY(), sound.getZ()) < 0.5;
            if (!here) {
                return false;
            }
        }
        // One hit, one sound
        open = false;
        Kind kind = known && source != null ? classify(player, source) : context(player);
        if (kind == null) {
            return false;
        }
        play(player, kind);
        return !kind.layered;
    }

    private static Kind classify(LocalPlayer player, DamageSource cause) {
        if (cause.is(DamageTypes.LAVA)) {
            return Kind.LAVA;
        }
        if (cause.is(DamageTypeTags.IS_LIGHTNING)) {
            return Kind.LIGHTNING;
        }
        if (cause.is(DamageTypeTags.IS_EXPLOSION) || cause.is(DamageTypes.SONIC_BOOM)) {
            return Kind.BLAST;
        }
        if (cause.is(DamageTypeTags.IS_FIRE)) {
            return player.isInLava() ? Kind.LAVA : Kind.FIRE;
        }
        if (cause.is(DamageTypes.CACTUS) || cause.is(DamageTypes.SWEET_BERRY_BUSH) || cause.is(DamageTypes.THORNS)) {
            return Kind.THORN;
        }
        if (cause.is(DamageTypeTags.IS_FALL) || cause.is(DamageTypes.FLY_INTO_WALL)
                || cause.is(DamageTypes.FALLING_ANVIL) || cause.is(DamageTypes.FALLING_BLOCK)
                || cause.is(DamageTypes.FALLING_STALACTITE)) {
            return Kind.FALL;
        }
        if (cause.is(DamageTypeTags.IS_DROWNING)) {
            return Kind.DROWN;
        }
        if (cause.is(DamageTypeTags.IS_FREEZING)) {
            return Kind.FREEZE;
        }
        if (cause.is(DamageTypes.WITHER) || cause.is(DamageTypes.WITHER_SKULL)) {
            return Kind.WITHER;
        }
        if (cause.is(DamageTypes.MAGIC) && cause.getEntity() == null && player.hasEffect(MobEffects.POISON)) {
            return Kind.POISON;
        }
        if (cause.is(DamageTypes.MAGIC) || cause.is(DamageTypes.INDIRECT_MAGIC) || cause.is(DamageTypes.DRAGON_BREATH)) {
            return Kind.MAGIC;
        }
        if (cause.is(DamageTypeTags.IS_PROJECTILE)) {
            return Kind.ARROW;
        }
        // Blows, hunger, the void and walls keep the sound of the game
        boolean clear = cause.getEntity() != null || cause.is(DamageTypes.STARVE) || cause.is(DamageTypes.IN_WALL)
                || cause.is(DamageTypes.CRAMMING) || cause.is(DamageTypes.DRY_OUT)
                || cause.is(DamageTypes.FELL_OUT_OF_WORLD) || cause.is(DamageTypes.OUTSIDE_BORDER)
                || cause.is(DamageTypes.GENERIC_KILL);
        return clear ? null : context(player);
    }

    /** Guesses from the surroundings, the surest signs first. */
    private static Kind context(LocalPlayer player) {
        boolean flame = false;
        boolean thorn = false;
        boolean powder = false;
        AABB body = player.getBoundingBox().inflate(0.07);
        for (BlockPos pos : BlockPos.betweenClosed(BlockPos.containing(body.minX, body.minY, body.minZ),
                BlockPos.containing(body.maxX, body.maxY, body.maxZ))) {
            BlockState state = player.level().getBlockState(pos);
            if (state.getFluidState().is(FluidTags.LAVA)) {
                return Kind.LAVA;
            }
            flame |= state.is(BlockTags.FIRE) || state.is(Blocks.MAGMA_BLOCK)
                    || state.is(BlockTags.CAMPFIRES) && state.getValue(CampfireBlock.LIT);
            thorn |= state.is(Blocks.CACTUS) || state.is(Blocks.SWEET_BERRY_BUSH);
            powder |= state.is(Blocks.POWDER_SNOW);
        }
        if (fallAge <= FALL_TICKS && fallSpeed > 0.6 && player.onGround()) {
            return Kind.FALL;
        }
        if (arrowAge <= ARROW_TICKS) {
            return Kind.ARROW;
        }
        if (flame) {
            return Kind.FIRE;
        }
        if (thorn) {
            return Kind.THORN;
        }
        if (player.getAirSupply() <= 0 && player.isUnderWater()) {
            return Kind.DROWN;
        }
        if (powder && player.isFullyFrozen()) {
            return Kind.FREEZE;
        }
        if (player.hasEffect(MobEffects.WITHER)) {
            return Kind.WITHER;
        }
        if (player.hasEffect(MobEffects.POISON)) {
            return Kind.POISON;
        }
        return player.isOnFire() ? Kind.FIRE : null;
    }

    private static void play(LocalPlayer player, Kind kind) {
        float volume = kind.layered ? 0.6F : 0.75F;
        float pitch = 1.0F;
        if (kind == Kind.FALL) {
            // Four blocks end at about 0.8 blocks per tick, twenty at about 1.6
            float hard = fallAge <= FALL_TICKS ? (float) Mth.clamp((fallSpeed - 0.65) / 1.1, 0.0, 1.0) : 0.4F;
            volume = 0.5F + 0.5F * hard;
            pitch = 1.16F - 0.3F * hard;
        }
        Sounds.at(kind.event, SoundSource.PLAYERS, volume * Config.Dial.DAMAGE.get(), pitch, player.getX(),
                player.getEyeY() - 0.3, player.getZ(), 0);
    }
}
