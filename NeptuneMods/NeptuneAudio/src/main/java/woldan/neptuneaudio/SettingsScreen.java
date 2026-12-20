/*
 * Neptune Shader
 * woldan wno91x xafterman xaeonn
 * Copyright 2026. All rights reserved.
 */
package woldan.neptuneaudio;

import net.fabricmc.fabric.api.client.screen.v1.ScreenEvents;
import net.fabricmc.fabric.api.client.screen.v1.Screens;
import net.minecraft.client.gui.GuiGraphics;
import net.minecraft.client.gui.components.AbstractSliderButton;
import net.minecraft.client.gui.components.Button;
import net.minecraft.client.gui.components.CycleButton;
import net.minecraft.client.gui.screens.Screen;
import net.minecraft.client.gui.screens.options.SoundOptionsScreen;
import net.minecraft.network.chat.CommonComponents;
import net.minecraft.network.chat.Component;

/** Switches and volumes, opened from the music and sound options of the game. */
final class SettingsScreen extends Screen {
    private static final int WIDE = 150;
    private static final int ROW = 22;

    private final Screen before;

    private SettingsScreen(Screen before) {
        super(Component.literal("NeptuneAudio"));
        this.before = before;
    }

    static void register() {
        ScreenEvents.AFTER_INIT.register((game, screen, width, height) -> {
            if (screen instanceof SoundOptionsScreen) {
                Screens.getButtons(screen).add(Button.builder(Component.literal("NeptuneAudio"),
                        b -> game.setScreen(new SettingsScreen(screen))).bounds(width - 96, 6, 90, 20).build());
            }
        });
    }

    @Override
    protected void init() {
        int i = 0;
        for (Config.Toggle toggle : Config.Toggle.values()) {
            addRenderableWidget(CycleButton.onOffBuilder(toggle.on()).create(x(i), y(i), WIDE, 20, name(toggle.key),
                    (button, on) -> toggle.set(on)));
            i++;
        }
        for (Config.Dial dial : Config.Dial.values()) {
            addRenderableWidget(new Slider(x(i), y(i), dial));
            i++;
        }
        addRenderableWidget(Button.builder(CommonComponents.GUI_DONE, b -> onClose())
                .bounds(width / 2 - 100, Math.min(y(i + 1) + 8, height - 24), 200, 20).build());
    }

    private int x(int i) {
        return width / 2 + (i % 2 == 0 ? -WIDE - 4 : 4);
    }

    private int y(int i) {
        return Math.max(26, height / 2 - 104) + i / 2 * ROW;
    }

    private static Component name(String key) {
        return Component.translatable("options.neptuneaudio." + key);
    }

    @Override
    public void render(GuiGraphics graphics, int mouseX, int mouseY, float delta) {
        super.render(graphics, mouseX, mouseY, delta);
        graphics.drawCenteredString(font, title, width / 2, Math.max(26, height / 2 - 104) - 16, 0xFFFFFF);
    }

    @Override
    public void onClose() {
        minecraft.setScreen(before);
    }

    @Override
    public void removed() {
        Config.save();
    }

    private static final class Slider extends AbstractSliderButton {
        private final Config.Dial dial;

        private Slider(int x, int y, Config.Dial dial) {
            super(x, y, WIDE, 20, Component.empty(), (dial.get() - dial.min) / (dial.max - dial.min));
            this.dial = dial;
            updateMessage();
        }

        @Override
        protected void updateMessage() {
            String text = dial == Config.Dial.PRINTS ? Math.round(dial.get()) + " s"
                    : Math.round(dial.get() * 100.0F) + " %";
            setMessage(CommonComponents.optionNameValue(name(dial.key), Component.literal(text)));
        }

        @Override
        protected void applyValue() {
            float raw = dial.min + (float) value * (dial.max - dial.min);
            // Whole seconds and steps of five percent
            dial.set(dial == Config.Dial.PRINTS ? Math.round(raw) : Math.round(raw * 20.0F) / 20.0F);
        }
    }
}
