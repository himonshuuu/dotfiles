import QtQuick
import Quickshell.Io

// IPC surface: qs ipc call network <info>
Item {
    id: ipc
    visible: false

    // services/network/Network.qml
    property var net
    // services/network/Wifi.qml
    property var wifi

    IpcHandler {
        target: "network"

        function info(): string {
            const n = ipc.net
            return JSON.stringify({
                rx: Math.round(n.rxRate),
                tx: Math.round(n.txRate),
                primary: n.primaryKind,
                primaryName: n.primaryName,
                links: n.links,
                wifi: {
                    available: ipc.wifi.available,
                    enabled: ipc.wifi.enabled,
                    connected: ipc.wifi.connectedName,
                    signal: Math.round(ipc.wifi.signal * 100)
                }
            })
        }
    }
}
