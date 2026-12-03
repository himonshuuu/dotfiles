-- Autostart (add your own daemons/apps here)
hl.on("hyprland.start", function()
    -- Load plugins enabled with hyprpm (hyprbars). Loading the plugin also
    -- re-parses the config so its plugin block can apply.
    hl.exec_cmd("hyprpm reload")
    hl.exec_cmd("gnome-keyring-daemon --start --components=secrets,pkcs11,ssh")
    -- notifications + wallpaper are quickshell components, no daemon here
    hl.exec_cmd("quickshell")
end)
