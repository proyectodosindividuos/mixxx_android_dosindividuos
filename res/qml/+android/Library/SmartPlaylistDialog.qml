import ".." as Skin
import Mixxx 1.0 as Mixxx
import QtQuick
import QtQuick.Controls 2.15
import QtQuick.Layouts
import "../Theme"

Popup {
    id: root

    modal: true
    focus: true
    anchors.centerIn: Overlay.overlay
    width: Math.min(520, (Overlay.overlay ? Overlay.overlay.width : 600) - 24)
    height: Math.min(430, (Overlay.overlay ? Overlay.overlay.height : 500) - 24)
    padding: 12

    property bool matchAll: true
    property string errorText: ""

    readonly property var fieldOptions: [
        { label: qsTr("Artista"), value: "artist" },
        { label: qsTr("Título"), value: "title" },
        { label: qsTr("Álbum"), value: "album" },
        { label: qsTr("Género"), value: "genre" },
        { label: "BPM", value: "bpm" },
        { label: qsTr("Tonalidad (Key)"), value: "key" },
        { label: qsTr("Año"), value: "year" },
        { label: qsTr("Agrupamiento"), value: "grouping" },
        { label: qsTr("Etiqueta / Color"), value: "color" },
        { label: qsTr("Calificación (1-5 ★)"), value: "rating" },
        { label: qsTr("Comentario"), value: "comment" },
        { label: qsTr("Reproducciones"), value: "timesplayed" }
    ]

    readonly property var colorSwatches: [
        "#ef4444", "#f97316", "#eab308", "#22c55e",
        "#06b6d4", "#3b82f6", "#a855f7", "#ec4899"
    ]

    readonly property var opOptions: [
        { label: qsTr("contiene"), value: "contains" },
        { label: qsTr("no contiene"), value: "not_contains" },
        { label: qsTr("es igual a (=)"), value: "equals" },
        { label: qsTr("no es igual a"), value: "not_equals" },
        { label: qsTr("mayor o igual (>=)"), value: "gte" },
        { label: qsTr("menor o igual (<=)"), value: "lte" },
        { label: qsTr("mayor que (>)"), value: "gt" },
        { label: qsTr("menor que (<)"), value: "lt" }
    ]

    ListModel {
        id: rulesModel
    }

    onOpened: {
        errorText = "";
        nameField.text = "";
        rulesModel.clear();
        rulesModel.append({ fieldIdx: 3, opIdx: 0, valText: "" }); // Género contiene ...
    }

    background: Rectangle {
        color: "#101319"
        border.color: "#18C8FF"
        border.width: 1
        radius: 8
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 8

        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            Rectangle { width: 8; height: 8; radius: 4; color: "#18C8FF" }
            Text {
                Layout.fillWidth: true
                text: qsTr("NUEVA PLAYLIST INTELIGENTE")
                color: "#FFFFFF"
                font.bold: true
                font.pixelSize: 13
                font.letterSpacing: 0.6
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            TextField {
                id: nameField
                Layout.fillWidth: true
                placeholderText: qsTr("Nombre (ej: House 124+ BPM)")
                color: "#ffffff"
            }

            Skin.Button {
                Layout.preferredWidth: 140
                Layout.preferredHeight: 34
                activeColor: "#00b0ff"
                backgroundColor: root.matchAll ? "#0d3640" : "#2a1b38"
                normalColor: "#ffffff"
                font.bold: true
                font.pixelSize: 10
                text: root.matchAll ? qsTr("Coincidir: TODAS") : qsTr("Coincidir: CUALQUIERA")
                onClicked: root.matchAll = !root.matchAll
            }
        }

        ListView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            spacing: 6
            model: rulesModel

            delegate: RowLayout {
                required property int index
                required property int fieldIdx
                required property int opIdx
                required property string valText
                readonly property int ruleIndex: index

                width: ListView.view.width
                spacing: 4

                ComboBox {
                    Layout.preferredWidth: 120
                    model: root.fieldOptions.map(f => f.label)
                    currentIndex: fieldIdx
                    onActivated: i => {
                        rulesModel.setProperty(index, "fieldIdx", i);
                        const fVal = root.fieldOptions[i].value;
                        if (fVal === "rating") {
                            rulesModel.setProperty(index, "opIdx", 4); // >=
                            if (!valText) rulesModel.setProperty(index, "valText", "4");
                        } else if (fVal === "color") {
                            rulesModel.setProperty(index, "opIdx", 2); // =
                            if (!valText || !valText.startsWith("#")) rulesModel.setProperty(index, "valText", root.colorSwatches[0]);
                        }
                    }
                }

                ComboBox {
                    Layout.preferredWidth: 120
                    model: root.opOptions.map(o => o.label)
                    currentIndex: opIdx
                    onActivated: i => rulesModel.setProperty(index, "opIdx", i)
                }

                // Star rating selector when field === "rating"
                RowLayout {
                    visible: root.fieldOptions[fieldIdx].value === "rating"
                    Layout.fillWidth: true
                    spacing: 2
                    Repeater {
                        model: 5
                        delegate: Rectangle {
                            required property int index
                            readonly property int starNum: index + 1
                            readonly property int currentRating: parseInt(valText, 10) || 0
                            Layout.fillWidth: true
                            Layout.preferredHeight: 30
                            radius: 4
                            color: starNum <= currentRating ? "#3d2e08" : "#1b202b"
                            border.color: starNum <= currentRating ? "#fbbf24" : "#334155"
                            Text {
                                anchors.centerIn: parent
                                text: "★"
                                font.pixelSize: 13
                                color: parent.starNum <= parent.currentRating ? "#fbbf24" : "#475569"
                            }
                            MouseArea {
                                anchors.fill: parent
                                onClicked: rulesModel.setProperty(ruleIndex, "valText", String(starNum))
                            }
                        }
                    }
                }

                // Color swatch selector when field === "color"
                RowLayout {
                    visible: root.fieldOptions[fieldIdx].value === "color"
                    Layout.fillWidth: true
                    spacing: 3
                    Repeater {
                        model: root.colorSwatches
                        delegate: Rectangle {
                            required property string modelData
                            readonly property bool selected: valText.toLowerCase() === modelData.toLowerCase()
                            Layout.fillWidth: true
                            Layout.preferredHeight: 28
                            radius: 4
                            color: modelData
                            border.color: selected ? "#ffffff" : "#111827"
                            border.width: selected ? 2 : 1
                            MouseArea {
                                anchors.fill: parent
                                onClicked: rulesModel.setProperty(ruleIndex, "valText", modelData)
                            }
                        }
                    }
                }

                TextField {
                    visible: root.fieldOptions[fieldIdx].value !== "rating" && root.fieldOptions[fieldIdx].value !== "color"
                    Layout.fillWidth: true
                    text: valText
                    placeholderText: qsTr("Valor...")
                    onTextChanged: rulesModel.setProperty(index, "valText", text)
                }

                Skin.Button {
                    Layout.preferredWidth: 28
                    Layout.preferredHeight: 32
                    visible: rulesModel.count > 1
                    backgroundColor: "#3b171b"
                    normalColor: "#ff8a80"
                    font.bold: true
                    text: "X"
                    onClicked: rulesModel.remove(index)
                }
            }
        }

        Text {
            visible: root.errorText.length > 0
            text: root.errorText
            color: "#ff8a80"
            font.pixelSize: 11
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Skin.Button {
                Layout.preferredHeight: 34
                Layout.preferredWidth: 110
                backgroundColor: "#1d222d"
                normalColor: "#80deea"
                font.bold: true
                font.pixelSize: 10
                text: qsTr("+ Añadir regla")
                onClicked: rulesModel.append({ fieldIdx: 0, opIdx: 0, valText: "" })
            }

            Item { Layout.fillWidth: true }

            Skin.Button {
                Layout.preferredHeight: 34
                Layout.preferredWidth: 84
                backgroundColor: "#1d222d"
                normalColor: "#cfd8dc"
                font.bold: true
                font.pixelSize: 11
                text: qsTr("Cancelar")
                onClicked: root.close()
            }

            Skin.Button {
                Layout.preferredHeight: 34
                Layout.preferredWidth: 96
                activeColor: "#00b0ff"
                backgroundColor: "#006999"
                normalColor: "#ffffff"
                font.bold: true
                font.pixelSize: 11
                text: qsTr("Crear")
                onClicked: {
                    const rules = [];
                    for (let i = 0; i < rulesModel.count; ++i) {
                        const r = rulesModel.get(i);
                        if (r.valText.trim().length > 0) {
                            rules.push({
                                field: root.fieldOptions[r.fieldIdx].value,
                                op: root.opOptions[r.opIdx].value,
                                value: r.valText.trim()
                            });
                        }
                    }
                    if (nameField.text.trim().length === 0 || rules.length === 0) {
                        root.errorText = qsTr("Ingresa un nombre y al menos una regla con valor.");
                        return;
                    }
                    const id = Mixxx.MobileLibrary.createSmartPlaylist(nameField.text.trim(), root.matchAll, rules);
                    if (id < 0) {
                        root.errorText = qsTr("No se pudo crear (nombre duplicado o sin coincidencias).");
                        return;
                    }
                    root.close();
                }
            }
        }
    }
}
