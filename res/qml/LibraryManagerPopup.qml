import QtQuick
import QtQuick.Layouts
import QtQuick.Controls 2.15
import Mixxx 1.0 as Mixxx
import "." as Skin
import "Theme"

Popup {
    id: root

    signal statusMessage(string message)

    property var sourcesList: []
    property bool hasStorageAccess: true
    property string pendingPath: ""
    property bool pendingRescan: false
    property bool showFolderBrowser: false
    property string currentPath: "/storage/emulated/0/Music"
    property var subDirs: []
    property string inlineMessage: ""
    property bool inlineIsWarning: false

    readonly property bool isScanning: Mixxx.Library
            ? (Mixxx.Library.libraryScanActive || (Mixxx.Library.scanner && Mixxx.Library.scanner.running))
            : false

    modal: true
    anchors.centerIn: Overlay.overlay
    width: Math.min(600, (Overlay.overlay ? Overlay.overlay.width : 640) - 24)
    height: Math.min(520, (Overlay.overlay ? Overlay.overlay.height : 540) - 24)
    padding: 14

    function isRootBlocked(path) {
        const p = (path || "").replace(/\/+$/, "");
        return p === "" || p === "/" || p === "/storage" || p === "/storage/emulated" || p === "/storage/emulated/0";
    }

    function refreshAll() {
        if (Mixxx.MobileLibrary && Mixxx.MobileLibrary.hasFullStorageAccess) {
            root.hasStorageAccess = Mixxx.MobileLibrary.hasFullStorageAccess();
        }
        if (Mixxx.MobileLibrary && Mixxx.MobileLibrary.getSourcesList) {
            root.sourcesList = Mixxx.MobileLibrary.getSourcesList();
        }
        if (root.showFolderBrowser && Mixxx.MobileLibrary && Mixxx.MobileLibrary.getSubDirectories) {
            root.subDirs = Mixxx.MobileLibrary.getSubDirectories(root.currentPath);
        }
    }

    function isAdded(path) {
        for (var i = 0; i < root.sourcesList.length; i++) {
            if (root.sourcesList[i].path === path) return true;
        }
        return false;
    }

    function showInfo(msg, isWarning) {
        root.inlineMessage = msg;
        root.inlineIsWarning = !!isWarning;
        root.statusMessage(msg);
    }

    function addAndScan(path) {
        if (root.isRootBlocked(path)) {
            root.showInfo(qsTr("⚠️ Elige una subcarpeta (ej. Music o Downloads), no la raíz del teléfono."), true);
            return;
        }
        if (Mixxx.MobileLibrary && Mixxx.MobileLibrary.addSourcePath) {
            const ok = Mixxx.MobileLibrary.addSourcePath(path);
            if (!ok) {
                if (Mixxx.MobileLibrary && !Mixxx.MobileLibrary.hasFullStorageAccess()) {
                    root.showInfo(qsTr("⚠️ No se pudo abrir %1 (revisa permiso de almacenamiento).").arg(path), true);
                } else {
                    root.showInfo(qsTr("⚠️ No se pudo abrir la carpeta: %1").arg(path), true);
                }
                return;
            }
            if (Mixxx.Library && Mixxx.Library.rescanLibrary) {
                Mixxx.Library.rescanLibrary();
            }
            root.refreshAll();
            root.showInfo(qsTr("✅ Carpeta agregada y escaneando: %1").arg(path), false);
        }
    }

    function removeFolder(path) {
        if (Mixxx.MobileLibrary && Mixxx.MobileLibrary.removeSourcePath) {
            Mixxx.MobileLibrary.removeSourcePath(path);
            if (Mixxx.Library && Mixxx.Library.rescanLibrary) {
                Mixxx.Library.rescanLibrary();
            }
            root.refreshAll();
            root.showInfo(qsTr("🗑 Carpeta quitada: %1").arg(path), false);
        }
    }

    function rescanAndClean() {
        if (Mixxx.Library && Mixxx.Library.purgeMissingTracksAndRescan) {
            Mixxx.Library.purgeMissingTracksAndRescan();
            root.showInfo(qsTr("🔄 Limpiando enlaces rotos y reescaneando biblioteca..."), false);
        } else if (Mixxx.Library && Mixxx.Library.rescanLibrary) {
            Mixxx.Library.rescanLibrary();
            root.showInfo(qsTr("🔄 Reescaneando biblioteca..."), false);
        }
    }

    onAboutToShow: {
        root.inlineMessage = "";
        if (Mixxx.MobileLibrary && Mixxx.MobileLibrary.defaultMusicDirectory) {
            root.currentPath = Mixxx.MobileLibrary.defaultMusicDirectory();
        }
        root.refreshAll();
    }

    Connections {
        target: Qt.application

        function onStateChanged() {
            if (Qt.application.state === Qt.ApplicationActive && root.visible) {
                root.refreshAll();
                if (root.hasStorageAccess) {
                    if (root.pendingPath.length > 0) {
                        const p = root.pendingPath;
                        root.pendingPath = "";
                        root.addAndScan(p);
                    } else if (root.pendingRescan) {
                        root.pendingRescan = false;
                        root.rescanAndClean();
                    }
                }
            }
        }
    }

    Connections {
        target: Mixxx.MobileLibrary

        function onSourcesChanged() {
            if (root.visible) root.refreshAll();
        }
    }

    Connections {
        target: Mixxx.Library

        function onLibraryScanActiveChanged() {
            if (root.visible) root.refreshAll();
        }
    }

    background: Rectangle {
        color: "#121722"
        border.color: "#00e676"
        border.width: 2
        radius: 10
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 10

        // Header
        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Text {
                Layout.fillWidth: true
                color: "#69f0ae"
                font.bold: true
                font.pixelSize: 15
                text: qsTr("📁 Carpetas de Música y Escaneo")
            }

            Rectangle {
                Layout.preferredHeight: 24
                Layout.preferredWidth: scanBadge.implicitWidth + 14
                radius: 12
                color: root.isScanning ? "#ff910022" : "#00e67622"
                border.color: root.isScanning ? "#ff9100" : "#00e676"
                border.width: 1

                Text {
                    id: scanBadge
                    anchors.centerIn: parent
                    font.pixelSize: 10
                    font.bold: true
                    color: root.isScanning ? "#ff9100" : "#00e676"
                    text: root.isScanning ? qsTr("⏳ Escaneando...") : qsTr("✔ Lista")
                }
            }

            Skin.Button {
                Layout.preferredHeight: 30
                Layout.preferredWidth: 74
                activeColor: "#ff5252"
                backgroundColor: "#222733"
                normalColor: "#ffffff"
                text: qsTr("Cerrar")
                font.bold: true
                font.pixelSize: 11
                onClicked: root.close()
            }
        }

        // Permission Warning Banner (if missing All Files Access)
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: permRow.implicitHeight + 14
            visible: !root.hasStorageAccess
            radius: 6
            color: "#3a2208"
            border.color: "#ff9100"
            border.width: 1

            RowLayout {
                id: permRow
                anchors.fill: parent
                anchors.margins: 7
                spacing: 8

                Text {
                    Layout.fillWidth: true
                    color: "#ffe082"
                    font.pixelSize: 11
                    wrapMode: Text.WordWrap
                    text: qsTr("⚠️ Falta el permiso 'Acceso a todos los archivos'. Sin él, Mixxx no puede leer carpetas del teléfono ni SD.")
                }

                Skin.Button {
                    Layout.preferredHeight: 30
                    Layout.preferredWidth: 135
                    activeColor: "#ff9100"
                    backgroundColor: "#e65100"
                    normalColor: "#ffffff"
                    font.bold: true
                    font.pixelSize: 10
                    text: qsTr("Conceder permiso")
                    onClicked: {
                        root.pendingRescan = true;
                        Mixxx.MobileLibrary.requestFullStorageAccess();
                    }
                }
            }
        }

        // Inline status feedback
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: statusLabel.implicitHeight + 10
            visible: root.inlineMessage.length > 0
            radius: 6
            color: root.inlineIsWarning ? "#3a2208" : "#103522"
            border.color: root.inlineIsWarning ? "#ff9100" : "#00e676"
            border.width: 1

            Text {
                id: statusLabel
                anchors.fill: parent
                anchors.margins: 5
                color: root.inlineIsWarning ? "#ffe082" : "#69f0ae"
                font.pixelSize: 11
                wrapMode: Text.WordWrap
                text: root.inlineMessage
            }
        }

        ScrollView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            contentWidth: availableWidth

            ColumnLayout {
                width: parent.width
                spacing: 10

                // 1. Active Folders + Rescan/Clean button
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Text {
                        Layout.fillWidth: true
                        color: "#b0bec5"
                        font.bold: true
                        font.pixelSize: 12
                        text: qsTr("Carpetas activas (%1):").arg(root.sourcesList ? root.sourcesList.length : 0)
                    }

                    Skin.Button {
                        Layout.preferredHeight: 30
                        Layout.preferredWidth: 175
                        activeColor: "#ff9100"
                        backgroundColor: "#2b1d12"
                        normalColor: "#ffcc80"
                        font.bold: true
                        font.pixelSize: 10
                        enabled: !root.isScanning
                        text: root.isScanning ? qsTr("⏳ Escaneando...") : qsTr("🔄 Reescanear y Limpiar")
                        onClicked: root.rescanAndClean()
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 4

                    Repeater {
                        model: root.sourcesList

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 40
                            radius: 6
                            color: "#161b24"
                            border.color: "#283344"
                            border.width: 1

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 8
                                anchors.rightMargin: 8
                                spacing: 8

                                Text { text: "📁"; font.pixelSize: 14 }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 1

                                    Text {
                                        Layout.fillWidth: true
                                        text: modelData.path
                                        color: "#ffffff"
                                        font.bold: true
                                        font.pixelSize: 11
                                        elide: Text.ElideMiddle
                                    }

                                    Text {
                                        text: qsTr("%1 pistas").arg(modelData.trackCount || 0)
                                        color: "#00e5ff"
                                        font.pixelSize: 10
                                    }
                                }

                                Skin.Button {
                                    Layout.preferredHeight: 26
                                    Layout.preferredWidth: 74
                                    activeColor: "#ff5252"
                                    backgroundColor: "#421e24"
                                    normalColor: "#ff8a80"
                                    font.bold: true
                                    font.pixelSize: 10
                                    text: qsTr("🗑 Quitar")
                                    onClicked: root.removeFolder(modelData.path)
                                }
                            }
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 34
                        radius: 6
                        color: "#1c212c"
                        visible: !root.sourcesList || root.sourcesList.length === 0

                        Text {
                            anchors.centerIn: parent
                            color: "#ffb74d"
                            font.pixelSize: 11
                            text: qsTr("⚠️ No hay carpetas agregadas. Toca una ubicación abajo.")
                        }
                    }
                }

                // 2. Quick-Add 1-Tap Shortcuts
                Text {
                    color: "#b0bec5"
                    font.bold: true
                    font.pixelSize: 12
                    text: qsTr("Agregar carpeta rápida:")
                }

                Flow {
                    Layout.fillWidth: true
                    spacing: 6

                    Skin.Button {
                        height: 30
                        width: 145
                        activeColor: "#00e676"
                        backgroundColor: root.isAdded("/storage/emulated/0/Music") ? "#004d40" : "#1a2533"
                        normalColor: "#ffffff"
                        font.bold: true
                        font.pixelSize: 10
                        text: (root.isAdded("/storage/emulated/0/Music") ? "✔ " : "+ ") + "🎵 Music"
                        onClicked: root.addAndScan("/storage/emulated/0/Music")
                    }

                    Skin.Button {
                        height: 30
                        width: 155
                        activeColor: "#00e676"
                        backgroundColor: root.isAdded("/storage/emulated/0/Download") ? "#004d40" : "#1a2533"
                        normalColor: "#ffffff"
                        font.bold: true
                        font.pixelSize: 10
                        text: (root.isAdded("/storage/emulated/0/Download") ? "✔ " : "+ ") + "📥 Downloads"
                        onClicked: root.addAndScan("/storage/emulated/0/Download")
                    }

                    Skin.Button {
                        height: 30
                        width: 135
                        activeColor: "#00e676"
                        backgroundColor: root.isAdded("/storage/emulated/0/Mixxx") ? "#004d40" : "#1a2533"
                        normalColor: "#ffffff"
                        font.bold: true
                        font.pixelSize: 10
                        text: (root.isAdded("/storage/emulated/0/Mixxx") ? "✔ " : "+ ") + "💽 Mixxx"
                        onClicked: root.addAndScan("/storage/emulated/0/Mixxx")
                    }

                    Repeater {
                        model: root.visible && Mixxx.MobileLibrary ? Mixxx.MobileLibrary.removableVolumes() : []

                        Skin.Button {
                            required property var modelData
                            height: 30
                            width: Math.max(150, implicitWidth + 20)
                            activeColor: "#00e676"
                            backgroundColor: root.isAdded(modelData.path) ? "#004d40" : "#1a2533"
                            normalColor: "#ffffff"
                            font.bold: true
                            font.pixelSize: 10
                            text: (root.isAdded(modelData.path) ? "✔ " : "+ ") + (modelData.kind === "sd" ? "💾 " : "🔌 ") + modelData.name
                            onClicked: root.addAndScan(modelData.path)
                        }
                    }
                }

                // 3. Collapsible Folder Browser
                Skin.Button {
                    Layout.preferredHeight: 32
                    Layout.preferredWidth: 210
                    activeColor: "#00e5ff"
                    backgroundColor: root.showFolderBrowser ? "#00363a" : "#1e2736"
                    normalColor: "#80d8ff"
                    font.bold: true
                    font.pixelSize: 11
                    text: root.showFolderBrowser ? qsTr("▲ Ocultar explorador") : qsTr("📂 Explorar otra carpeta...")
                    onClicked: {
                        root.showFolderBrowser = !root.showFolderBrowser;
                        if (root.showFolderBrowser) {
                            root.refreshAll();
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 210
                    visible: root.showFolderBrowser
                    radius: 6
                    color: "#0e131d"
                    border.color: "#283344"
                    border.width: 1

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 8
                        spacing: 6

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            Skin.Button {
                                Layout.preferredHeight: 30
                                Layout.preferredWidth: 46
                                text: "⬆"
                                font.bold: true
                                onClicked: {
                                    const p = root.currentPath;
                                    const idx = p.lastIndexOf("/");
                                    root.currentPath = idx > 0 ? p.substring(0, idx) : "/storage/emulated/0";
                                    root.refreshAll();
                                }
                            }

                            Text {
                                Layout.fillWidth: true
                                color: "#80d8ff"
                                elide: Text.ElideMiddle
                                font.bold: true
                                font.pixelSize: 11
                                text: root.currentPath
                            }

                            Skin.Button {
                                Layout.preferredHeight: 30
                                Layout.preferredWidth: 165
                                activeColor: "#00e676"
                                backgroundColor: root.isRootBlocked(root.currentPath) ? "#222733" : "#103522"
                                normalColor: root.isRootBlocked(root.currentPath) ? "#78909c" : "#69f0ae"
                                font.bold: true
                                font.pixelSize: 10
                                enabled: !root.isRootBlocked(root.currentPath)
                                text: qsTr("+ Agregar esta carpeta")
                                onClicked: root.addAndScan(root.currentPath)
                            }
                        }

                        ListView {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            clip: true
                            spacing: 4
                            model: root.subDirs

                            delegate: Rectangle {
                                required property string modelData
                                width: ListView.view.width
                                height: 32
                                radius: 5
                                color: "#161b24"
                                border.color: "#283344"
                                border.width: 1

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.margins: 6
                                    spacing: 8

                                    Text { text: "📁"; font.pixelSize: 13 }

                                    Text {
                                        Layout.fillWidth: true
                                        color: "#ffffff"
                                        elide: Text.ElideRight
                                        font.pixelSize: 11
                                        text: modelData
                                    }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    onClicked: {
                                        var base = root.currentPath;
                                        if (!base.endsWith("/")) base += "/";
                                        root.currentPath = base + modelData;
                                        root.refreshAll();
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
