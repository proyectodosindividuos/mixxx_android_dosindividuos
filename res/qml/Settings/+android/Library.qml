import QtQuick
import QtQuick.Layouts
import QtQuick.Controls 2.15
import Mixxx 1.0 as Mixxx
import "." as SettingComponents
import ".." as Skin
import "../Theme"

Category {
    id: root

    property bool dirty: false
    property var sourcesList: []
    property bool hasStorageAccess: true
    property var backupList: []
    property string backupMessage: ""
    property bool backupError: false

    function refreshBackups() {
        root.backupList = Mixxx.MobileLibrary.backups();
    }

    // "2026-10-22_14-05-09" -> "2026-10-22  14:05:09"
    function backupLabel(name) {
        return name.replace("_", "  ").replace(/-(\d\d)-(\d\d)$/, ":$1:$2");
    }
    readonly property bool isScanning: Mixxx.Library ? (Mixxx.Library.libraryScanActive || (Mixxx.Library.scanner && Mixxx.Library.scanner.running)) : false

    function totalIndexedTracks() {
        var total = 0;
        if (!root.sourcesList) return 0;
        for (var i = 0; i < root.sourcesList.length; i++) {
            total += (root.sourcesList[i].trackCount || 0);
        }
        return total;
    }

    function refreshSources() {
        if (Mixxx.MobileLibrary && Mixxx.MobileLibrary.hasFullStorageAccess) {
            root.hasStorageAccess = Mixxx.MobileLibrary.hasFullStorageAccess();
        }
        if (Mixxx.MobileLibrary && Mixxx.MobileLibrary.getSourcesList) {
            root.sourcesList = Mixxx.MobileLibrary.getSourcesList();
        }
    }

    function load() {
        root.refreshSources();
        root.refreshBackups();
        if (Mixxx.StreamingManager) {
            Mixxx.StreamingManager.refreshCacheSize();
        }
    }

    function save() {
        root.dirty = false;
    }

    label: qsTr("Music Library")

    Component.onCompleted: {
        root.load();
    }

    Connections {
        target: Mixxx.MobileLibrary

        function onSourcesChanged() {
            root.refreshSources();
        }
    }

    Connections {
        target: Mixxx.Library

        function onLibraryScanActiveChanged() {
            root.refreshSources();
        }
    }

    ScrollView {
        id: scrollView
        anchors.bottom: libraryAction.visible ? libraryAction.top : parent.bottom
        anchors.bottomMargin: libraryAction.visible ? 8 : 0
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        clip: true
        contentWidth: availableWidth

        ColumnLayout {
            width: scrollView.availableWidth
            spacing: 12

            // ================= 1. CARPETAS DE MÚSICA LOCAL =================
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: localCol.implicitHeight + 24
                color: "#1D2128"
                radius: 8
                border.color: "#323945"
                border.width: 1

                ColumnLayout {
                    id: localCol
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 10

                    // Header row
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        Rectangle { width: 8; height: 8; radius: 4; color: "#12B76A" }

                        Text {
                            text: qsTr("CARPETAS DE MÚSICA LOCAL")
                            font.bold: true
                            font.pixelSize: 12
                            font.letterSpacing: 0.6
                            color: "#EEF2F7"
                            Layout.fillWidth: true
                        }

                        Rectangle {
                            Layout.preferredHeight: 24
                            Layout.preferredWidth: scannerStatusText.implicitWidth + 16
                            radius: 6
                            color: root.isScanning ? "#3A2810" : "#122B20"
                            border.color: root.isScanning ? "#FF6A1A" : "#12B76A"
                            border.width: 1

                            Text {
                                id: scannerStatusText
                                anchors.centerIn: parent
                                font.pixelSize: 10
                                font.bold: true
                                color: root.isScanning ? "#FFB347" : "#34D399"
                                text: root.isScanning ? qsTr("Escaneando...") : qsTr("✓ Colección lista")
                            }
                        }
                    }

                    Text {
                        text: qsTr("Elige las carpetas de tu dispositivo donde guardas tu música. Mixxx las indexará automáticamente.")
                        font.pixelSize: 11
                        color: "#98A2B3"
                        wrapMode: Text.WordWrap
                        Layout.fillWidth: true
                    }

                    // Compact OLED summary + unified UiButton
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 10

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 40
                            color: "#0C0E12"
                            radius: 6
                            border.color: root.hasStorageAccess ? "#2A303A" : "#FF6A1A"
                            border.width: 1

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10
                                spacing: 8

                                Text {
                                    text: root.hasStorageAccess ? "✓" : "!"
                                    font.pixelSize: 12
                                    font.bold: true
                                    color: root.hasStorageAccess ? "#12B76A" : "#FF6A1A"
                                }

                                Text {
                                    Layout.fillWidth: true
                                    font.pixelSize: 11
                                    font.family: "monospace"
                                    color: "#EEF2F7"
                                    elide: Text.ElideRight
                                    text: root.hasStorageAccess
                                          ? qsTr("%1 carpetas activas · %2 pistas indexadas").arg(root.sourcesList ? root.sourcesList.length : 0).arg(root.totalIndexedTracks())
                                          : qsTr("Falta permiso 'Acceso a todos los archivos' · %1 carpetas").arg(root.sourcesList ? root.sourcesList.length : 0)
                                }
                            }
                        }

                        SettingComponents.UiButton {
                            Layout.preferredHeight: 40
                            accentColor: "#12B76A"
                            variant: "primary"
                            text: qsTr("GESTIONAR CARPETAS")
                            onClicked: libraryManagerPopup.open()
                        }
                    }
                }
            }

            // ================= 2. CACHÉ DE STREAMING (NAVIDROME / AUDIUS / TIDAL) =================
            Rectangle {
                visible: false
                Layout.fillWidth: true
                Layout.preferredHeight: streamingCol.implicitHeight + 24
                color: Theme.darkGray3
                radius: 8
                border.color: "#303440"
                border.width: 1

                ColumnLayout {
                    id: streamingCol
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 10

                    Text {
                        text: qsTr("☁️ Streaming storage & cache")
                        font.bold: true
                        font.pixelSize: 14
                        color: "#00e5ff"
                        Layout.fillWidth: true
                    }

                    Text {
                        text: qsTr("Tracks played from streaming (Deezer) are stored locally so playback continues without dropouts even if the internet connection is lost.")
                        font.pixelSize: 11
                        color: "#90a4ae"
                        wrapMode: Text.WordWrap
                        Layout.fillWidth: true
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 12

                        Rectangle {
                            Layout.preferredHeight: 40
                            Layout.fillWidth: true
                            color: "#181b24"
                            radius: 6
                            border.color: "#292f3d"
                            border.width: 1

                            RowLayout {
                                anchors.fill: parent
                                anchors.margins: 8
                                spacing: 8

                                Text {
                                    text: qsTr("💾 Space used:")
                                    font.pixelSize: 12
                                    color: "#b0bec5"
                                }

                                Text {
                                    text: {
                                        var bytes = Mixxx.StreamingManager ? Mixxx.StreamingManager.cacheSizeBytes : 0;
                                        if (bytes <= 0) return qsTr("0 MB (cache empty)");
                                        var mb = bytes / (1024 * 1024);
                                        if (mb > 1024) return (mb / 1024).toFixed(2) + " GB";
                                        return mb.toFixed(1) + " MB";
                                    }
                                    font.bold: true
                                    font.pixelSize: 13
                                    color: "#00e676"
                                }

                                // Shortened to the space left next to the size
                                Text {
                                    text: qsTr("Path: %1").arg(Mixxx.StreamingManager ? Mixxx.StreamingManager.cacheDirectory : "")
                                    font.pixelSize: 10
                                    color: "#607d8b"
                                    elide: Text.ElideMiddle
                                    horizontalAlignment: Text.AlignRight
                                    Layout.fillWidth: true
                                }
                            }
                        }

                        Skin.Button {
                            Layout.preferredHeight: 40
                            Layout.preferredWidth: 150
                            activeColor: "#ff5252"
                            backgroundColor: "#421e24"
                            normalColor: "#ff8a80"
                            font.bold: true
                            text: qsTr("🗑️ Clear cache")
                            onClicked: {
                                if (Mixxx.StreamingManager) {
                                    Mixxx.StreamingManager.clearCache();
                                }
                            }
                        }
                    }
                }
            }

            // ================= 3. DEEZER STREAMING SETTINGS (ARL / DEEMIX) =================
            Rectangle {
                visible: false
                Layout.fillWidth: true
                Layout.preferredHeight: deezerCol.implicitHeight + 24
                color: Theme.darkGray3
                radius: 8
                border.color: "#303440"
                border.width: 1

                ColumnLayout {
                    id: deezerCol
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 10

                    Text {
                        text: qsTr("🎧 Deezer Streaming & ARL")
                        font.bold: true
                        font.pixelSize: 14
                        color: "#b388ff"
                        Layout.fillWidth: true
                    }

                    Text {
                        text: qsTr("Configura tu cookie ARL de Deezer para descargas directas en máxima calidad o conéctate a tu servidor Deemix local. Si no tienes ARL, Mixxx utiliza automáticamente el motor de emparejamiento para descargar canciones completas.")
                        font.pixelSize: 11
                        color: "#90a4ae"
                        wrapMode: Text.WordWrap
                        Layout.fillWidth: true
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        Text {
                            text: qsTr("ARL Cookie:")
                            font.pixelSize: 12
                            color: "#b388ff"
                            font.bold: true
                        }

                        TextField {
                            id: settingsArlInput
                            Layout.fillWidth: true
                            Layout.preferredHeight: 38
                            placeholderText: qsTr("Pega aquí tu cookie ARL de Deezer...")
                            color: "#ffffff"
                            font.pixelSize: 11
                            text: Mixxx.StreamingManager ? Mixxx.StreamingManager.deezerArl : ""
                            background: Rectangle {
                                color: "#1c142c"
                                border.color: "#3d2466"
                                border.width: 1
                                radius: 4
                            }
                        }

                        Skin.Button {
                            Layout.preferredHeight: 38
                            Layout.preferredWidth: 90
                            activeColor: "#b388ff"
                            backgroundColor: "#4a148c"
                            normalColor: "#ffffff"
                            font.bold: true
                            text: qsTr("Guardar")
                            onClicked: {
                                if (Mixxx.StreamingManager) {
                                    Mixxx.StreamingManager.deezerArl = settingsArlInput.text.trim();
                                }
                            }
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        Text {
                            text: qsTr("Servidor Deemix (opcional):")
                            font.pixelSize: 11
                            color: "#9575cd"
                        }

                        TextField {
                            id: settingsDeemixInput
                            Layout.fillWidth: true
                            Layout.preferredHeight: 34
                            placeholderText: qsTr("http://192.168.0.X:6595 (opcional)")
                            color: "#ffffff"
                            font.pixelSize: 11
                            text: Mixxx.StreamingManager ? Mixxx.StreamingManager.deemixServerUrl : ""
                            background: Rectangle {
                                color: "#1c142c"
                                border.color: "#3d2466"
                                border.width: 1
                                radius: 4
                            }
                        }

                        Skin.Button {
                            Layout.preferredHeight: 34
                            Layout.preferredWidth: 90
                            activeColor: "#b388ff"
                            backgroundColor: "#311b92"
                            normalColor: "#ffffff"
                            font.bold: true
                            text: qsTr("Guardar")
                            onClicked: {
                                if (Mixxx.StreamingManager) {
                                    Mixxx.StreamingManager.deemixServerUrl = settingsDeemixInput.text.trim();
                                }
                            }
                        }
                    }
                }
            }

            // ================= LIBRARY BACKUP =================
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: backupCol.implicitHeight + 24
                color: "#1D2128"
                radius: 8
                border.color: "#323945"
                border.width: 1

                ColumnLayout {
                    id: backupCol
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 10

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8
                        Rectangle { width: 8; height: 8; radius: 4; color: "#3898EC" }
                        Text {
                            text: qsTr("COPIA DE SEGURIDAD DE LA LIBRERÍA")
                            font.bold: true
                            font.pixelSize: 12
                            font.letterSpacing: 0.6
                            color: "#EEF2F7"
                            Layout.fillWidth: true
                        }
                    }

                    Text {
                        text: qsTr("Guarda pistas, BPM, tonalidad, cues, playlists, cajas y ajustes en %1 para restaurar después.").arg(Mixxx.MobileLibrary.backupDirectory)
                        font.pixelSize: 11
                        color: "#98A2B3"
                        wrapMode: Text.WordWrap
                        Layout.fillWidth: true
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 12

                        SettingComponents.UiButton {
                            Layout.preferredHeight: 38
                            accentColor: "#12B76A"
                            variant: "primary"
                            enabled: !Mixxx.MobileLibrary.backupRunning
                            text: Mixxx.MobileLibrary.backupRunning ? qsTr("CREANDO COPIA...") : qsTr("HACER COPIA AHORA")
                            onClicked: {
                                root.backupError = false;
                                root.backupMessage = qsTr("Creando copia de seguridad...");
                                Mixxx.MobileLibrary.startBackup();
                            }
                        }

                        Connections {
                            target: Mixxx.MobileLibrary

                            function onBackupFinished(ok, message) {
                                root.backupError = !ok;
                                root.backupMessage = message;
                                root.refreshBackups();
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            text: root.backupMessage
                            font.pixelSize: 11
                            color: root.backupError ? "#ff8a80" : "#69f0ae"
                            wrapMode: Text.WordWrap
                        }
                    }

                    Text {
                        visible: root.backupList.length === 0
                        text: qsTr("No backups yet.")
                        font.pixelSize: 11
                        color: "#607d8b"
                    }

                    Repeater {
                        model: root.backupList

                        RowLayout {
                            id: backupRow

                            required property string modelData

                            Layout.fillWidth: true
                            spacing: 12

                            Text {
                                Layout.fillWidth: true
                                text: root.backupLabel(backupRow.modelData)
                                font.pixelSize: 13
                                color: Theme.white
                            }

                            Skin.Button {
                                Layout.preferredHeight: 36
                                Layout.preferredWidth: 130
                                activeColor: "#ffab40"
                                backgroundColor: "#3a2a14"
                                normalColor: "#ffd180"
                                font.bold: true
                                text: qsTr("Restore")
                                onClicked: {
                                    restorePopup.backupName = backupRow.modelData;
                                    restorePopup.open();
                                }
                            }
                        }
                    }
                }
            }

            // ================= REKORDBOX STICK BACKUP =================
            // Copies the Rekordbox export of a USB stick to the device, see
            // library/rekordbox/rekordboxdrivebackup.h
            Rectangle {
                id: driveBackupCard
                visible: false

                property string message: ""
                property bool messageIsError: false

                Layout.fillWidth: true
                Layout.preferredHeight: driveBackupCol.implicitHeight + 24
                color: Theme.darkGray3
                radius: 8
                border.color: "#303440"
                border.width: 1

                Connections {
                    target: Mixxx.MobileLibrary

                    function onDriveBackupFinished(message, error) {
                        driveBackupCard.message = message;
                        driveBackupCard.messageIsError = error;
                    }
                }

                ColumnLayout {
                    id: driveBackupCol
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 10

                    Text {
                        text: qsTr("🎛 Rekordbox stick backup")
                        font.bold: true
                        font.pixelSize: 14
                        color: "#00e5ff"
                        Layout.fillWidth: true
                    }

                    Text {
                        text: qsTr("Copies the Rekordbox export of a USB stick (playlists, analysis and tracks) to %1/<name>. The copy appears under Rekordbox in the library like the stick itself, also when the stick is not plugged in. Backing up the stick again only copies what changed, and deletes what was removed from the stick.").arg("/storage/emulated/0/Music/Mixxx/Rekordbox")
                        font.pixelSize: 11
                        color: "#90a4ae"
                        wrapMode: Text.WordWrap
                        Layout.fillWidth: true
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 12

                        Skin.Button {
                            Layout.preferredHeight: 40
                            Layout.preferredWidth: 170
                            enabled: !Mixxx.MobileLibrary.rekordboxDrivesLoading
                            activeColor: "#00e5ff"
                            backgroundColor: "#14303a"
                            normalColor: "#80deea"
                            font.bold: true
                            text: Mixxx.MobileLibrary.rekordboxDrivesLoading ? qsTr("Looking…") : qsTr("🔍 Find sticks")
                            onClicked: {
                                driveBackupCard.message = "";
                                Mixxx.MobileLibrary.refreshRekordboxDrives();
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            visible: !Mixxx.MobileLibrary.rekordboxDrivesLoading && Mixxx.MobileLibrary.rekordboxDrives.length === 0
                            text: qsTr("Plug in a stick and tap Find sticks.")
                            font.pixelSize: 11
                            color: "#607d8b"
                            wrapMode: Text.WordWrap
                        }
                    }

                    Repeater {
                        model: Mixxx.MobileLibrary.rekordboxDrives

                        RowLayout {
                            id: driveRow

                            required property var modelData

                            Layout.fillWidth: true
                            spacing: 12

                            Skin.TextField {
                                id: driveBackupName

                                Layout.fillWidth: true
                                Layout.preferredHeight: 40
                                enabled: !Mixxx.MobileLibrary.driveBackupRunning
                                font.pixelSize: 13
                                placeholderText: qsTr("Backup name")
                                text: driveRow.modelData.name
                            }

                            Skin.Button {
                                Layout.preferredHeight: 40
                                Layout.preferredWidth: 130
                                enabled: !Mixxx.MobileLibrary.driveBackupRunning && driveBackupName.text.trim().length > 0
                                activeColor: "#00e676"
                                backgroundColor: "#1b3a2a"
                                normalColor: "#69f0ae"
                                font.bold: true
                                text: qsTr("BACK UP")
                                onClicked: {
                                    const error = Mixxx.MobileLibrary.backUpRekordboxDrive(driveRow.modelData.path, driveBackupName.text.trim());
                                    driveBackupCard.messageIsError = error.length > 0;
                                    driveBackupCard.message = error;
                                }
                            }
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        visible: Mixxx.MobileLibrary.driveBackupRunning
                        spacing: 12

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 4

                            ProgressBar {
                                Layout.fillWidth: true
                                from: 0
                                to: 1
                                value: Mixxx.MobileLibrary.driveBackupProgress
                            }
                            Text {
                                Layout.fillWidth: true
                                text: Mixxx.MobileLibrary.driveBackupFilesTotal > 0 ? qsTr("%1 of %2 files").arg(Mixxx.MobileLibrary.driveBackupFilesDone).arg(Mixxx.MobileLibrary.driveBackupFilesTotal) : qsTr("Reading the stick…")
                                font.pixelSize: 11
                                color: Theme.white
                            }
                        }

                        Skin.Button {
                            Layout.preferredHeight: 40
                            Layout.preferredWidth: 130
                            activeColor: "#ff8a80"
                            backgroundColor: "#3a1b1b"
                            normalColor: "#ff8a80"
                            font.bold: true
                            text: qsTr("STOP")
                            onClicked: Mixxx.MobileLibrary.cancelDriveBackup()
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        visible: driveBackupCard.message.length > 0
                        text: driveBackupCard.message
                        font.pixelSize: 11
                        color: driveBackupCard.messageIsError ? "#ff8a80" : "#69f0ae"
                        wrapMode: Text.WordWrap
                    }
                }
            }

            // ================= 3. OPCIONES DE BÚSQUEDA Y METADATOS =================
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: searchCol.implicitHeight + 24
                color: Theme.darkGray3
                radius: 8
                border.color: "#303440"
                border.width: 1

                ColumnLayout {
                    id: searchCol
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 10

                    Text {
                        text: qsTr("🔍 Search & organization")
                        font.bold: true
                        font.pixelSize: 14
                        color: Theme.white
                        Layout.fillWidth: true
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 12

                        Text {
                            text: qsTr("Autocomplete searches while typing")
                            font.pixelSize: 12
                            color: Theme.white
                            Layout.fillWidth: true
                        }

                        Switch {
                            checked: Mixxx.Config.librarySearchCompletionsEnable
                            onToggled: {
                                Mixxx.Config.librarySearchCompletionsEnable = checked;
                                root.dirty = true;
                            }
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        height: 1
                        color: "#282c37"
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 12

                        Text {
                            text: qsTr("Sync metadata and ID3 tags when editing")
                            font.pixelSize: 12
                            color: Theme.white
                            Layout.fillWidth: true
                        }

                        Switch {
                            checked: Mixxx.Config.librarySyncTrackMetadataExport
                            onToggled: {
                                Mixxx.Config.librarySyncTrackMetadataExport = checked;
                                root.dirty = true;
                            }
                        }
                    }
                }
            }

            // ================= 4. PRE-ANÁLISIS DE TONALIDAD & BPM =================
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: analysisCol.implicitHeight + 24
                color: Theme.darkGray3
                radius: 8
                border.color: "#303440"
                border.width: 1

                ColumnLayout {
                    id: analysisCol
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 10

                    Text {
                        text: qsTr("⚡ Collection pre-analysis (BPM & Camelot key)")
                        font.bold: true
                        font.pixelSize: 14
                        color: "#00e5ff"
                        Layout.fillWidth: true
                    }

                    Text {
                        text: qsTr("Calculates the BPM, beatgrid and musical key of your tracks in the background. Pre-analyzed tracks load instantly and the harmonic assistant can highlight compatible tracks.")
                        font.pixelSize: 11
                        color: "#90a4ae"
                        wrapMode: Text.WordWrap
                        Layout.fillWidth: true
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 12

                        // Both halves of the row
                        Skin.Button {
                            Layout.preferredHeight: 38
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                            activeColor: "#00e676"
                            backgroundColor: "#004d40"
                            normalColor: "#ffffff"
                            font.bold: true
                            font.pixelSize: 11
                            text: qsTr("⚡ Analyze tracks without BPM/key")
                            onClicked: {
                                if (Mixxx.MobileLibrary && Mixxx.MobileLibrary.analyzeUnanalyzedTracks) {
                                    Mixxx.MobileLibrary.analyzeUnanalyzedTracks();
                                }
                            }
                        }

                        Skin.Button {
                            Layout.preferredHeight: 38
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                            activeColor: "#ff9100"
                            backgroundColor: "#263238"
                            normalColor: "#ffe082"
                            font.bold: true
                            font.pixelSize: 11
                            text: qsTr("🔄 Re-analyze the whole collection")
                            onClicked: reanalyzePopup.open()
                        }
                    }
                }
            }
        }
    }

    // ================= BARRA INFERIOR CONDICIONAL (SOLO SI HAY CAMBIOS) =================
    Rectangle {
        id: libraryAction
        visible: root.dirty
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        height: visible ? 48 : 0
        color: "#191C22"
        border.color: "#323945"
        border.width: 1
        radius: 8

        RowLayout {
            anchors.fill: parent
            anchors.margins: 10
            spacing: 12

            // Status indicator pill
            Rectangle {
                Layout.preferredHeight: 34
                Layout.preferredWidth: statusRow.implicitWidth + 24
                radius: 17
                color: root.isScanning ? "#332200" : (root.dirty ? "#332200" : "#0d2b1a")
                border.color: root.isScanning ? "#ffb300" : (root.dirty ? "#ffb300" : "#00c853")
                border.width: 1

                RowLayout {
                    id: statusRow
                    anchors.centerIn: parent
                    spacing: 8
                    Text {
                        text: root.isScanning ? "⏳" : (root.dirty ? "●" : "✓")
                        font.bold: true
                        font.pixelSize: 13
                        color: (root.isScanning || root.dirty) ? "#ffb300" : "#00e676"
                    }
                    Text {
                        text: root.isScanning ? qsTr("Scanning...") : (root.dirty ? qsTr("Unsaved changes") : qsTr("Collection ready"))
                        font.bold: true
                        font.pixelSize: 12
                        color: (root.isScanning || root.dirty) ? "#ffe082" : "#b9f6ca"
                    }
                }
            }

            Item { Layout.fillWidth: true }

            // Botón Descartar (visible si hay cambios)
            Rectangle {
                Layout.preferredHeight: 38
                Layout.preferredWidth: 110
                radius: 6
                visible: root.dirty
                color: discardMouse.pressed ? "#424242" : (discardMouse.containsMouse ? "#333333" : "#262626")
                border.color: "#555555"
                border.width: 1

                Text {
                    anchors.centerIn: parent
                    text: qsTr("Discard")
                    font.bold: true
                    font.pixelSize: 13
                    color: "#e0e0e0"
                }

                MouseArea {
                    id: discardMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        root.load();
                        root.dirty = false;
                    }
                }
            }

            // Botón Guardar Preferencias
            Rectangle {
                Layout.preferredHeight: 40
                Layout.preferredWidth: 220
                radius: 6
                color: root.dirty
                       ? (saveMouse.pressed ? "#009624" : (saveMouse.containsMouse ? "#00e676" : "#00c853"))
                       : (saveMouse.pressed ? "#0d47a1" : (saveMouse.containsMouse ? "#1e88e5" : "#1976d2"))
                border.color: root.dirty ? "#69f0ae" : "#64b5f6"
                border.width: 1.5

                RowLayout {
                    anchors.centerIn: parent
                    spacing: 8

                    Text {
                        text: root.dirty ? "💾" : "✓"
                        font.pixelSize: 14
                        color: "#ffffff"
                    }

                    Text {
                        text: root.dirty ? qsTr("Save library") : qsTr("Saved")
                        font.bold: true
                        font.pixelSize: 13
                        color: "#ffffff"
                    }
                }

                MouseArea {
                    id: saveMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        root.save();
                    }
                }
            }
        }
    }

    // Re-analyzing the whole collection may replace the beatgrids corrected
    // by hand, so it asks first
    Popup {
        id: reanalyzePopup

        anchors.centerIn: Overlay.overlay
        width: Math.min(560, root.width - 40)
        modal: true
        dim: true
        padding: 18

        background: Rectangle {
            color: "#181b24"
            radius: 10
            border.color: "#ffab40"
            border.width: 1
        }

        contentItem: ColumnLayout {
            spacing: 12

            Text {
                Layout.fillWidth: true
                text: qsTr("Re-analyze the whole collection?")
                font.bold: true
                font.pixelSize: 15
                color: Theme.white
                wrapMode: Text.WordWrap
            }

            Text {
                Layout.fillWidth: true
                text: qsTr("The waveforms, keys and the rest of the analysis are done again in the background. You can keep the beatgrids or analyze them again too.")
                font.pixelSize: 12
                color: "#b0bec5"
                wrapMode: Text.WordWrap
            }

            Text {
                Layout.fillWidth: true
                text: qsTr("⚠ Analyzing the beatgrids again replaces the ones you corrected by hand, unless you locked them. Locked beatgrids and those of Rekordbox are always kept.")
                font.pixelSize: 12
                color: "#ffcc80"
                wrapMode: Text.WordWrap
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                Skin.Button {
                    Layout.preferredHeight: 40
                    Layout.preferredWidth: 110
                    text: qsTr("Cancel")
                    onClicked: reanalyzePopup.close()
                }

                Item {
                    Layout.fillWidth: true
                }

                Skin.Button {
                    Layout.preferredHeight: 40
                    Layout.preferredWidth: 170
                    activeColor: "#ffffff"
                    backgroundColor: "#1e5f3a"
                    normalColor: "#ffffff"
                    font.bold: true
                    text: qsTr("KEEP BEATGRIDS")
                    onClicked: {
                        Mixxx.MobileLibrary.analyzeAllTracks(false);
                        reanalyzePopup.close();
                    }
                }

                Skin.Button {
                    Layout.preferredHeight: 40
                    Layout.preferredWidth: 170
                    activeColor: "#ffab40"
                    backgroundColor: "#3a2a14"
                    normalColor: "#ffd180"
                    font.bold: true
                    text: qsTr("ALSO BEATGRIDS")
                    onClicked: {
                        Mixxx.MobileLibrary.analyzeAllTracks(true);
                        reanalyzePopup.close();
                    }
                }
            }
        }
    }

    Skin.LibraryManagerPopup {
        id: libraryManagerPopup
    }

    Popup {
        id: restorePopup

        property string backupName: ""
        property bool restoring: false

        anchors.centerIn: Overlay.overlay
        width: Math.min(520, root.width - 40)
        modal: true
        dim: true
        closePolicy: restoring ? Popup.NoAutoClose : (Popup.CloseOnEscape | Popup.CloseOnPressOutside)
        padding: 18

        onAboutToShow: {
            restoring = false;
            restoreMessage.text = "";
        }

        background: Rectangle {
            color: "#181b24"
            radius: 10
            border.color: "#ffab40"
            border.width: 1
        }

        contentItem: ColumnLayout {
            spacing: 12

            Text {
                Layout.fillWidth: true
                text: qsTr("Restore the backup of %1?").arg(root.backupLabel(restorePopup.backupName))
                font.bold: true
                font.pixelSize: 15
                color: Theme.white
                wrapMode: Text.WordWrap
            }

            Text {
                Layout.fillWidth: true
                text: qsTr("Your current library and settings are replaced by the backup (a copy of them is kept). Mixxx closes; open it again to finish.")
                font.pixelSize: 12
                color: "#b0bec5"
                wrapMode: Text.WordWrap
            }

            Text {
                id: restoreMessage

                Layout.fillWidth: true
                visible: text.length > 0
                font.pixelSize: 12
                color: restorePopup.restoring ? "#69f0ae" : "#ff8a80"
                wrapMode: Text.WordWrap
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 12
                visible: !restorePopup.restoring

                Item {
                    Layout.fillWidth: true
                }

                Skin.Button {
                    Layout.preferredHeight: 40
                    Layout.preferredWidth: 130
                    text: qsTr("Cancel")
                    onClicked: restorePopup.close()
                }

                Skin.Button {
                    Layout.preferredHeight: 40
                    Layout.preferredWidth: 150
                    activeColor: "#ffab40"
                    backgroundColor: "#3a2a14"
                    normalColor: "#ffd180"
                    font.bold: true
                    text: qsTr("Restore")
                    onClicked: {
                        const result = Mixxx.MobileLibrary.restoreBackup(restorePopup.backupName);
                        restorePopup.restoring = result.ok;
                        restoreMessage.text = result.message;
                    }
                }
            }
        }
    }
}
