-- Hyprland configuration (modular)

require("programs")
require("monitors")
require("appearance")
require("input")
require("keybinds")
require("autostart")
require("windowrules")

-- Environment / theme (system-wide GTK settings are in /etc/gtk-3.0 and /etc/gtk-4.0)
hl.env("XCURSOR_THEME", "Bibata-Modern-Amber")
hl.env("XCURSOR_SIZE", "12")
hl.env("HYPRCURSOR_SIZE", "12")

-- GNOME-style title bars (hyprbars plugin).
-- The plugin has to be loaded before these keys exist, so this block is
-- skipped on the initial parse and applied when hyprpm loads the plugin.
if hl.plugin and hl.plugin.hyprbars then
    hl.config({
        plugin = {
            hyprbars = {
                enabled = true,
                bar_height = 40,
                bar_color = "rgba(2d2929f2)",
                ["col.text"] = "rgb(f4e4d6)",
                bar_title_enabled = true,
                bar_text_size = 14,
                bar_text_weight = "bold",
                bar_text_font = "Adwaita Sans",
                bar_text_align = "center",
                bar_padding = 10,
                bar_button_padding = 6,
                bar_buttons_alignment = "right",
                inactive_button_color = "rgba(ffffff0d)",
                on_double_click = "hyprctl dispatch fullscreen 1",
            },
        },
    })

    -- Buttons are placed right to left: close, then maximize.
    hl.plugin.hyprbars.add_button({
        bg_color = "rgba(ffffff1a)",
        fg_color = "rgb(f4e4d6)",
        size = 24,
        icon = "×",
        action = "hyprctl dispatch killactive",
    })

    hl.plugin.hyprbars.add_button({
        bg_color = "rgba(ffffff1a)",
        fg_color = "rgb(f4e4d6)",
        size = 24,
        icon = "□",
        action = "hyprctl dispatch fullscreen 1",
    })
end
