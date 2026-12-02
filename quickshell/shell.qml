//@ pragma IconTheme Tela-circle-blue-dark
import QtQuick
import Quickshell
import "services/notifications" as NotifService
import "services/power" as Power
import "services/apps" as Apps
import "services/media" as Media
import "services/network" as Network
import "services/calendar" as CalendarService
import "services/clipboard" as ClipboardService
import "services/activity" as Activity
import "services/audio" as Audio
import "services/display" as Display
import "services/wallpaper" as WallpaperService
import "services/screenshot" as Shot
import "services/bluetooth" as BluetoothService
import "services/polkit" as Polkit
import "components/bar" as Bar
import "components/osd" as Osd
import "components/notifications" as Notifications
import "services/switcher" as Switcher
import "components/launcher" as Launcher
import "components/switcher" as SwitcherUi
import "components/powermenu" as PowerMenu
import "components/lockscreen" as LockScreen
import "components/wallpaper" as Wallpaper
import "components/screenshot" as Screenshot
import "components/quicksettings" as QuickSettings
import "components/calendar" as CalendarUi
import "components/cheatsheet" as CheatsheetUi
import "components/overview" as OverviewUi
import "components/clipboard" as ClipboardUi
import "components/polkit" as PolkitUi

ShellRoot {
    // background logic - created once, shared by every screen
    Power.Notifier {}
    Power.Battery { id: batteryService }
    Power.Session { id: sessionService }
    Power.Caffeine { id: caffeineService }
    Power.Profiles { id: profilesService }
    Power.Updates { id: updatesService }
    Media.Player { id: mediaService }
    Network.Network { id: netService }
    Network.Wifi { id: wifiService }
    CalendarService.Events { id: calendarEvents }
    ClipboardService.Clipboard { id: clipboardService }
    Activity.Activity { id: activityService }
    Apps.Running { id: appsService }
    Apps.Catalog { id: catalogService }
    Apps.Files { id: filesService }
    Switcher.Switcher { id: switcherService; apps: appsService }

    // qs ipc call switcher <open|next|prev|confirm|cancel|info>
    Switcher.Ipc { sw: switcherService }
    Audio.Volume { id: volumeService }
    Audio.Devices { id: audioDevicesService }
    Display.Brightness { id: brightnessService }
    Display.NightLight { id: nightLightService }
    Display.Monitors { id: monitorsService }

    NotifService.NotificationCenter { id: notifCenter }

    // qs ipc call notifcenter <info|dump|invokeFirst|dismissAll|clearHistory>
    NotifService.Ipc { center: notifCenter }

    // the wallpaper replaces awww-daemon: quickshell draws its own background
    WallpaperService.Wallpaper { id: wallpaperService }

    // qs ipc call wallpaper <random|info>
    WallpaperService.Ipc { wallpaper: wallpaperService }

    // region screenshot - replaces the grim/slurp/wl-copy/notify-send bash line
    Shot.Shutter { id: shutterService }
    Shot.Recorder { id: recorderService }

    // qs ipc call screenshot <pick|full|info>
    Shot.Ipc { shutter: shutterService }

    // bluetooth adapter + devices - replaces blueman-manager
    BluetoothService.Bluetooth { id: bluetoothService }

    // qs ipc call bluetooth info
    BluetoothService.Ipc { bt: bluetoothService }

    // qs ipc call network <info>
    Network.Ipc { net: netService; wifi: wifiService }

    // qs ipc call activity <info>
    Activity.Ipc { activity: activityService }

    // polkit auth agent - registering is all this does; pkexec finds us
    Polkit.Agent { id: polkitService }

    // qs ipc call polkit <info>
    Polkit.Ipc { agent: polkitService }

    // one lock surface per output, owned at the shell root rather than per
    // screen - the session-lock protocol already covers every monitor
    // LockScreen.LockScreen { session: sessionService }

    Variants {
        model: Quickshell.screens
        Scope {
            id: v
            property var modelData

            // background layer - sits under every other surface
            Wallpaper.Backdrop {
                screen: v.modelData
                wallpaper: wallpaperService
            }

            // qs ipc call screenshot <pick|full|info>
            Screenshot.RegionPicker {
                screen: v.modelData
                shutter: shutterService
            }

            // same drag overlay, but the selection starts a recording
            Screenshot.RegionPicker {
                screen: v.modelData
                shutter: recorderService
            }

            Notifications.NotifViewer {
                id: notifViewer
                screen: v.modelData
                center: notifCenter
            }

            Notifications.PopupStack {
                screen: v.modelData
                notifications: notifCenter.popups
                rightGap: notifViewer.isOpen ? notifViewer.implicitWidth : 0
            }

            Bar.Bar {
                screen: v.modelData
                toggleNotif: function() {
                    calendarPopup.close();
                    cheatsheetPopup.close();
                    quickSettings.open("notifications");
                }
                openPowerMenu: function() {
                    calendarPopup.close();
                    cheatsheetPopup.close();
                    powerMenu.open();
                }
                toggleCalendar: function() {
                    quickSettings.close();
                    cheatsheetPopup.close();
                    calendarPopup.toggle();
                }
                apps: appsService
                media: mediaService
                battery: batteryService
                bluetooth: bluetoothService
                wifi: wifiService
                net: netService
                notifications: notifCenter
                updates: updatesService
                profiles: profilesService
                recorder: recorderService
                activity: activityService
                openQuickSettings: function(section) {
                    calendarPopup.close();
                    cheatsheetPopup.close();
                    quickSettings.open(section);
                }
            }

            // hover card over the center player
            Bar.MediaCard {
                screen: v.modelData
                media: mediaService
            }

            Osd.Osd {
                screen: v.modelData
                volume: volumeService
                brightness: brightnessService
            }

            // qs ipc call quicksettings <toggle|open|hide|wifi|bluetooth>
            QuickSettings.QuickSettings {
                id: quickSettings
                screen: v.modelData
                wifi: wifiService
                bt: bluetoothService
                volume: volumeService
                brightness: brightnessService
                battery: batteryService
                center: notifCenter
                notifications: notifCenter
                caffeine: caffeineService
                nightLight: nightLightService
                profiles: profilesService
                updates: updatesService
                recorder: recorderService
                audio: audioDevicesService
                monitors: monitorsService
                openNotifs: function() { notifViewer.isOpen = true }
                openPowerMenu: function() { powerMenu.open() }
                onOpened: {
                    calendarPopup.close();
                    launcherPopup.close();
                    cheatsheetPopup.close();
                    overviewPopup.close();
                    clipboardPopup.close();
                }
            }

            // click the clock/date in the bar: qs ipc call calendar <toggle|open|hide|info>
            CalendarUi.CalendarPopup {
                id: calendarPopup
                screen: v.modelData
                events: calendarEvents
                onOpened: {
                    quickSettings.close();
                    launcherPopup.close();
                    cheatsheetPopup.close();
                    overviewPopup.close();
                    clipboardPopup.close();
                }
            }

            // pkexec / anything else that asks polkitd for privileges
            PolkitUi.AuthDialog {
                screen: v.modelData
                agent: polkitService
            }

            // qs ipc call launcher <toggle|open|hide>
            Launcher.Launcher {
                id: launcherPopup
                screen: v.modelData
                catalog: catalogService
                files: filesService
                onOpened: {
                    quickSettings.close();
                    calendarPopup.close();
                    cheatsheetPopup.close();
                    overviewPopup.close();
                    clipboardPopup.close();
                }
            }

            // qs ipc call cheatsheet <toggle|open|hide|info>
            CheatsheetUi.Cheatsheet {
                id: cheatsheetPopup
                screen: v.modelData
                onOpened: {
                    quickSettings.close();
                    calendarPopup.close();
                    launcherPopup.close();
                    overviewPopup.close();
                    clipboardPopup.close();
                }
            }

            // qs ipc call overview <toggle|open|hide|info>
            OverviewUi.Overview {
                id: overviewPopup
                screen: v.modelData
                apps: appsService
                onOpened: {
                    quickSettings.close();
                    calendarPopup.close();
                    launcherPopup.close();
                    cheatsheetPopup.close();
                    clipboardPopup.close();
                }
            }

            // qs ipc call clipboard <toggle|open|hide|info>
            ClipboardUi.ClipboardPopup {
                id: clipboardPopup
                screen: v.modelData
                clipboard: clipboardService
                onOpened: {
                    quickSettings.close();
                    calendarPopup.close();
                    launcherPopup.close();
                    cheatsheetPopup.close();
                    overviewPopup.close();
                }
            }

            // qs ipc call wallpicker <toggle|open|hide>
            Wallpaper.Picker {
                screen: v.modelData
                wallpaper: wallpaperService
            }

            // SUPER+Tab window switcher - hold SUPER, tap Tab, release to confirm
            SwitcherUi.Switcher {
                screen: v.modelData
                sw: switcherService
            }

            // qs ipc call powermenu <toggle|open|hide>
            PowerMenu.PowerMenu {
                id: powerMenu
                screen: v.modelData
                session: sessionService
            }
        }
    }
}
