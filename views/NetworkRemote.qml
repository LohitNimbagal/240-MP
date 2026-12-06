import QtQuick
import Components

FocusScope {
    id: networkRemoteRoot

    signal navigateTo(string path, var params, var listState)
    signal goBack()

    property var navParams: ({})
    property var navListState: ({})

    property bool remoteEnabled: false
    property bool confirmVisible: false
    property int confirmIndex: 1
    readonly property var confirmOptions: ["Yes", "No"]

    function closeConfirm() {
        confirmVisible = false
        row.forceActiveFocus()
    }

    function setRemoteEnabled(on) {
        remoteEnabled = on
        appCore.save_setting("", "network_remote", on ? "On" : "Off")
    }

    Component.onCompleted: {
        networkRemote.startPairing()
        remoteEnabled = appCore.get_setting("", "network_remote") === "On"
        row.forceActiveFocus()
    }
    Component.onDestruction: networkRemote.stopPairing()

    // Header
    AppBar {
        iconSource: "../../assets/images/keyboard.svg"
        title: "Network Remote"
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.topMargin: root.sh * 0.125
        anchors.leftMargin: root.sw * 0.125
    }

    function activateRow(index) {
        if (index === 0) setRemoteEnabled(!remoteEnabled)
        else {
            confirmIndex = 1        // start on No, so a double press is harmless
            confirmVisible = true
        }
    }

    ListView {
        id: row
        focus: true
        // Every row is selectable; Reset Pairing Code only appears while on
        model: {
            var rows = [{ type: "list_single", label: "Enabled", value: networkRemoteRoot.remoteEnabled ? "On" : "Off" }]
            if (networkRemoteRoot.remoteEnabled) rows.push({ type: "submenu", label: "Reset Pairing Code" })
            return rows
        }
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.topMargin: root.sh * 0.25
        anchors.leftMargin: root.sw * 0.115625
        width: root.sw * 0.76875
        height: root.sh * 0.0583333 * 2
        interactive: false

        // The model is rebuilt when On/Off changes, so keep the selection ourselves
        property int selected: 0

        Keys.onUpPressed: selected = (selected + count - 1) % count
        Keys.onDownPressed: selected = (selected + 1) % count
        Keys.onLeftPressed: if (selected === 0) networkRemoteRoot.activateRow(0)
        Keys.onRightPressed: if (selected === 0) networkRemoteRoot.activateRow(0)
        Keys.onReturnPressed: networkRemoteRoot.activateRow(selected)
        Keys.onPressed: function(event) {
            if (event.key === Qt.Key_Escape || event.key === Qt.Key_Backspace || event.key === Qt.Key_Back) {
                networkRemoteRoot.goBack()
                event.accepted = true
            }
        }

        delegate: Rectangle {
            width: row.width
            height: root.sh * 0.0583333
            color: row.selected === index ? root.accentColor : "transparent"

            Text {
                text: modelData.label
                color: row.selected === index ? root.surfaceColor : root.primaryColor
                font.family: root.globalFont
                font.capitalization: Font.AllUppercase
                font.pixelSize: root.sh * 0.05
                anchors.verticalCenter: parent.verticalCenter
                anchors.left: parent.left
                anchors.leftMargin: root.sw * 0.009375
            }

            // Value / arrow indicator
            Row {
                anchors.verticalCenter: parent.verticalCenter
                anchors.right: parent.right
                anchors.rightMargin: root.sw * 0.009375 //6
                spacing: root.sw * 0.00625 //4

                Text {
                    visible: modelData.type === "list_single"
                    text: "\u25C4"
                    color: row.selected === index ? root.surfaceColor : root.tertiaryColor
                    font.family: root.globalFont
                    anchors.verticalCenter: parent.verticalCenter
                    topPadding: root.sh * 0.0041667 //2
                    bottomPadding: root.sh * 0.00625 //3
                    font.pixelSize: root.sh * 0.0375 //18
                }
                Text {
                    visible: modelData.type === "list_single"
                    text: modelData.value || ""
                    color: row.selected === index ? root.surfaceColor : root.primaryColor
                    font.family: root.globalFont
                    font.capitalization: Font.AllUppercase
                    anchors.verticalCenter: parent.verticalCenter
                    topPadding: root.sh * 0.0041667 //2
                    leftPadding: root.sw * 0.009375 //6
                    rightPadding: root.sw * 0.009375 //6
                    bottomPadding: root.sh * 0.00625 //3
                    font.pixelSize:root.sh * 0.05 //24
                }
                Text {
                    visible: modelData.type === "submenu" || modelData.type === "list_single"
                    text: "\u25BA"
                    color: row.selected === index ? root.surfaceColor : root.tertiaryColor
                    font.family: root.globalFont
                    anchors.verticalCenter: parent.verticalCenter
                    topPadding: root.sh * 0.0041667 //2
                    bottomPadding: root.sh * 0.00625 //3
                    font.pixelSize: root.sh * 0.0375 //18
                }
            }
        }
    }

    // Connection details (read-only), in the style of the Update screen
    Column {
        visible: networkRemoteRoot.remoteEnabled
        anchors.top: row.bottom
        anchors.left: row.left
        anchors.topMargin: root.sh * 0.05
        anchors.leftMargin: root.sw * 0.009375
        spacing: root.sh * 0.0125

        Text {
            text: "Address"
            color: root.secondaryColor
            font.family: root.globalFont
            font.capitalization: Font.AllUppercase
            font.pixelSize: root.sh * 0.0291667
        }
        Text {
            text: networkRemote.address
            color: root.accentColor
            font.family: root.globalFont
            font.pixelSize: root.sh * 0.05
        }
        Text {
            text: "Pairing Code"
            color: root.secondaryColor
            font.family: root.globalFont
            font.capitalization: Font.AllUppercase
            font.pixelSize: root.sh * 0.0291667
            topPadding: root.sh * 0.0125
        }
        Text {
            // Typed on the phone, so shown exactly as it is
            text: networkRemote.code
            color: root.accentColor
            font.family: root.globalFont
            font.pixelSize: root.sh * 0.05
        }
    }

    // Help box, same as the Settings and Controls screens
    Rectangle {
        property color baseColor: root.primaryColor
        color: Qt.rgba(baseColor.r, baseColor.g, baseColor.b, 0.2)
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.bottomMargin: root.sh * 0.1583333
        anchors.leftMargin: root.sw * 0.125
        width: root.sw * 0.75
        height: root.sh * 0.0583333
        clip: true

        Text {
            text: row.selected === 1 ? "Disconnects devices using the current code"
                                     : "Control 240-MP from devices\non your home Wi-Fi or network"
            color: root.primaryColor
            font.family: root.globalFont
            font.pixelSize: root.sh * 0.0291667
            wrapMode: Text.WordWrap
            anchors.fill: parent
            anchors.margins: root.sw * 0.0125
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }
    }

    // Footer
    Text {
        text: root.hints.back + ":BACK " + root.hints.navigate + ":NAVIGATE " + root.hints.select + ":SET"
        color: root.tertiaryColor
        font.family: root.globalFont
        font.pixelSize: root.sh * 0.0333333
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.bottomMargin: root.sh * 0.1041667
        anchors.leftMargin: root.sw * 0.125
    }

    // --- RESET CODE CONFIRMATION OVERLAY --- (mirrors the Settings quit overlay)
    Rectangle {
        anchors.fill: parent
        color: root.surfaceColor
        visible: networkRemoteRoot.confirmVisible
        focus: networkRemoteRoot.confirmVisible

        Keys.onUpPressed:   networkRemoteRoot.confirmIndex = 0
        Keys.onDownPressed: networkRemoteRoot.confirmIndex = 1
        Keys.onReturnPressed: {
            if (networkRemoteRoot.confirmIndex === 0) networkRemote.newCode()
            networkRemoteRoot.closeConfirm()
        }
        Keys.onPressed: function(event) {
            if (event.key === Qt.Key_Escape || event.key === Qt.Key_Backspace || event.key === Qt.Key_Back) {
                networkRemoteRoot.closeConfirm()
                event.accepted = true
            }
        }

        Column {
            anchors.centerIn: parent
            width: root.sw * 0.76875
            spacing: root.sh * 0.05

            Text {
                text: "RESET PAIRING CODE?\nPaired devices must pair again"
                color: root.secondaryColor
                font.family: root.globalFont
                font.pixelSize: root.sh * 0.0333333
                horizontalAlignment: Text.AlignHCenter
                anchors.horizontalCenter: parent.horizontalCenter
            }

            Column {
                Repeater {
                    model: networkRemoteRoot.confirmOptions
                    delegate: Item {
                        width: root.sw * 0.76875
                        height: root.sh * 0.0583333

                        Rectangle {
                            anchors.fill: optionText
                            color: root.accentColor
                            visible: index === networkRemoteRoot.confirmIndex
                        }

                        Text {
                            id: optionText
                            anchors.centerIn: parent
                            text: modelData
                            color: index === networkRemoteRoot.confirmIndex ? root.surfaceColor : root.primaryColor
                            font.family: root.globalFont
                            font.capitalization: Font.AllUppercase
                            font.pixelSize: root.sh * 0.05
                            topPadding: root.sh * 0.0041667
                            leftPadding: root.sw * 0.009375
                            rightPadding: root.sw * 0.009375
                            bottomPadding: root.sh * 0.00625
                        }
                    }
                }
            }

            Text {
                text: root.hints.back + ":BACK " + root.hints.navigate + ":NAVIGATE " + root.hints.select + ":SELECT"
                color: root.tertiaryColor
                font.family: root.globalFont
                font.pixelSize: root.sh * 0.0333333
                anchors.horizontalCenter: parent.horizontalCenter
            }
        }
    }
}
