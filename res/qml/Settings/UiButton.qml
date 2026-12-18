import QtQuick
import QtQuick.Layouts

// Unified Graphite Industrial + ELYSIUM Dark Tactile Button
// Guaranteed high contrast regardless of active DJ skin.
Rectangle {
    id: root

    property string text: ""
    property string iconSource: ""
    property string variant: "secondary" // "primary" | "secondary" | "danger"
    property color accentColor: "#FF6A1A"
    property bool checked: false
    property bool enabled: true
    property int fontSize: 11
    property int horizontalPadding: 12

    signal clicked()

    readonly property bool isPrimary: variant === "primary" || checked
    readonly property bool isDanger: variant === "danger"

    implicitHeight: 34
    implicitWidth: Math.max(44, contentRow.implicitWidth + horizontalPadding * 2)
    radius: 6
    opacity: enabled ? 1.0 : 0.45

    color: {
        if (isDanger) {
            return mouseArea.pressed ? "#4C2025" : "#361A1D";
        }
        if (isPrimary) {
            return mouseArea.pressed ? Qt.darker(accentColor, 1.18) : accentColor;
        }
        return mouseArea.pressed ? "#2F3642" : "#232830";
    }
    border.width: 1
    border.color: {
        if (isDanger) return "#6E2D32";
        if (isPrimary) return Qt.lighter(accentColor, 1.15);
        return "#3B424E";
    }

    RowLayout {
        id: contentRow
        anchors.centerIn: parent
        spacing: 6

        Image {
            visible: root.iconSource.length > 0
            source: root.iconSource
            sourceSize.width: 14
            sourceSize.height: 14
            width: 14
            height: 14
            fillMode: Image.PreserveAspectFit
            opacity: root.isPrimary ? 1.0 : 0.9
            Layout.alignment: Qt.AlignVCenter
        }

        Text {
            visible: root.text.length > 0
            text: root.text
            color: root.isDanger ? "#FCA5A5" : (root.isPrimary ? "#FFFFFF" : "#EEF2F7")
            font.pixelSize: root.fontSize
            font.bold: true
            font.letterSpacing: 0.4
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }
    }

    MouseArea {
        id: mouseArea
        anchors.fill: parent
        enabled: root.enabled
        onClicked: root.clicked()
    }
}
