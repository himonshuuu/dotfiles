.pragma library

// Curated because Hyprland's Lua bind metadata exposes dispatcher indices
// rather than command text. Keep this in sync with hypr/keybinds.lua.
var groups = [
    {
        title: "Launcher & system",
        items: [
            { keys: "SUPER + A", label: "App grid" },
            { keys: "SUPER + S", label: "Quick settings" },
            { keys: "SUPER + N", label: "Notifications" },
            { keys: "SUPER + M", label: "Power menu" },
            { keys: "SUPER + O", label: "Window overview" },
            { keys: "SUPER + V", label: "Clipboard history" },
            { keys: "SUPER + /", label: "Keyboard shortcuts" }
        ]
    },
    {
        title: "Windows",
        items: [
            { keys: "SUPER + Q", label: "Close window" },
            { keys: "SUPER + T", label: "Terminal" },
            { keys: "SUPER + E", label: "File manager" },
            { keys: "SUPER + W", label: "Toggle floating" },
            { keys: "SUPER + P", label: "Toggle pseudo-tile" },
            { keys: "SUPER + J", label: "Toggle split" },
            { keys: "SUPER + G", label: "Toggle private window" },
            { keys: "SUPER + arrows", label: "Focus direction" },
            { keys: "SUPER + drag", label: "Move window" },
            { keys: "SUPER + right-drag", label: "Resize window" }
        ]
    },
    {
        title: "Workspaces",
        items: [
            { keys: "SUPER + 1…0", label: "Focus workspace" },
            { keys: "SUPER + SHIFT + 1…0", label: "Move window to workspace" },
            { keys: "SUPER + wheel", label: "Previous / next workspace" },
            { keys: "SUPER + Tab", label: "Window switcher" }
        ]
    },
    {
        title: "Capture",
        items: [
            { keys: "SUPER + SHIFT + P", label: "Screenshot region" },
            { keys: "SUPER + SHIFT + W", label: "Wallpaper picker" },
            { keys: "SUPER + ALT + N", label: "Random wallpaper" }
        ]
    },
    {
        title: "Media & display",
        items: [
            { keys: "XF86 Volume", label: "Volume up / down" },
            { keys: "XF86 Mute", label: "Mute output" },
            { keys: "XF86 Mic Mute", label: "Mute microphone" },
            { keys: "XF86 Brightness", label: "Brightness up / down" }
        ]
    }
];
