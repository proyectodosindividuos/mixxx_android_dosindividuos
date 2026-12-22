import ".." as Skin
import Mixxx 1.0 as Mixxx
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../Theme"

Skin.ComboBox {
    id: root

    required property Mixxx.EffectSlotProxy slot
    property var favoriteIds: []

    function loadFxStateObj() {
        try {
            const raw = Mixxx.MobileLibrary.loadFxState();
            if (raw && raw.length > 2) {
                return JSON.parse(raw);
            }
        } catch (e) {}
        return {};
    }

    function saveFxStateObj(state) {
        try {
            Mixxx.MobileLibrary.saveFxState(JSON.stringify(state));
        } catch (e) {}
    }

    function refreshFavorites() {
        const st = loadFxStateObj();
        favoriteIds = Array.isArray(st.favorites) ? st.favorites : [];
    }

    function isFavorite(effectId) {
        if (!effectId || effectId.length === 0) return false;
        return favoriteIds.indexOf(effectId) >= 0;
    }

    function toggleFavorite(effectId) {
        if (!effectId || effectId.length === 0) return;
        const st = loadFxStateObj();
        const favs = Array.isArray(st.favorites) ? st.favorites.slice() : [];
        const idx = favs.indexOf(effectId);
        if (idx >= 0) {
            favs.splice(idx, 1);
        } else {
            favs.push(effectId);
        }
        st.favorites = favs;
        saveFxStateObj(st);
        favoriteIds = favs;
    }

    function persistSlotEffect(effectId) {
        if (!root.slot) return;
        const st = loadFxStateObj();
        if (!st.slots || typeof st.slots !== "object") {
            st.slots = {};
        }
        const g = root.slot.group || "";
        const m = g.match(/EffectUnit(\d+)_Effect(\d+)/);
        if (m) {
            st.slots[m[1] + "_" + m[2]] = effectId || "";
            st.routingInitialized = true;
            saveFxStateObj(st);
        }
    }

    function syncCurrentEffect() {
        for (let index = 0; index < count; ++index) {
            if (model.get(index).effectId === slot.effectId) {
                currentIndex = index;
                return;
            }
        }
        currentIndex = 0;
    }

    readonly property string observedEffectId: root.slot?.effectId ?? ""

    model: Mixxx.EffectsManager.visibleEffectsModel
    popupMaxItem: 8
    textRole: "display"

    delegate: ItemDelegate {
        id: fxItemDlgt
        required property int index
        readonly property string itemEffectId: (root.model && root.model.get(index)) ? (root.model.get(index).effectId || "") : ""
        readonly property bool itemIsFav: root.isFavorite(itemEffectId)

        highlighted: root.highlightedIndex === index
        padding: 4
        verticalPadding: 6
        width: root.width

        background: Rectangle {
            color: fxItemDlgt.itemIsFav ? "#292418" : "transparent"
            border.color: fxItemDlgt.highlighted ? Theme.deckLineColor : (fxItemDlgt.itemIsFav ? "#785814" : "transparent")
            border.width: 1
            radius: 5
        }

        contentItem: RowLayout {
            spacing: 6

            Text {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                color: fxItemDlgt.itemIsFav ? "#FDE68A" : Theme.deckTextColor
                elide: Text.ElideRight
                font: root.font
                text: root.textAt(fxItemDlgt.index)
                verticalAlignment: Text.AlignVCenter
            }

            Item {
                visible: fxItemDlgt.itemEffectId.length > 0
                Layout.preferredWidth: 24
                Layout.preferredHeight: 24

                Image {
                    anchors.centerIn: parent
                    width: 14
                    height: 14
                    source: Qt.resolvedUrl(fxItemDlgt.itemIsFav
                                           ? "../images/icons/tabler/star-filled.svg"
                                           : "../images/icons/tabler/star.svg")
                    fillMode: Image.PreserveAspectFit
                    smooth: true
                }

                MouseArea {
                    anchors.fill: parent
                    onClicked: mouse => {
                        mouse.accepted = true;
                        root.toggleFavorite(fxItemDlgt.itemEffectId);
                    }
                }
            }
        }
    }

    Component.onCompleted: {
        refreshFavorites();
        syncCurrentEffect();
    }
    onObservedEffectIdChanged: syncCurrentEffect()
    onActivated: index => {
        const effectId = model.get(index).effectId || "";
        if (slot.effectId !== effectId) {
            slot.effectId = effectId;
        }
        persistSlotEffect(effectId);
    }
    onCountChanged: syncCurrentEffect()
}
