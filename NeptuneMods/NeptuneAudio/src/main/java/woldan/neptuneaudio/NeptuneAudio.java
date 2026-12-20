/*
 * Neptune Shader
 * woldan wno91x xafterman xaeonn
 * Copyright 2026. All rights reserved.
 */
package woldan.neptuneaudio;

import net.fabricmc.api.ClientModInitializer;
import net.fabricmc.fabric.api.client.event.lifecycle.v1.ClientTickEvents;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;

public final class NeptuneAudio implements ClientModInitializer {
    public static final String ID = "neptuneaudio";
    public static final Logger LOG = LoggerFactory.getLogger("NeptuneAudio");

    @Override
    public void onInitializeClient() {
        Config.load();
        ClientTickEvents.END_CLIENT_TICK.register(WaterImpacts::tick);
        LOG.info("Water impacts {}, water acoustics {}", Config.impacts ? "on" : "off", WaterAcoustics.describe());
    }
}
