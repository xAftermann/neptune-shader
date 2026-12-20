/*
 * Neptune Shader
 * woldan wno91x xafterman xaeonn
 * Copyright 2026. All rights reserved.
 */
package woldan.neptuneaudio;

import net.minecraft.core.BlockPos;
import net.minecraft.core.registries.BuiltInRegistries;
import net.minecraft.tags.BlockTags;
import net.minecraft.util.Mth;
import net.minecraft.world.entity.Entity;
import net.minecraft.world.entity.item.FallingBlockEntity;
import net.minecraft.world.entity.item.ItemEntity;
import net.minecraft.world.entity.item.PrimedTnt;
import net.minecraft.world.entity.projectile.AbstractArrow;
import net.minecraft.world.entity.projectile.AbstractHurtingProjectile;
import net.minecraft.world.entity.projectile.ThrownTrident;
import net.minecraft.world.entity.vehicle.VehicleEntity;
import net.minecraft.world.item.ArmorItem;
import net.minecraft.world.item.ArmorMaterials;
import net.minecraft.world.item.BlockItem;
import net.minecraft.world.item.Item;
import net.minecraft.world.item.ItemStack;
import net.minecraft.world.item.TieredItem;
import net.minecraft.world.item.Tiers;
import net.minecraft.world.level.EmptyBlockGetter;
import net.minecraft.world.level.block.state.BlockState;

/** How heavy something sounds in water, 0 for a feather and 1 for an anvil. */
final class Weight {
    private static final String[] HEAVY = {"ingot", "raw_", "bucket", "netherite", "mace", "shears", "compass", "clock"};

    private Weight() {
    }

    static float of(Entity entity) {
        if (entity instanceof ItemEntity item) {
            return of(item.getItem());
        }
        if (entity instanceof FallingBlockEntity block) {
            return Math.min(1.0F, of(block.getBlockState()) + 0.25F);
        }
        if (entity instanceof VehicleEntity) {
            return 0.9F;
        }
        if (entity instanceof PrimedTnt) {
            return 0.75F;
        }
        if (entity instanceof ThrownTrident) {
            return 0.6F;
        }
        if (entity instanceof AbstractHurtingProjectile) {
            return 0.5F;
        }
        return entity instanceof AbstractArrow ? 0.22F : 0.16F;
    }

    private static float of(ItemStack stack) {
        // A full stack is a bit heavier than a single item
        float pile = 0.15F * Mth.log2(Math.max(1, stack.getCount())) / 6.0F;
        return Math.min(1.0F, of(stack.getItem()) + pile);
    }

    private static float of(Item item) {
        if (item instanceof BlockItem block) {
            return of(block.getBlock().defaultBlockState());
        }
        if (item instanceof TieredItem tool) {
            return tool.getTier() == Tiers.WOOD ? 0.3F : tool.getTier() == Tiers.STONE ? 0.5F : 0.65F;
        }
        if (item instanceof ArmorItem armor) {
            return armor.getMaterial() == ArmorMaterials.LEATHER ? 0.25F : 0.7F;
        }
        String name = BuiltInRegistries.ITEM.getKey(item).getPath();
        for (String part : HEAVY) {
            if (name.contains(part)) {
                return 0.6F;
            }
        }
        return 0.2F;
    }

    private static float of(BlockState state) {
        float hardness = state.getDestroySpeed(EmptyBlockGetter.INSTANCE, BlockPos.ZERO);
        if (hardness < 0.0F) {
            return 1.0F;
        }
        if (state.requiresCorrectToolForDrops()) {
            return 0.65F + 0.35F * Math.min(hardness / 5.0F, 1.0F);
        }
        if (state.is(BlockTags.LEAVES) || state.is(BlockTags.WOOL) || state.is(BlockTags.WOOL_CARPETS)) {
            return 0.08F;
        }
        if (state.is(BlockTags.MINEABLE_WITH_AXE)) {
            return 0.15F + 0.17F * Math.min(hardness / 2.0F, 1.0F);
        }
        if (state.is(BlockTags.MINEABLE_WITH_SHOVEL) || state.is(BlockTags.MINEABLE_WITH_PICKAXE)) {
            return 0.55F;
        }
        return 0.08F + 0.2F * Math.min(hardness, 1.0F);
    }
}
