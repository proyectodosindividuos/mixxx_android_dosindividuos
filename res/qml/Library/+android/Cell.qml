import QtQuick
import "../Theme"

Rectangle {
    id: root

    Drag.dragType: Drag.None
    anchors.fill: parent
    color: selected ? Theme.accentColor : (row % 2 == 0 ? Theme.librarySunkenBackgroundColor : Theme.libraryBackgroundColor)

    Rectangle {
        id: border

        color: Theme.darkGray2
        width: 1

        anchors {
            bottom: parent.bottom
            right: parent.right
            top: parent.top
        }
    }
}
