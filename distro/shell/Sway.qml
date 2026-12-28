pragma Singleton
// What the shell needs from the compositor, read from Sway over swaymsg.
// Everything else in the shell goes through these properties and functions,
// so a Niri.qml with the same ones can replace this file later.
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    // Workspaces 1-5 always show, like waybar's persistent-workspaces.
    readonly property var persistent: [1, 2, 3, 4, 5]

    // [{ num, name, focused, urgent }] sorted by number.
    property var workspaces: persistent.map(n => ({ num: n, name: String(n), focused: n === 1, urgent: false }))
    // Every open window, oldest first: [{ id, title, app, focused, minimized }].
    // A minimized one is in Sway's scratchpad.
    property var windows: []

    // Runs a Sway command, e.g. "workspace number 2" or "exec fuzzel".
    function dispatch(command) {
        const p = runner.createObject(root, { command: ["swaymsg", command] });
        p.running = true;
    }

    function focusWorkspace(num) {
        dispatch("workspace number " + num);
    }

    // A click in the panel: show the window, or minimize it if it's in front.
    function activateWindow(w) {
        dispatch("[con_id=" + w.id + "] " + (w.focused ? "move scratchpad" : "focus"));
    }

    function closeWindow(w) {
        dispatch("[con_id=" + w.id + "] kill");
    }

    // A short-lived process for each command, removed once it exits.
    Component {
        id: runner
        Process {
            onExited: destroy()
        }
    }

    // --- reading state ----------------------------------------------------

    function parseWorkspaces(text) {
        let list;
        try {
            list = JSON.parse(text);
        } catch (e) {
            return;
        }
        const byNum = {};
        for (const n of persistent)
            byNum[n] = { num: n, name: String(n), focused: false, urgent: false };
        for (const ws of list) {
            const num = ws.num >= 0 ? ws.num : 1000 + Object.keys(byNum).length;
            byNum[num] = { num: num, name: ws.name, focused: ws.focused, urgent: ws.urgent };
        }
        workspaces = Object.values(byNum).sort((a, b) => a.num - b.num);
    }

    function collect(node, hidden, out) {
        hidden = hidden || node.name === "__i3_scratch";
        if (node.pid) // only windows have one
            out.push({
                id: node.id,
                title: node.name || node.app_id || "",
                app: node.app_id || (node.window_properties && node.window_properties.class) || "",
                focused: node.focused,
                minimized: hidden
            });
        for (const child of (node.nodes || []).concat(node.floating_nodes || []))
            collect(child, hidden, out);
        return out;
    }

    function parseTree(text) {
        let tree;
        try {
            tree = JSON.parse(text);
        } catch (e) {
            return;
        }
        windows = collect(tree, false, []).sort((a, b) => a.id - b.id);
    }

    function refresh() {
        if (!getWorkspaces.running)
            getWorkspaces.running = true;
        if (!getTree.running)
            getTree.running = true;
    }

    Process {
        id: getWorkspaces
        command: ["swaymsg", "-r", "-t", "get_workspaces"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: root.parseWorkspaces(text)
        }
    }

    Process {
        id: getTree
        command: ["swaymsg", "-r", "-t", "get_tree"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: root.parseTree(text)
        }
    }

    // Sway prints an event whenever workspaces or windows change. The events
    // span several lines, so any output just schedules a fresh read.
    Process {
        id: events
        command: ["swaymsg", "-m", "-r", "-t", "subscribe", "[\"workspace\", \"window\"]"]
        running: true
        stdout: SplitParser {
            onRead: data => debounce.restart()
        }
        // If swaymsg drops out (Sway restarting), reconnect.
        onExited: reconnect.start()
    }

    Timer {
        id: debounce
        interval: 40
        onTriggered: root.refresh()
    }

    Timer {
        id: reconnect
        interval: 1000
        onTriggered: {
            events.running = true;
            root.refresh();
        }
    }
}
