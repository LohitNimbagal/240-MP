import QtQuick
import Components

FocusScope {
    id: webRemoteRoot

    signal navigateTo(string path, var params, var listState)
    signal goBack()

    property var navParams: ({})
    property var navListState: ({})

    property bool remoteEnabled: false

    function setRemoteEnabled(on) {
        remoteEnabled = on
        appCore.save_setting("", "web_remote", on ? "On" : "Off")
    }

    Component.onCompleted: {
        remoteEnabled = appCore.get_setting("", "web_remote") === "On"
        row.forceActiveFocus()
    }

    // Header
    AppBar {
        iconSource: "../../assets/images/keyboard.svg"
        title: "Web Remote"
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.topMargin: root.sh * 0.125
        anchors.leftMargin: root.sw * 0.125
    }

    // The only row for now, so it is always highlighted
    Rectangle {
        id: row
        focus: true
        color: root.accentColor
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.topMargin: root.sh * 0.25
        anchors.leftMargin: root.sw * 0.115625
        width: root.sw * 0.76875
        height: root.sh * 0.0583333

        Text {
            text: "Enabled"
            color: root.surfaceColor
            font.family: root.globalFont
            font.capitalization: Font.AllUppercase
            font.pixelSize: root.sh * 0.05
            anchors.verticalCenter: parent.verticalCenter
            anchors.left: parent.left
            anchors.leftMargin: root.sw * 0.009375
        }

        Text {
            text: webRemoteRoot.remoteEnabled ? "< On >" : "< Off >"
            color: root.surfaceColor
            font.family: root.globalFont
            font.capitalization: Font.AllUppercase
            font.pixelSize: root.sh * 0.0375
            anchors.verticalCenter: parent.verticalCenter
            anchors.right: parent.right
            anchors.rightMargin: root.sw * 0.009375
        }

        Keys.onLeftPressed: webRemoteRoot.setRemoteEnabled(!webRemoteRoot.remoteEnabled)
        Keys.onRightPressed: webRemoteRoot.setRemoteEnabled(!webRemoteRoot.remoteEnabled)
        Keys.onPressed: function(event) {
            if (event.key === Qt.Key_Escape || event.key === Qt.Key_Backspace || event.key === Qt.Key_Back) {
                webRemoteRoot.goBack()
                event.accepted = true
            }
        }
    }

    // Help text
    Text {
       text: webRemote.address !== "" ? "Open on your phone:\n" + webRemote.address
                               : "Control 240-MP from a phone\non your home network"
        color: root.primaryColor
        font.family: root.globalFont
        font.pixelSize: root.sh * 0.0291667
        horizontalAlignment: Text.AlignHCenter
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: root.sh * 0.1583333
    }

    // Footer
    Text {
        text: root.hints.back + ":BACK " + root.hints.navigate + ":CHANGE"
        color: root.tertiaryColor
        font.family: root.globalFont
        font.pixelSize: root.sh * 0.0333333
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.bottomMargin: root.sh * 0.1041667
        anchors.leftMargin: root.sw * 0.125
    }
}
