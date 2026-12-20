/*
 * Neptune Shader
 * woldan wno91x xafterman xaeonn
 * Copyright 2026. All rights reserved.
 */
package woldan.neptuneaudio;

import net.minecraft.core.BlockPos;
import net.minecraft.tags.FluidTags;
import net.minecraft.util.Mth;
import net.minecraft.world.level.Level;
import net.minecraft.world.level.material.FluidState;

/** Reads the water of the loaded world. Only call this from the client thread. */
public final class Water {
    public static final int DEEP = 12;

    private Water() {
    }

    /** Distance from the point up to the surface, 0 outside of water, at most DEEP. */
    public static float depth(Level level, double x, double y, double z) {
        BlockPos.MutableBlockPos pos = new BlockPos.MutableBlockPos(Mth.floor(x), Mth.floor(y), Mth.floor(z));
        double top = top(level, pos);
        if (y >= top) {
            return 0.0F;
        }
        while (top - y < DEEP) {
            pos.move(0, 1, 0);
            double next = top(level, pos);
            if (next == Double.NEGATIVE_INFINITY) {
                break;
            }
            top = next;
        }
        return (float) Math.min(top - y, DEEP);
    }

    private static double top(Level level, BlockPos pos) {
        FluidState fluid = level.getFluidState(pos);
        return fluid.is(FluidTags.WATER) ? pos.getY() + fluid.getHeight(level, pos) : Double.NEGATIVE_INFINITY;
    }
}
