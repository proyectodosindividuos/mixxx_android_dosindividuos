import ".." as Skin
import Mixxx 1.0 as Mixxx
import Qt.labs.qmlmodels
import QtQml
import QtQuick
import QtQml.Models
import QtQuick.Layouts
import QtQuick.Controls 2.15
import QtQuick.Shapes 1.12
import Qt5Compat.GraphicalEffects
import "../Theme"

Rectangle {
    id: root

    readonly property var featureSelection: ItemSelectionModel {
        model: root.model
    }
    required property var model
    // Shows that the controller's browse knob moves through the sources
    property bool highlighted: false
    // The name of the playlist, crate or folder whose tracks are shown
    property string activeLabel: ""
    // Whether the tracks shown are a whole USB drive (Rekordbox or Engine
    // DJ) rather than one of its playlists
    property bool activeIsDrive: false
    property bool _restoringSelection: false

    function indexPath(index) {
        const parts = [];
        let cur = index;
        let guard = 0;
        while (cur && cur.valid && guard < 12) {
            const lbl = root.model.data(cur, Qt.DisplayRole);
            parts.unshift(lbl ? lbl.toString() : "");
            cur = cur.parent;
            guard++;
        }
        return parts;
    }

    function restoreLastSelection() {
        const saved = Mixxx.Library.getLastBrowserPath();
        if (!saved || saved.length === 0) {
            root.activate(root.model.index(0, 0));
            return;
        }
        root._restoringSelection = true;
        let parentIdx = root.model.index(-1, -1);
        let foundIdx = root.model.index(-1, -1);
        for (let depth = 0; depth < saved.length; ++depth) {
            const target = saved[depth];
            const count = root.model.rowCount(parentIdx);
            let matched = false;
            for (let r = 0; r < count; ++r) {
                const candidate = root.model.index(r, 0, parentIdx);
                const lbl = root.model.data(candidate, Qt.DisplayRole);
                if (lbl && lbl.toString() === target) {
                    foundIdx = candidate;
                    if (depth < saved.length - 1) {
                        if (root.model.hasChildren(candidate)) {
                            const treeRow = featureView.rowAtIndex(candidate);
                            if (treeRow >= 0 && !featureView.isExpanded(treeRow)) {
                                featureView.expand(treeRow);
                            }
                        }
                        parentIdx = candidate;
                    }
                    matched = true;
                    break;
                }
            }
            if (!matched) {
                foundIdx = root.model.index(-1, -1);
                break;
            }
        }
        if (foundIdx.valid) {
            const row = featureView.rowAtIndex(foundIdx);
            if (row >= 0) {
                root.selectRow(row);
            }
            root.activate(foundIdx);
        } else {
            root.activate(root.model.index(0, 0));
        }
        root._restoringSelection = false;
    }

    // Reading the databases on USB drives, and browsing folders (FOLDER, e.g.
    // on SD cards), needs more than the music permission
    signal storageAccessNeeded(bool forFolders)

    function checkStorageAccess(index) {
        // SidebarModel::IconNameRole
        const icon = root.model.data(index, Qt.UserRole + 1);
        if (icon !== "rekordbox" && icon !== "enginedj" && icon !== "computer") {
            return;
        }
        if (!Mixxx.MobileLibrary.hasFullStorageAccess()) {
            root.storageAccessNeeded(icon === "computer");
        }
        // Opened on purpose: asks again for the USB permission of sticks
        // whose earlier request was dismissed
        Mixxx.MobileLibrary.allowUsbPermissionRequests();
    }

    function currentRow() {
        return featureView.rowAtIndex(featureSelection.currentIndex);
    }
    function selectRow(row) {
        featureSelection.setCurrentIndex(featureView.index(row, 0), ItemSelectionModel.ClearAndSelect | ItemSelectionModel.Rows);
        featureView.positionViewAtRow(row, TableView.Contain);
    }
    function moveSelection(offset) {
        if (featureView.rows <= 0) {
            return;
        }
        const row = root.currentRow();
        root.selectRow(row < 0 ? 0 : Math.max(0, Math.min(featureView.rows - 1, row + offset)));
    }
    // Opens the selected source. Returns true if the track list is what the
    // user wants to browse next: for an item without children, or for a
    // folder or playlist whose children are already shown (its own tracks
    // are loaded too). The top level sections only open and close.
    function activate(index) {
        const label = root.model.data(index, Qt.DisplayRole);
        root.activeLabel = label ? label.toString() : "";
        // A drive is a direct child of the Rekordbox or Engine DJ section;
        // SidebarModel::IconNameRole
        const parent = index.parent;
        const sectionIcon = parent.valid && !parent.parent.valid ? root.model.data(parent, Qt.UserRole + 1) : "";
        root.activeIsDrive = sectionIcon === "rekordbox" || sectionIcon === "enginedj";
        if (!root._restoringSelection && index && index.valid) {
            Mixxx.Library.setLastBrowserPath(root.indexPath(index));
        }
        root.model.activate(index);
    }
    function activateCurrent() {
        const row = root.currentRow();
        if (row < 0) {
            root.selectRow(0);
            return false;
        }
        const index = featureView.index(row, 0);
        root.checkStorageAccess(index);
        root.activate(index);
        if (!root.model.hasChildren(index)) {
            return true;
        }
        if (!index.parent.valid) {
            featureView.toggleExpanded(row);
            return false;
        }
        if (featureView.isExpanded(row)) {
            return true;
        }
        featureView.expand(row);
        return false;
    }
    // Collapses the selected source or moves to its parent
    function collapseCurrent() {
        const row = root.currentRow();
        if (row < 0) {
            return;
        }
        if (featureView.isExpanded(row)) {
            featureView.collapse(row);
            return;
        }
        const parentIndex = featureView.index(row, 0).parent;
        if (parentIndex.valid) {
            const parentRow = featureView.rowAtIndex(parentIndex);
            featureView.collapse(parentRow);
            root.selectRow(parentRow);
        }
    }

    color: "#11151D"
    border.color: highlighted ? "#18C8FF" : "#242B38"
    border.width: highlighted ? 2 : 1

    Component.onCompleted: {
        Qt.callLater(function() {
            root.restoreLastSelection();
        });
    }

    Rectangle {
        anchors.fill: parent
        anchors.margins: 2
        color: "#0D1016"
        radius: 5

        ColumnLayout {
            anchors.fill: parent
            spacing: 0

            ScrollView {
                Layout.fillHeight: true
                Layout.fillWidth: true

                TreeView {
                    id: featureView

                    Layout.fillWidth: true
                    clip: true
                    model: root.model
                    selectionModel: featureSelection

                    // Collapse top-level Playlists section to exactly 0 px so TreeView leaves no black gap
                    rowHeightProvider: function(row) {
                        const idx = featureView.index(row, 0);
                        if (!idx.valid || idx.parent.valid) {
                            return -1;
                        }
                        const iconName = root.model.data(idx, Qt.UserRole + 1);
                        const lbl = (root.model.data(idx, Qt.DisplayRole) || "").toString();
                        if (iconName === "playlist" || lbl === qsTr("Playlists") || lbl === "Listas de reproducción") {
                            return 0;
                        }
                        return -1;
                    }

                    delegate: FocusScope {
                        required property int column
                        required property bool current
                        required property int depth
                        required property bool expanded
                        required property int hasChildren
                        required property var icon
                        readonly property real indentation: 12
                        // modelIndex() changed its signature after Qt 6.4.2, index() is unambiguous
                        // See https://github.com/mixxxdj/mixxx/pull/14514#issuecomment-2770811094 for further details
                        readonly property var index: treeView.index(row, column)

                        // Rotate indicator when expanded by the user
                        // (requires TreeView to have a selectionModel)
                        property Animation indicatorAnimation: NumberAnimation {
                            duration: 100
                            easing.type: Easing.OutQuart
                            from: expanded ? 0 : 90
                            property: "rotation"
                            target: indicator
                            to: expanded ? 90 : 0
                        }
                        required property bool isTreeNode
                        required property string label
                        readonly property real padding: 4
                        required property int row

                        // Assigned to by TreeView:
                        required property TreeView treeView

                        readonly property bool isHiddenPlaylistSection: depth === 0 && (icon === "playlist" || label === qsTr("Playlists") || label === "Listas de reproducción")
                        visible: !isHiddenPlaylistSection
                        implicitHeight: isHiddenPlaylistSection ? 0 : Math.max(depth == 0 ? 44 : 40, labelItem.implicitHeight + 12)
                        implicitWidth: treeView.width

                        TableView.onPooled: indicatorAnimation.complete()
                        TableView.onReused: if (current)
                            indicatorAnimation.start()
                        onExpandedChanged: indicator.rotation = expanded ? 90 : 0

                        Rectangle {
                            id: background

                            anchors.fill: parent
                            color: depth == 0 ? Theme.midGray2 : 'transparent'

                            MouseArea {
                                id: rowMouseArea

                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                anchors.fill: parent
                                hoverEnabled: true

                                onClicked: event => {
                                    treeView.selectionModel.setCurrentIndex(treeView.index(row, 0), ItemSelectionModel.ClearAndSelect | ItemSelectionModel.Rows);
                                    root.checkStorageAccess(index);
                                    root.activate(index);
                                    if (isTreeNode && hasChildren) {
                                        treeView.toggleExpanded(row);
                                    }
                                    event.accepted = true;
                                }
                                onPressAndHold: {
                                    if (depth > 0 && label && label.toString().trim().length > 0) {
                                        collectionAutoDjPopup.collectionName = label.toString().trim();
                                        collectionAutoDjPopup.addedMsg = "";
                                        collectionAutoDjPopup.open();
                                    }
                                }
                            }
                            Rectangle {
                                anchors.bottom: parent.bottom
                                anchors.left: parent.left
                                anchors.leftMargin: 4 + Math.min(depth, 3) * 8
                                anchors.right: parent.right
                                anchors.top: parent.top
                                color: current ? Theme.midGray : 'transparent'
                                width: 25

                                // The features give the name of their icon
                                Image {
                                    id: lineIcon

                                    anchors.left: parent.left
                                    anchors.verticalCenter: parent.verticalCenter
                                    height: 20
                                    source: depth == 0 && icon ? "qrc:/images/library/ic_library_" + icon + ".svg" : ""
                                    sourceSize.height: 20
                                    sourceSize.width: 20
                                    visible: depth == 0 && !!icon
                                    width: 20
                                }
                                Label {
                                    id: indicator

                                    color: Theme.textColor
                                    // "▶" is drawn as an emoji on Android
                                    font.bold: true
                                    font.pixelSize: 20
                                    text: "›"
                                    visible: isTreeNode && hasChildren

                                    anchors {
                                        right: parent.right
                                        rightMargin: 30
                                        verticalCenter: parent.verticalCenter
                                    }
                                }
                                Label {
                                    id: labelItem

                                    anchors.left: parent.left
                                    anchors.leftMargin: lineIcon.visible ? 26 : 4
                                    anchors.right: smartBadge.visible ? smartBadge.left : parent.right
                                    anchors.rightMargin: smartBadge.visible ? 4 : (isTreeNode && hasChildren ? 46 : 6)
                                    anchors.verticalCenter: parent.verticalCenter
                                    clip: true
                                    wrapMode: Text.Wrap
                                    color: Theme.textColor
                                    font.pixelSize: 13
                                    font.weight: depth == 0 ? Font.Bold : Font.Medium
                                    text: label
                                }
                                Rectangle {
                                    id: smartBadge
                                    visible: depth > 0 && Mixxx.MobileLibrary.isSmartCrate(label)
                                    anchors.right: parent.right
                                    anchors.rightMargin: isTreeNode && hasChildren ? 46 : 8
                                    anchors.verticalCenter: parent.verticalCenter
                                    color: "#075985"
                                    border.color: "#0ea5e9"
                                    border.width: 1
                                    radius: 3
                                    width: smartTxt.implicitWidth + 8
                                    height: 16
                                    Text {
                                        id: smartTxt
                                        anchors.centerIn: parent
                                        color: "#7dd3fc"
                                        font.pixelSize: 9
                                        font.bold: true
                                        text: "SMART"
                                    }
                                }
                                Item {
                                    id: newItem

                                    height: parent.height
                                    width: 28
                                    visible: isTreeNode && hasChildren

                                    anchors {
                                        right: parent.right
                                        rightMargin: 10
                                        verticalCenter: parent.verticalCenter
                                    }
                                    Rectangle {
                                        anchors.centerIn: parent
                                        height: parent.height
                                        width: 30

                                        gradient: Gradient {
                                            orientation: Gradient.Horizontal

                                            GradientStop {
                                                color: Theme.librarySunkenBackgroundColor
                                                position: 1
                                            }
                                            GradientStop {
                                                color: 'transparent'
                                                position: 0
                                            }
                                        }
                                    }
                                    Rectangle {
                                        anchors.right: parent.right
                                        anchors.rightMargin: 5
                                        anchors.verticalCenter: parent.verticalCenter
                                        border.color: Theme.white
                                        border.width: 2
                                        color: 'transparent'
                                        height: 20
                                        radius: 20
                                        width: 20

                                        Shape {
                                            anchors.fill: parent
                                            anchors.margins: 4

                                            ShapePath {
                                                capStyle: ShapePath.RoundCap
                                                fillColor: Theme.white
                                                startX: 6
                                                startY: 0
                                                strokeWidth: 2

                                                PathLine {
                                                    x: 6
                                                    y: 12
                                                }
                                                PathLine {
                                                    x: 6
                                                    y: 8
                                                }
                                            }
                                            ShapePath {
                                                capStyle: ShapePath.RoundCap
                                                fillColor: Theme.white
                                                startX: 0
                                                startY: 6
                                                strokeWidth: 2

                                                PathLine {
                                                    x: 12
                                                    y: 6
                                                }
                                                PathLine {
                                                    x: 8
                                                    y: 6
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    Popup {
        id: collectionAutoDjPopup
        property string collectionName: ""
        property string addedMsg: ""
        anchors.centerIn: Overlay.overlay
        width: 270
        modal: true
        padding: 12
        background: Rectangle {
            color: "#121722"
            border.color: "#22c55e"
            border.width: 1.5
            radius: 10
        }
        contentItem: ColumnLayout {
            spacing: 8
            Text {
                Layout.fillWidth: true
                text: "AUTO DJ · " + collectionAutoDjPopup.collectionName
                color: "#86efac"
                font.bold: true
                font.pixelSize: 13
                elide: Text.ElideRight
            }
            Text {
                Layout.fillWidth: true
                visible: collectionAutoDjPopup.addedMsg.length > 0
                text: collectionAutoDjPopup.addedMsg
                color: "#00e5ff"
                font.bold: true
                font.pixelSize: 11
            }
            Skin.Button {
                Layout.fillWidth: true
                Layout.preferredHeight: 34
                backgroundColor: "#14532d"
                normalColor: "#ffffff"
                font.bold: true
                font.pixelSize: 11
                text: qsTr("➕ Agregar todo a Auto DJ")
                onClicked: {
                    const n = Mixxx.MobileLibrary.addCollectionToAutoDj(collectionAutoDjPopup.collectionName, false);
                    collectionAutoDjPopup.addedMsg = n > 0
                        ? qsTr("✓ %1 pistas agregadas a Auto DJ").arg(n)
                        : qsTr("No se encontraron pistas en esta colección");
                }
            }
            Skin.Button {
                Layout.fillWidth: true
                Layout.preferredHeight: 34
                backgroundColor: "#0c4a6e"
                normalColor: "#ffffff"
                font.bold: true
                font.pixelSize: 11
                text: qsTr("⏭ Poner siguiente en Auto DJ")
                onClicked: {
                    const n = Mixxx.MobileLibrary.addCollectionToAutoDj(collectionAutoDjPopup.collectionName, true);
                    collectionAutoDjPopup.addedMsg = n > 0
                        ? qsTr("✓ %1 pistas puestas al inicio de Auto DJ").arg(n)
                        : qsTr("No se encontraron pistas en esta colección");
                }
            }
            Skin.Button {
                Layout.fillWidth: true
                Layout.preferredHeight: 30
                backgroundColor: "#1e293b"
                normalColor: "#cfd8dc"
                font.bold: true
                font.pixelSize: 10
                text: qsTr("Cerrar")
                onClicked: collectionAutoDjPopup.close()
            }
        }
    }
}
