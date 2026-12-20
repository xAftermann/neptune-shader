/*
 * Neptune Shader
 * woldan wno91x xafterman xaeonn
 * Copyright 2026. All rights reserved.
 */
package woldan.neptuneaudio;

import net.fabricmc.api.ClientModInitializer;
import net.fabricmc.fabric.api.client.event.lifecycle.v1.ClientTickEvents;
import net.fabricmc.fabric.api.client.rendering.v1.WorldRenderEvents;
import net.minecraft.client.Minecraft;
import net.minecraft.client.multiplayer.ClientLevel;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;

public final class NeptuneAudio implements ClientModInitializer {
    public static final String ID = "neptuneaudio";
    public static final Logger LOG = LoggerFactory.getLogger("NeptuneAudio");

    private static ClientLevel world;

    @Override
    public void onInitializeClient() {
        Config.load();
        ClientTickEvents.END_CLIENT_TICK.register(NeptuneAudio::tick);
        WorldRenderEvents.BEFORE_DEBUG_RENDER.register(Footprints::render);
        SettingsScreen.register();
        LOG.info("Water acoustics {}", WaterAcoustics.describe());
    }

    private static void tick(Minecraft game) {
        Config.tick();
        HurtSounds.tick(game);
        WaterImpacts.tick(game);
        Dive.tick(game);
        SeaAmbience.tick(game);
        Nearby.tick(game);
        Footprints.tick(game);
        if (game.level != world) {
            world = game.level;
            Foam.clear();
        }
        if (world != null && !game.isPaused()) {
            Foam.tick(world);
        }
    }
}
