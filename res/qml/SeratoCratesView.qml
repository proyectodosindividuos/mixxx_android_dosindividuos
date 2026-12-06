import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Mixxx 1.0 as Mixxx
import "." as Skin

Rectangle {
    id: root

    signal closeRequested
    property int selectedCrateIndex: -1

    color: "#0b0e14"

    function loadToDeck(trackPath, deckNum) {
        if (!trackPath) {
            return;
        }
        const url = trackPath.startsWith("file://") ? trackPath : ("file://" + trackPath);
        const player = Mixxx.PlayerManager.getPlayer("[Channel" + deckNum + "]");
        if (player) {
            player.loadTrackFromLocationUrl(url, false);
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 12
        spacing: 10

        // Header Bar
        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Text {
                color: "#ffffff"
                font.bold: true
                font.pixelSize: 16
                text: qsTr("📦 Serato Crates & Flip — DriveSync")
            }

            Rectangle {
                color: "#152230"
                border.color: "#00e5ff"
                border.width: 1
                height: 26
                radius: 6
                width: flipsLbl.implicitWidth + 16

                Text {
                    id: flipsLbl
                    anchors.centerIn: parent
                    color: "#80d8ff"
                    font.bold: true
                    font.pixelSize: 11
                    text: qsTr("Flips DB: %1").arg(Mixxx.SeratoSync.loadedFlipsCount)
                }
            }

            Text {
                Layout.fillWidth: true
                color: "#90a4ae"
                elide: Text.ElideRight
                font.pixelSize: 11
                text: Mixxx.SeratoSync.statusText
            }

            Skin.Button {
                Layout.preferredHeight: 30
                Layout.preferredWidth: 100
                activeColor: "#00e5ff"
                backgroundColor: "#162430"
                normalColor: "#ffffff"
                text: qsTr("Reescanear")
                font.bold: true
                font.pixelSize: 11
                onClicked: Mixxx.SeratoSync.scanCrates()
            }

            Skin.Button {
                Layout.preferredHeight: 30
                Layout.preferredWidth: 74
                activeColor: "#ff4081"
                backgroundColor: "#222733"
                normalColor: "#ffffff"
                text: qsTr("Cerrar")
                font.bold: true
                font.pixelSize: 11
                onClicked: root.closeRequested()
            }
        }

        // Main Split Content
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 10

            // Left: Crates List
            Rectangle {
                Layout.preferredWidth: 230
                Layout.fillHeight: true
                color: "#121722"
                border.color: "#222a38"
                border.width: 1
                radius: 8

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 8
                    spacing: 6

                    Text {
                        color: "#cfd8dc"
                        font.bold: true
                        font.pixelSize: 12
                        text: qsTr("CRATES (%1)").arg((Mixxx.SeratoSync.crates || []).length)
                    }

                    ListView {
                        id: cratesList
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true
                        spacing: 4
                        model: Mixxx.SeratoSync.crates || []

                        delegate: Rectangle {
                            required property var modelData
                            required property int index
                            width: cratesList.width
                            height: 40
                            radius: 6
                            color: root.selectedCrateIndex === index ? "#163547" : "#18202c"
                            border.color: root.selectedCrateIndex === index ? "#00e5ff" : "#253042"
                            border.width: 1

                            RowLayout {
                                anchors.fill: parent
                                anchors.margins: 8
                                spacing: 6

                                Text {
                                    Layout.fillWidth: true
                                    color: "#ffffff"
                                    elide: Text.ElideRight
                                    font.bold: root.selectedCrateIndex === index
                                    font.pixelSize: 12
                                    text: modelData.name || qsTr("Crate %1").arg(index + 1)
                                }

                                Text {
                                    color: "#80cbc4"
                                    font.pixelSize: 10
                                    text: modelData.trackCount !== undefined ? ("(" + modelData.trackCount + ")") : ""
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                onClicked: {
                                    root.selectedCrateIndex = index;
                                    Mixxx.SeratoSync.selectCrate(index);
                                }
                            }
                        }
                    }
                }
            }

            // Right: Tracks & Serato Flip
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                color: "#121722"
                border.color: "#222a38"
                border.width: 1
                radius: 8

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 8
                    spacing: 6

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        Text {
                            color: "#00e5ff"
                            font.bold: true
                            font.pixelSize: 13
                            text: Mixxx.SeratoSync.currentCrateName !== "" ? Mixxx.SeratoSync.currentCrateName : qsTr("Selecciona un Crate")
                        }

                        TextField {
                            id: crateSearchField
                            Layout.fillWidth: true
                            Layout.preferredHeight: 30
                            placeholderText: qsTr("Filtrar (ej: daddy gasoli)...")
                            color: "#ffffff"
                            font.pixelSize: 12
                            background: Rectangle {
                                color: "#0b0e14"
                                border.color: "#253042"
                                radius: 4
                            }
                        }
                    }

                    ListView {
                        id: tracksList
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true
                        spacing: 4
                        model: {
                            const all = Mixxx.SeratoSync.currentTracks || [];
                            const q = crateSearchField.text.trim().toLowerCase();
                            if (q === "") return all;
                            const tokens = q.split(/\s+/).filter(t => t.length > 0);
                            return all.filter(item => {
                                const hay = (typeof item === "string"
                                    ? item
                                    : ((item.title || "") + " " + (item.artist || "") + " " + (item.fileName || "") + " " + (item.path || ""))).toLowerCase();
                                return tokens.every(t => hay.indexOf(t) !== -1);
                            });
                        }

                        delegate: Rectangle {
                            required property var modelData
                            required property int index
                            readonly property string trackPath: typeof modelData === "string" ? modelData : (modelData.path || "")
                            readonly property string trackTitle: typeof modelData === "string" ? modelData.split("/").pop() : (modelData.title || modelData.fileName || trackPath.split("/").pop())
                            readonly property var trackFlips: Mixxx.SeratoSync.getFlipsForTitle(trackTitle)

                            width: tracksList.width
                            height: 46
                            radius: 6
                            color: "#18202c"
                            border.color: "#253042"
                            border.width: 1

                            RowLayout {
                                anchors.fill: parent
                                anchors.margins: 6
                                spacing: 6

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 1

                                    Text {
                                        Layout.fillWidth: true
                                        color: "#ffffff"
                                        elide: Text.ElideRight
                                        font.bold: true
                                        font.pixelSize: 12
                                        text: trackTitle
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        color: "#78909c"
                                        elide: Text.ElideMiddle
                                        font.pixelSize: 9
                                        text: trackPath
                                    }
                                }

                                // Serato Flip trigger if available
                                Skin.Button {
                                    visible: trackFlips.length > 0
                                    Layout.preferredHeight: 30
                                    Layout.preferredWidth: 56
                                    activeColor: "#ff9100"
                                    backgroundColor: Mixxx.SeratoSync.isFlipActive(1) ? "#e65100" : "#332211"
                                    normalColor: "#ffcc80"
                                    text: "FLIP"
                                    font.bold: true
                                    font.pixelSize: 10
                                    onClicked: {
                                        if (Mixxx.SeratoSync.isFlipActive(1)) {
                                            Mixxx.SeratoSync.stopFlip(1);
                                        } else if (trackFlips.length > 0) {
                                            Mixxx.SeratoSync.triggerFlip(1, trackFlips[0].slot || 0, trackTitle);
                                        }
                                    }
                                }

                                // Load to Deck 1..4
                                Repeater {
                                    model: [1, 2, 3, 4]
                                    Skin.Button {
                                        required property int modelData
                                        Layout.preferredHeight: 30
                                        Layout.preferredWidth: 32
                                        activeColor: "#00e5ff"
                                        backgroundColor: "#1a2836"
                                        normalColor: "#ffffff"
                                        text: "D" + modelData
                                        font.bold: true
                                        font.pixelSize: 10
                                        onClicked: root.loadToDeck(trackPath, modelData)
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
