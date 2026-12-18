import "." as Skin
import QtQuick 2.12
import QtQuick.Controls 2.12
import Mixxx 1.0 as Mixxx
import "Theme"

ComboBox {
    id: root

    property bool clip: false
    property list<var> footerItems: []
    property int popupMaxItem: 6
    property alias popupWidth: popupItem.width

    signal activateFooter(int index)

    // Models made of qsTr() texts are rebuilt when the language changes,
    // which resets the selection: restore it afterwards.
    property int indexBeforeRetranslation: -1

    Connections {
        target: Mixxx.Language

        function onLocaleAboutToChange() {
            root.indexBeforeRetranslation = root.currentIndex;
        }
        function onLocaleChanged() {
            if (root.indexBeforeRetranslation >= 0 && root.indexBeforeRetranslation < root.count) {
                root.currentIndex = root.indexBeforeRetranslation;
            }
            root.indexBeforeRetranslation = -1;
        }
    }

    indicator.width: 20

    background: Rectangle {
        id: background

        anchors.fill: parent
        anchors.margins: 2
        border.color: root.popup.visible ? "#3898EC" : "#353B45"
        border.width: 1
        color: "#181B20"
        radius: 6
    }
    contentItem: Text {
        clip: root.clip
        color: "#EEF2F7"
        elide: root.clip ? Text.ElideNone : Text.ElideRight
        font: root.font
        leftPadding: 8
        rightPadding: 22
        text: root.displayText
        verticalAlignment: Text.AlignVCenter
    }
    readonly property real itemHeight: Math.max(40, root.contentItem.height + 16)

    delegate: ItemDelegate {
        id: itemDlgt

        required property int index

        highlighted: root.highlightedIndex === this.index
        implicitHeight: root.itemHeight
        width: ListView.view ? ListView.view.width : root.popup.width

        background: Rectangle {
            border.color: itemDlgt.highlighted ? "#3898EC" : "transparent"
            border.width: 1
            color: itemDlgt.down ? "#2B3340" : (itemDlgt.highlighted ? "#222936" : "transparent")
            radius: 5
        }
        contentItem: Text {
            color: itemDlgt.highlighted ? "#FFFFFF" : "#CBD3DF"
            elide: Text.ElideRight
            font.pixelSize: Math.max(12, root.font.pixelSize)
            font.bold: itemDlgt.highlighted
            text: root.textAt(itemDlgt.index)
            verticalAlignment: Text.AlignVCenter
            leftPadding: 10
            rightPadding: 10
        }

        onClicked: {
            root.currentIndex = itemDlgt.index;
            root.activated(itemDlgt.index);
            root.popup.close();
        }
    }
    popup: Popup {
        id: popupItem

        parent: Overlay.overlay
        modal: true
        dim: false
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
        focus: true

        width: {
            if (!Overlay.overlay) return root.width;
            const p0 = root.mapToItem(Overlay.overlay, 0, 0);
            const p1 = root.mapToItem(Overlay.overlay, root.width, 0);
            return Math.max(120, Math.round(p1.x - p0.x));
        }
        height: {
            const maxH = Overlay.overlay ? (Overlay.overlay.height - 16) : (root.Window.window ? root.Window.window.height * 0.75 : 450);
            const idealH = root.itemHeight * Math.min(root.popupMaxItem, Math.max(root.count, 1)) + 16 + (root.footerItems.length > 0 ? root.itemHeight * root.footerItems.length : 0);
            return Math.min(idealH, maxH);
        }
        padding: 0

        x: {
            if (!Overlay.overlay) return (root.width - width) / 2;
            const pos = root.mapToItem(Overlay.overlay, 0, 0);
            return Math.max(8, Math.min(pos.x, Overlay.overlay.width - width - 8));
        }

        y: {
            if (!Overlay.overlay) return root.height + 2;
            const posBelow = root.mapToItem(Overlay.overlay, 0, root.height);
            const posAbove = root.mapToItem(Overlay.overlay, 0, 0);
            const maxY = Overlay.overlay.height - height - 8;
            if (posBelow.y + 2 <= maxY) {
                return posBelow.y + 2;
            }
            if (posAbove.y - height - 2 >= 8) {
                return posAbove.y - height - 2;
            }
            return Math.max(8, Math.min(posBelow.y + 2, maxY));
        }

        onOpened: Qt.callLater(() => popupListView.positionViewAtIndex(Math.max(0, root.currentIndex), ListView.Contain))

        Overlay.modal: MouseArea {
            anchors.fill: parent
            preventStealing: true
            onPressed: popupItem.close()
        }

        background: Rectangle {
            color: "#181a20"
            border.color: "#37474f"
            border.width: 1
            radius: 8

            MouseArea {
                anchors.fill: parent
                preventStealing: true
                onPressed: (mouse) => mouse.accepted = true
            }
        }
        contentItem: Item {
            id: content

            anchors.fill: parent
            anchors.margins: 4

            ListView {
                id: popupListView
                anchors.fill: parent
                clip: true
                // Not bound to highlightedIndex: touching an item while
                // flicking would make the list jump to it.
                highlightFollowsCurrentItem: false
                model: root.popup.visible ? root.delegateModel : null
                interactive: true
                boundsBehavior: Flickable.StopAtBounds
                pixelAligned: true
                pressDelay: 60
                flickDeceleration: 2500
                maximumFlickVelocity: 6000

                ScrollBar.vertical: ScrollBar {
                    id: popupScrollBar
                    policy: popupListView.contentHeight > popupListView.height ? ScrollBar.AlwaysOn : ScrollBar.AsNeeded
                    width: 8
                    contentItem: Rectangle {
                        color: popupScrollBar.pressed ? "#00e5ff" : "#546e7a"
                        radius: 4
                    }
                }

                footer: Item {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    height: childrenRect.height

                    Repeater {
                        model: root.footerItems

                        Rectangle {
                            y: index * height
                            anchors.left: parent.left
                            anchors.right: parent.right
                            color: "transparent"
                            height: root.itemHeight

                            Item {
                                anchors.fill: parent
                                anchors.margins: 6

                                Text {
                                    anchors.bottom: parent.bottom
                                    anchors.top: parent.top
                                    color: Theme.deckTextColor
                                    elide: Text.ElideRight
                                    font: root.font
                                    text: modelData.text
                                    verticalAlignment: Text.AlignVCenter
                                    leftPadding: 8
                                }
                                Text {
                                    anchors.bottom: parent.bottom
                                    anchors.right: parent.right
                                    anchors.top: parent.top
                                    color: Theme.deckTextColor
                                    font.pixelSize: 16
                                    text: modelData?.suffix || ''
                                    rightPadding: 8
                                }
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                preventStealing: true

                                onPressed: {
                                    root.activateFooter(index);
                                    root.popup.close();
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
