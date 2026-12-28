pragma Singleton
// Whether the app menu is open. The bar's ▲ fyi button, Alt+F1 (through
// fyi-menu and the "menu" IPC target in shell.qml) and the menu itself all go
// through here.
import QtQuick
import Quickshell

Singleton {
    property bool open: false

    function toggle() {
        open = !open;
    }
}
