// The fyi panel, along the bottom: menu button and open windows on the left;
// workspaces, status and clock on the right. waybar's layout is the same.
import QtQuick
import QtQuick.Layouts
import Quickshell

PanelWindow {
    id: bar

    required property var modelData
    screen: modelData

    anchors {
        bottom: true
        left: true
        right: true
    }
    implicitHeight: Theme.barHeight
    color: Theme.barBackground

    component Label: Text {
        // Plain text always: names and titles come from other programs (a web
        // page sets its window's title), and markup could load pictures from
        // the internet.
        textFormat: Text.PlainText
        color: Theme.foreground
        font.family: Theme.font
        font.pixelSize: Theme.fontSize
        verticalAlignment: Text.AlignVCenter
    }

    // Top border, like waybar's border-top.
    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        height: 1
        color: Theme.line
    }

    RowLayout {
        id: left
        anchors.left: parent.left
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        spacing: 0

        Label {
            text: "▲ fyi"
            color: Theme.accent
            font.bold: true
            Layout.fillHeight: true
            leftPadding: 12
            rightPadding: 12
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: AppMenu.toggle()
            }
        }

        // Open windows. Click to show or minimize, middle click or × to close.
        Repeater {
            model: Sway.windows
            delegate: Rectangle {
                id: task
                required property var modelData
                readonly property real room: bar.width - statusArea.width - 80
                Layout.fillHeight: true
                Layout.preferredWidth: Math.max(48, Math.min(200, room / Math.max(1, Sway.windows.length)))
                color: modelData.focused ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.12)
                     : taskHover.hovered ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.08) : "transparent"

                HoverHandler {
                    id: taskHover
                }
                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                    cursorShape: Qt.PointingHandCursor
                    onClicked: mouse => mouse.button === Qt.MiddleButton
                        ? Sway.closeWindow(task.modelData) : Sway.activateWindow(task.modelData)
                }
                Label {
                    anchors.left: parent.left
                    anchors.right: close.left
                    anchors.leftMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    text: task.modelData.title
                    color: task.modelData.focused ? Theme.foreground : Theme.muted
                    opacity: task.modelData.minimized ? 0.6 : 1
                    elide: Text.ElideRight
                }
                Label {
                    id: close
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    width: 26
                    horizontalAlignment: Text.AlignHCenter
                    visible: taskHover.hovered
                    text: "×"
                    color: closeHover.containsMouse ? Theme.foreground : Theme.muted
                    MouseArea {
                        id: closeHover
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Sway.closeWindow(task.modelData)
                    }
                }
                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    height: 2
                    color: task.modelData.focused ? Theme.accent : "transparent"
                }
            }
        }
    }

    RowLayout {
        id: statusArea
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        spacing: 0

        Repeater {
            model: Sway.workspaces
            // Flat square tabs, like waybar's: the current one lit in mint
            // with a bar underneath.
            delegate: Rectangle {
                id: tab
                required property var modelData
                readonly property color mark: modelData.focused ? Theme.accent : modelData.urgent ? Theme.amber : "transparent"
                Layout.fillHeight: true
                Layout.preferredWidth: Math.max(Theme.barHeight, name.implicitWidth + 20)
                color: modelData.focused ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.12)
                     : hover.containsMouse ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.08) : "transparent"

                Label {
                    id: name
                    anchors.centerIn: parent
                    text: tab.modelData.name
                    font.bold: tab.modelData.focused
                    color: tab.modelData.focused ? Theme.accent : tab.modelData.urgent ? Theme.amber
                         : hover.containsMouse ? Theme.foreground : Theme.muted
                }
                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    height: 2
                    color: tab.mark
                }
                MouseArea {
                    id: hover
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Sway.focusWorkspace(tab.modelData.num)
                }
            }
        }

        Label {
            text: "cpu " + Stats.cpu + "%"
            leftPadding: 8
            rightPadding: 8
        }
        Label {
            text: "mem " + Stats.memUsedGiB.toFixed(1) + "G"
            leftPadding: 8
            rightPadding: 8
        }
        Label {
            text: Stats.network
            color: Stats.networkOk ? Theme.foreground : Theme.amber
            Layout.maximumWidth: 260
            elide: Text.ElideRight
            leftPadding: 8
            rightPadding: 8
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: Sway.dispatch("exec foot --config /usr/share/fyi/config/foot/foot.ini -T Network -e fyi-network")
            }
        }
        Label {
            id: clock
            color: Theme.amber
            leftPadding: 12
            rightPadding: 12
            text: Qt.formatDateTime(new Date(), "ddd dd MMM  HH:mm")
            Timer {
                interval: 1000
                running: true
                repeat: true
                onTriggered: clock.text = Qt.formatDateTime(new Date(), "ddd dd MMM  HH:mm")
            }
        }
    }
}
