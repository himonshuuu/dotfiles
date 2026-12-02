#!/usr/bin/env python3
"""iwd <-> Quickshell bridge.

iwd exposes a clean D-Bus API, which is the right thing to talk to when
NetworkManager is not installed. Quickshell has no generic D-Bus QML type, so
this small process keeps a system bus connection open, prints a JSON snapshot
of the station every second (plus on demand), and accepts JSON commands on
stdin.

Protocol
    stdout: one JSON object per line
        {"type":"state", "available":bool, "enabled":bool, "adapter":str,
         "state":str, "scanning":bool, "connected":str, "signal":float,
         "pending":str, "error":str, "networks":[{...}]}
    stdin: one JSON object per line
        {"cmd":"scan"}
        {"cmd":"enable"|"disable"}
        {"cmd":"connect","name":str,"psk":str}
        {"cmd":"disconnect"}
        {"cmd":"forget","name":str}
"""

import json
import sys

import dbus
import dbus.mainloop.glib
import dbus.service
from gi.repository import GLib

IW = "net.connman.iwd"
ROOT = "/net/connman/iwd"
OM_PATH = "/"
AGENT_PATH = "/org/quickshell/iwd/agent"

ADAPTER = IW + ".Adapter"
STATION = IW + ".Station"
NETWORK = IW + ".Network"
KNOWN = IW + ".KnownNetwork"
AGENT = IW + ".Agent"
AGENT_MANAGER = IW + ".AgentManager"
PROPS = "org.freedesktop.DBus.Properties"


def text(value):
    return "" if value is None else str(value)


def emit(payload):
    sys.stdout.write(json.dumps(payload, separators=(",", ":"), ensure_ascii=False))
    sys.stdout.write("\n")
    sys.stdout.flush()


class PassphraseAgent(dbus.service.Object):
    """Supplies one passphrase for the connection currently being attempted."""

    def __init__(self, bus):
        super().__init__(bus, AGENT_PATH)
        self.passphrase = None

    @dbus.service.method(AGENT, in_signature="o", out_signature="s")
    def RequestPassphrase(self, network):
        if not self.passphrase:
            raise dbus.exceptions.DBusException(
                "No passphrase available", name=AGENT + ".Error.Canceled"
            )
        return self.passphrase

    @dbus.service.method(AGENT, in_signature="o", out_signature="s")
    def RequestPrivateKeyPassphrase(self, network):
        return self.RequestPassphrase(network)

    @dbus.service.method(AGENT, in_signature="o", out_signature="ss")
    def RequestUserName(self, network):
        raise dbus.exceptions.DBusException(
            "Enterprise credentials are not supported",
            name=AGENT + ".Error.Canceled",
        )

    @dbus.service.method(AGENT, in_signature="o", out_signature="ss")
    def RequestUserPassword(self, network):
        return self.RequestUserName(network)

    @dbus.service.method(AGENT, in_signature="os", out_signature="")
    def CancelRequest(self, network, reason):
        self.passphrase = None

    @dbus.service.method(AGENT, in_signature="", out_signature="")
    def Release(self):
        self.passphrase = None


class Bridge:
    def __init__(self, bus, loop):
        self.bus = bus
        self.loop = loop
        self.om = dbus.Interface(
            bus.get_object(IW, OM_PATH), "org.freedesktop.DBus.ObjectManager"
        )
        self.agent = PassphraseAgent(bus)
        self.agent_registered = False
        self.pending = ""
        self.last_error = ""
        self.signal_cache = {}

    # ------------------------------------------------------------- lookups
    def _objects(self):
        return self.om.GetManagedObjects()

    def _paths(self, objects):
        adapter_path = None
        station_path = None
        for path, interfaces in objects.items():
            if adapter_path is None and ADAPTER in interfaces:
                adapter_path = path
            if station_path is None and STATION in interfaces:
                station_path = path
        return adapter_path, station_path

    def _station(self, station_path):
        return dbus.Interface(self.bus.get_object(IW, station_path), STATION)

    def _adapter(self, adapter_path):
        return dbus.Interface(self.bus.get_object(IW, adapter_path), ADAPTER)

    # ------------------------------------------------------------ snapshot
    def snapshot(self):
        payload = {
            "type": "state",
            "available": False,
            "enabled": False,
            "adapter": "",
            "state": "disconnected",
            "scanning": False,
            "connected": "",
            "signal": 0.0,
            "pending": self.pending,
            "error": self.last_error,
            "networks": [],
        }

        try:
            objects = self._objects()
        except Exception:
            return payload

        adapter_path, station_path = self._paths(objects)
        if adapter_path is None:
            return payload

        adapter = objects[adapter_path][ADAPTER]
        payload["available"] = True
        payload["enabled"] = bool(adapter.get("Powered", False))
        payload["adapter"] = text(adapter.get("Name", ""))

        if station_path is None:
            return payload

        station = objects[station_path][STATION]
        payload["state"] = text(station.get("State", "disconnected"))
        payload["scanning"] = bool(station.get("Scanning", False))
        connected_path = text(station.get("ConnectedNetwork", "/"))

        networks = {}
        known_names = set()
        for path, interfaces in objects.items():
            network = interfaces.get(NETWORK)
            if network is not None:
                networks[text(path)] = network
            known = interfaces.get(KNOWN)
            if known is not None:
                known_names.add(text(known.get("Name", "")))

        connected_name = ""
        if connected_path in networks:
            connected_name = text(networks[connected_path].get("Name", ""))
        payload["connected"] = connected_name

        try:
            ordered = self._station(station_path).GetOrderedNetworks()
        except Exception:
            ordered = []

        rows = {}
        for item in ordered:
            path = text(item[0])
            network = networks.get(path)
            if network is None:
                continue

            name = text(network.get("Name", ""))
            kind = text(network.get("Type", "open"))
            known_path = text(network.get("KnownNetwork", "/"))
            rssi_dbm = int(item[1]) / 100.0
            strength = max(0.0, min(1.0, (rssi_dbm + 100.0) / 50.0))
            self.signal_cache[name] = strength

            previous = rows.get(name)
            if previous is not None and previous["signalStrength"] >= strength:
                previous["connected"] = previous["connected"] or path == connected_path
                previous["known"] = previous["known"] or known_path != "/"
                continue

            rows[name] = {
                "name": name,
                "type": kind,
                "secured": kind != "open",
                "psk": kind == "psk",
                "known": known_path != "/" or name in known_names,
                "connected": path == connected_path,
                "signalStrength": round(strength, 3),
            }

        if connected_name and connected_name not in rows:
            network = networks.get(connected_path, {})
            kind = text(network.get("Type", "open"))
            rows[connected_name] = {
                "name": connected_name,
                "type": kind,
                "secured": kind != "open",
                "psk": kind == "psk",
                "known": True,
                "connected": True,
                "signalStrength": round(self.signal_cache.get(connected_name, 0.0), 3),
            }

        # Sort by coarse signal buckets, not exact strength, so small RSSI
        # jitter does not reorder the list (and reset its scroll) every second.
        payload["networks"] = sorted(
            rows.values(),
            key=lambda row: (
                0 if row["connected"] else 1,
                0 if row["known"] else 1,
                -round(row["signalStrength"] * 4),
                row["name"].lower(),
            ),
        )

        if connected_name:
            payload["signal"] = round(
                self.signal_cache.get(connected_name, 0.0), 3
            )
        return payload

    def push(self):
        emit(self.snapshot())

    # ------------------------------------------------------------- actions
    def _register_agent(self):
        if self.agent_registered:
            return
        manager = dbus.Interface(self.bus.get_object(IW, ROOT), AGENT_MANAGER)
        manager.RegisterAgent(dbus.ObjectPath(AGENT_PATH))
        self.agent_registered = True

    def _unregister_agent(self):
        self.agent.passphrase = None
        if not self.agent_registered:
            return
        self.agent_registered = False
        try:
            manager = dbus.Interface(self.bus.get_object(IW, ROOT), AGENT_MANAGER)
            manager.UnregisterAgent(dbus.ObjectPath(AGENT_PATH))
        except Exception:
            pass

    def connect(self, name, psk):
        self.last_error = ""
        try:
            objects = self._objects()
        except Exception:
            self.last_error = "Wi-Fi is unavailable"
            self.push()
            return

        target = None
        for path, interfaces in objects.items():
            network = interfaces.get(NETWORK)
            if network is not None and text(network.get("Name", "")) == name:
                target = path
                break

        if target is None:
            self.last_error = "Network not found"
            self.push()
            return

        self.pending = name
        if psk:
            self.agent.passphrase = psk
            try:
                self._register_agent()
            except Exception:
                self.pending = ""
                self.agent.passphrase = None
                self.last_error = "Could not prepare Wi-Fi password"
                self.push()
                return

        network = dbus.Interface(self.bus.get_object(IW, target), NETWORK)
        network.Connect(
            reply_handler=lambda: self._connected(name),
            error_handler=lambda error: self._connect_failed(name, error, bool(psk)),
        )
        self.push()

    def _connected(self, name):
        self.pending = ""
        self.last_error = ""
        self._unregister_agent()
        self.push()

    def _connect_failed(self, name, error, used_psk):
        self.pending = ""
        self._unregister_agent()
        if used_psk:
            self.last_error = "Wrong password"
        else:
            message = ""
            try:
                message = error.get_dbus_message() or ""
            except Exception:
                message = str(error)
            lowered = message.lower()
            if "secret" in lowered or "agent" in lowered or "passphrase" in lowered:
                self.last_error = "This network needs a password"
            elif "not found" in lowered:
                self.last_error = "Network not found"
            else:
                self.last_error = "Connection failed"
        self.push()

    def disconnect(self):
        self.last_error = ""
        self.pending = ""
        try:
            objects = self._objects()
            _, station_path = self._paths(objects)
            if station_path is not None:
                self._station(station_path).Disconnect()
        except Exception:
            self.last_error = "Could not disconnect"
        self.push()

    def forget(self, name):
        self.last_error = ""
        try:
            objects = self._objects()
            for path, interfaces in objects.items():
                known = interfaces.get(KNOWN)
                if known is not None and text(known.get("Name", "")) == name:
                    dbus.Interface(
                        self.bus.get_object(IW, path), KNOWN
                    ).Forget()
                    self.push()
                    return
            self.last_error = "Network is not saved"
        except Exception:
            self.last_error = "Could not forget network"
        self.push()

    def set_enabled(self, enabled):
        self.last_error = ""
        try:
            objects = self._objects()
            adapter_path, _ = self._paths(objects)
            if adapter_path is None:
                self.last_error = "Wi-Fi adapter not found"
            else:
                props = dbus.Interface(
                    self.bus.get_object(IW, adapter_path), PROPS
                )
                props.Set(ADAPTER, "Powered", dbus.Boolean(enabled))
                if not enabled:
                    self.pending = ""
        except Exception:
            self.last_error = "Could not change Wi-Fi power"
        self.push()

    def scan(self):
        if self.pending:
            return
        try:
            objects = self._objects()
            _, station_path = self._paths(objects)
            if station_path is not None:
                self._station(station_path).Scan()
        except Exception:
            # Scanning while a scan is running is normal; do not surface it.
            pass
        self.push()

    def handle(self, command):
        name = command.get("cmd", "")
        if name == "scan":
            self.scan()
        elif name == "enable":
            self.set_enabled(True)
        elif name == "disable":
            self.set_enabled(False)
        elif name == "connect":
            self.connect(
                str(command.get("name", "")), str(command.get("psk", "") or "")
            )
        elif name == "disconnect":
            self.disconnect()
        elif name == "forget":
            self.forget(str(command.get("name", "")))
        elif name == "clear-error":
            self.last_error = ""
            self.push()
        else:
            self.last_error = "Unknown Wi-Fi command"
            self.push()


def main():
    dbus.mainloop.glib.DBusGMainLoop(set_as_default=True)
    bus = dbus.SystemBus()
    loop = GLib.MainLoop()
    bridge = Bridge(bus, loop)

    def tick():
        bridge.push()
        return True

    def read_command(channel, condition):
        line = sys.stdin.readline()
        if not line:
            loop.quit()
            return False
        try:
            command = json.loads(line)
        except ValueError:
            return True
        if isinstance(command, dict):
            bridge.handle(command)
        return True

    GLib.io_add_watch(
        sys.stdin, GLib.PRIORITY_DEFAULT, GLib.IO_IN | GLib.IO_HUP, read_command
    )
    GLib.timeout_add_seconds(1, tick)

    bridge.push()
    try:
        loop.run()
    finally:
        bridge._unregister_agent()


if __name__ == "__main__":
    main()
