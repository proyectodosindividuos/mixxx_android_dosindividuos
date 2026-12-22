import QtQuick
import Mixxx 1.0 as Mixxx
import "." as LibraryComponent
import "../Theme"

Mixxx.LibrarySourceTree {
    id: root

    property var colState: ({
        "cover": Mixxx.Library.getColumnVisible("cover", true),
        "title": Mixxx.Library.getColumnVisible("title", true),
        "artist": Mixxx.Library.getColumnVisible("artist", true),
        "album": Mixxx.Library.getColumnVisible("album", false),
        "genre": Mixxx.Library.getColumnVisible("genre", true),
        "year": Mixxx.Library.getColumnVisible("year", false),
        "bpm": Mixxx.Library.getColumnVisible("bpm", true),
        "key": Mixxx.Library.getColumnVisible("key", true),
        "rating": Mixxx.Library.getColumnVisible("rating", false),
        "duration": Mixxx.Library.getColumnVisible("duration", true),
        "comment": Mixxx.Library.getColumnVisible("comment", false),
        "grouping": Mixxx.Library.getColumnVisible("grouping", false),
        "recordLabel": Mixxx.Library.getColumnVisible("recordLabel", false),
        "trackNumber": Mixxx.Library.getColumnVisible("trackNumber", false),
        "albumArtist": Mixxx.Library.getColumnVisible("albumArtist", false),
        "composer": Mixxx.Library.getColumnVisible("composer", false),
        "timesPlayed": Mixxx.Library.getColumnVisible("timesPlayed", false),
        "played": Mixxx.Library.getColumnVisible("played", false),
        "lastPlayed": Mixxx.Library.getColumnVisible("lastPlayed", false),
        "dateAdded": Mixxx.Library.getColumnVisible("dateAdded", true),
        "fileType": Mixxx.Library.getColumnVisible("fileType", false),
        "bitrate": Mixxx.Library.getColumnVisible("bitrate", false),
        "sampleRate": Mixxx.Library.getColumnVisible("sampleRate", false),
        "channels": Mixxx.Library.getColumnVisible("channels", false),
        "replayGain": Mixxx.Library.getColumnVisible("replayGain", false),
        "bpmLock": Mixxx.Library.getColumnVisible("bpmLock", false),
        "color": Mixxx.Library.getColumnVisible("color", false),
        "location": Mixxx.Library.getColumnVisible("location", false)
    })

    function setColumnVisible(key, visible) {
        Mixxx.Library.setColumnVisible(key, visible);
        const next = Object.assign({}, root.colState);
        next[key] = visible;
        root.colState = next;
    }

    readonly property var defaultColumnOrder: [
        "cover", "title", "artist", "bpm", "key", "duration", "genre", "rating",
        "album", "year", "comment", "grouping", "recordLabel", "trackNumber", "albumArtist",
        "composer", "timesPlayed", "lastPlayed", "dateAdded", "fileType",
        "bitrate", "color", "sampleRate", "channels", "replayGain", "bpmLock",
        "played", "location"
    ]
    property var _baseColumnsSnapshot: []
    property var columnOrder: {
        const saved = Mixxx.Library.getColumnOrder();
        if (!saved || saved.length === 0) {
            return root.defaultColumnOrder.slice();
        }
        const merged = [];
        for (let i = 0; i < saved.length; ++i) {
            if (root.defaultColumnOrder.indexOf(saved[i]) >= 0 && merged.indexOf(saved[i]) < 0) {
                merged.push(saved[i]);
            }
        }
        for (let j = 0; j < root.defaultColumnOrder.length; ++j) {
            if (merged.indexOf(root.defaultColumnOrder[j]) < 0) {
                merged.push(root.defaultColumnOrder[j]);
            }
        }
        return merged;
    }

    function applyColumnOrder() {
        if (root._baseColumnsSnapshot.length !== root.defaultColumnOrder.length) {
            return;
        }
        const ordered = [];
        for (let i = 0; i < root.columnOrder.length; ++i) {
            const idx = root.defaultColumnOrder.indexOf(root.columnOrder[i]);
            if (idx >= 0) {
                ordered.push(root._baseColumnsSnapshot[idx]);
            }
        }
        root.defaultColumns = ordered;
    }

    function moveColumn(key, delta) {
        const next = root.columnOrder.slice();
        const idx = next.indexOf(key);
        const target = idx + delta;
        if (idx < 0 || target < 0 || target >= next.length) {
            return;
        }
        const tmp = next[idx];
        next[idx] = next[target];
        next[target] = tmp;
        root.columnOrder = next;
        Mixxx.Library.setColumnOrder(next);
        root.applyColumnOrder();
    }

    function resetColumnOrder() {
        const next = root.defaultColumnOrder.slice();
        root.columnOrder = next;
        Mixxx.Library.setColumnOrder([]);
        root.applyColumnOrder();
    }

    function resetColumnWidths() {
        Mixxx.Library.resetColumnWidths();
        const defaults = {
            "cover": 56, "title": 220, "artist": 160, "bpm": 64, "key": 68,
            "duration": 72, "genre": 110, "rating": 86, "album": 130,
            "year": 64, "comment": 140, "grouping": 110, "recordLabel": 130,
            "trackNumber": 64, "albumArtist": 120, "composer": 120,
            "timesPlayed": 64, "lastPlayed": 130, "dateAdded": 130,
            "fileType": 64, "bitrate": 72, "color": 76, "sampleRate": 86,
            "channels": 68, "replayGain": 80, "bpmLock": 68, "played": 68,
            "location": 220
        };
        for (let i = 0; i < root._baseColumnsSnapshot.length; ++i) {
            const k = root.defaultColumnOrder[i];
            if (k && defaults[k] !== undefined) {
                root._baseColumnsSnapshot[i].preferredWidth = defaults[k];
            }
        }
    }

    Component.onCompleted: {
        const snap = [];
        for (let i = 0; i < root.defaultColumns.length; ++i) {
            snap.push(root.defaultColumns[i]);
        }
        root._baseColumnsSnapshot = snap;
        root.applyColumnOrder();
    }

    // The position in the playlist, for the sources made of playlists
    readonly property Mixxx.TrackListColumn positionColumn: Mixxx.TrackListColumn {
        columnIdx: Mixxx.TrackListColumn.SQLColumns.Position
        label: qsTr("#")
        preferredWidth: 46

        delegate: DefaultDelegate {
        }
    }

    // The default columns with the position after the cover
    function playlistColumns() {
        const columns = [];
        for (let i = 0; i < root.defaultColumns.length; ++i) {
            columns.push(root.defaultColumns[i]);
            if (i === 0) {
                columns.push(root.positionColumn);
            }
        }
        return columns;
    }

    defaultColumns: [
        Mixxx.TrackListColumn {
            hidden: !root.colState.cover
            columnIdx: Mixxx.TrackListColumn.SQLColumns.Album
            preferredWidth: Mixxx.Library.getColumnWidth("cover", 56)

            delegate: Rectangle {
                color: decoration
                implicitHeight: 38

                Image {
                    anchors.fill: parent
                    asynchronous: true
                    clip: true
                    fillMode: Image.PreserveAspectCrop
                    source: cover_art
                }
            }
        },
        Mixxx.TrackListColumn {
            hidden: !root.colState.title
            columnIdx: Mixxx.TrackListColumn.SQLColumns.Title
            fillSpan: 3
            preferredWidth: Mixxx.Library.getColumnWidth("title", 220)
            label: qsTr("Title")

            delegate: DefaultDelegate {
            }
        },
        Mixxx.TrackListColumn {
            hidden: !root.colState.artist
            columnIdx: Mixxx.TrackListColumn.SQLColumns.Artist
            fillSpan: 2
            preferredWidth: Mixxx.Library.getColumnWidth("artist", 160)
            label: qsTr("Artist")

            delegate: DefaultDelegate {
            }
        },
        Mixxx.TrackListColumn {
            hidden: !root.colState.bpm
            columnIdx: Mixxx.TrackListColumn.SQLColumns.Bpm
            label: qsTr("BPM")
            preferredWidth: Mixxx.Library.getColumnWidth("bpm", 64)

            delegate: DefaultDelegate {
            }
        },
        Mixxx.TrackListColumn {
            hidden: !root.colState.key
            columnIdx: Mixxx.TrackListColumn.SQLColumns.Key
            label: "Key"
            preferredWidth: Mixxx.Library.getColumnWidth("key", 68)

            delegate: KeyDelegate {
            }
        },
        Mixxx.TrackListColumn {
            hidden: !root.colState.duration
            columnIdx: Mixxx.TrackListColumn.SQLColumns.Duration
            label: qsTr("Duration")
            preferredWidth: 72

            delegate: DefaultDelegate {
            }
        },
        Mixxx.TrackListColumn {
            hidden: !root.colState.genre
            columnIdx: Mixxx.TrackListColumn.SQLColumns.Genre
            label: qsTr("Genre")
            preferredWidth: 110

            delegate: DefaultDelegate {
            }
        },
        Mixxx.TrackListColumn {
            hidden: !root.colState.rating
            columnIdx: Mixxx.TrackListColumn.SQLColumns.Rating
            label: qsTr("Rating")
            preferredWidth: 86

            delegate: LibraryComponent.Cell {
                implicitHeight: 38
                Text {
                    anchors.fill: parent
                    anchors.leftMargin: 6
                    verticalAlignment: Text.AlignVCenter
                    color: "#ffd54f"
                    font.pixelSize: 12
                    text: {
                        const r = Number(display) || 0;
                        return r > 0 ? "★".repeat(Math.min(5, r)) : "";
                    }
                }
            }
        },
        Mixxx.TrackListColumn {
            hidden: !root.colState.album
            columnIdx: Mixxx.TrackListColumn.SQLColumns.Album
            label: qsTr("Album")
            preferredWidth: 130

            delegate: DefaultDelegate {
            }
        },
        Mixxx.TrackListColumn {
            hidden: !root.colState.year
            columnIdx: Mixxx.TrackListColumn.SQLColumns.Year
            label: qsTr("Year")
            preferredWidth: 64

            delegate: DefaultDelegate {
            }
        },
        Mixxx.TrackListColumn {
            hidden: !root.colState.comment
            columnIdx: Mixxx.TrackListColumn.SQLColumns.Comment
            label: qsTr("Comment")
            preferredWidth: 140

            delegate: DefaultDelegate {
            }
        },
        Mixxx.TrackListColumn {
            hidden: !root.colState.grouping
            columnIdx: Mixxx.TrackListColumn.SQLColumns.Grouping
            label: qsTr("Agrupación")
            preferredWidth: Mixxx.Library.getColumnWidth("grouping", 110)

            delegate: DefaultDelegate {
            }
        },
        Mixxx.TrackListColumn {
            hidden: !root.colState.recordLabel
            columnIdx: Mixxx.TrackListColumn.SQLColumns.RecordLabel
            label: qsTr("Sello (Label)")
            preferredWidth: Mixxx.Library.getColumnWidth("recordLabel", 130)

            delegate: DefaultDelegate {
            }
        },
        Mixxx.TrackListColumn {
            hidden: !root.colState.trackNumber
            columnIdx: Mixxx.TrackListColumn.SQLColumns.TrackNumber
            label: qsTr("Track #")
            preferredWidth: 64

            delegate: DefaultDelegate {
            }
        },
        Mixxx.TrackListColumn {
            hidden: !root.colState.albumArtist
            columnIdx: Mixxx.TrackListColumn.SQLColumns.AlbumArtist
            label: qsTr("Album Artist")
            preferredWidth: 120

            delegate: DefaultDelegate {
            }
        },
        Mixxx.TrackListColumn {
            hidden: !root.colState.composer
            columnIdx: Mixxx.TrackListColumn.SQLColumns.Composer
            label: qsTr("Composer")
            preferredWidth: 120

            delegate: DefaultDelegate {
            }
        },
        Mixxx.TrackListColumn {
            hidden: !root.colState.timesPlayed
            columnIdx: Mixxx.TrackListColumn.SQLColumns.TimesPlayed
            label: qsTr("Played")
            preferredWidth: 64

            delegate: DefaultDelegate {
            }
        },
        Mixxx.TrackListColumn {
            hidden: !root.colState.lastPlayed
            columnIdx: Mixxx.TrackListColumn.SQLColumns.LastPlayed
            label: qsTr("Last Played")
            preferredWidth: 130

            delegate: DefaultDelegate {
            }
        },
        Mixxx.TrackListColumn {
            hidden: !root.colState.dateAdded
            columnIdx: Mixxx.TrackListColumn.SQLColumns.DateAdded
            label: qsTr("Added")
            preferredWidth: 130

            delegate: DefaultDelegate {
            }
        },
        Mixxx.TrackListColumn {
            hidden: !root.colState.fileType
            columnIdx: Mixxx.TrackListColumn.SQLColumns.FileType
            label: qsTr("Type")
            preferredWidth: 64

            delegate: DefaultDelegate {
            }
        },
        Mixxx.TrackListColumn {
            hidden: !root.colState.bitrate
            columnIdx: Mixxx.TrackListColumn.SQLColumns.Bitrate
            label: qsTr("Bitrate")
            preferredWidth: 68

            delegate: DefaultDelegate {
            }
        },
        Mixxx.TrackListColumn {
            hidden: !root.colState.color
            columnIdx: Mixxx.TrackListColumn.SQLColumns.Color
            label: qsTr("Etiqueta")
            preferredWidth: 74

            delegate: DefaultDelegate {
            }
        },
        Mixxx.TrackListColumn {
            hidden: !root.colState.sampleRate
            columnIdx: Mixxx.TrackListColumn.SQLColumns.SampleRate
            label: qsTr("Sample Rate")
            preferredWidth: 84

            delegate: DefaultDelegate {
            }
        },
        Mixxx.TrackListColumn {
            hidden: !root.colState.channels
            columnIdx: Mixxx.TrackListColumn.SQLColumns.Channels
            label: qsTr("Channels")
            preferredWidth: 70

            delegate: DefaultDelegate {
            }
        },
        Mixxx.TrackListColumn {
            hidden: !root.colState.replayGain
            columnIdx: Mixxx.TrackListColumn.SQLColumns.ReplayGain
            label: qsTr("ReplayGain")
            preferredWidth: 80

            delegate: DefaultDelegate {
            }
        },
        Mixxx.TrackListColumn {
            hidden: !root.colState.bpmLock
            columnIdx: Mixxx.TrackListColumn.SQLColumns.BpmLock
            label: qsTr("BPM Lock")
            preferredWidth: 74

            delegate: DefaultDelegate {
            }
        },
        Mixxx.TrackListColumn {
            hidden: !root.colState.played
            columnIdx: Mixxx.TrackListColumn.SQLColumns.Played
            label: qsTr("Played?")
            preferredWidth: 64

            delegate: DefaultDelegate {
            }
        },
        Mixxx.TrackListColumn {
            hidden: !root.colState.location
            columnIdx: Mixxx.TrackListColumn.SQLColumns.Location
            label: qsTr("Location")
            preferredWidth: 240

            delegate: DefaultDelegate {
            }
        }
    ]

    Mixxx.LibraryAllTrackSource {
        columns: root.defaultColumns
        label: qsTr("All...")
    }
    Mixxx.LibraryFeatureSource {
        columns: root.playlistColumns()
        feature: Mixxx.LibraryFeatureSource.Feature.Playlists
    }
    Mixxx.LibraryFeatureSource {
        columns: root.defaultColumns
        feature: Mixxx.LibraryFeatureSource.Feature.Crates
    }
    Mixxx.LibraryFeatureSource {
        columns: root.playlistColumns()
        feature: Mixxx.LibraryFeatureSource.Feature.History
    }
    Mixxx.LibraryFeatureSource {
        columns: root.defaultColumns
        feature: Mixxx.LibraryFeatureSource.Feature.Browse
    }
    Mixxx.LibraryFeatureSource {
        columns: root.defaultColumns
        feature: Mixxx.LibraryFeatureSource.Feature.Recordings
    }

    component DefaultDelegate: LibraryComponent.Cell {
        id: cell

        readonly property var caps: capabilities
        readonly property bool isPlayedInSession: Boolean((cell.parent && typeof cell.parent.played_in_session !== "undefined") ? cell.parent.played_in_session : (typeof played_in_session !== "undefined" ? played_in_session : false))
        readonly property bool isMissingTrack: Boolean((cell.parent && typeof cell.parent.is_missing !== "undefined") ? cell.parent.is_missing : (typeof is_missing !== "undefined" ? is_missing : false))

        LibraryComponent.Track {
            id: dragArea

            anchors.fill: parent
            capabilities: cell.caps

            tap.onDoubleTapped: {
                tableView.selectionModel.selectRow(row);
                // [AI-GENERATED DISCLAIMER START: Autonomously generated by an AI agent]
                if (tableView.loadTarget && tableView.loadTarget.length > 0) {
                    tableView.loadSelectedTrack(tableView.loadTarget, false);
                } else {
                    tableView.loadSelectedTrackIntoNextAvailableDeck(false);
                }
                // [AI-GENERATED DISCLAIMER END: Autonomously generated by an AI agent]
            }
            tap.onTapped: (eventPoint, button) => {
                tableView.selectionModel.selectRow(row);
            }
        }
        Text {
            id: value

            anchors.fill: parent
            anchors.leftMargin: 10
            color: selected ? Theme.white : (cell.isMissingTrack ? "#F59E0B" : (cell.isPlayedInSession ? "#dc2626" : Theme.textColor))
            elide: Text.ElideRight
            font.pixelSize: Math.max(10, Math.min(14, Math.round(((Mixxx.Config.libraryRowHeight >= 22 && Mixxx.Config.libraryRowHeight <= 52) ? Mixxx.Config.libraryRowHeight : 26) * 0.44)))
            text: display ?? ""
            verticalAlignment: Text.AlignVCenter
        }
    }

    resources: [
        Mixxx.ControlProxy {
            id: deck1KeyProxy
            group: "[Channel1]"
            key: "visual_key"
        },
        Mixxx.ControlProxy {
            id: deck2KeyProxy
            group: "[Channel2]"
            key: "visual_key"
        }
    ]

    function checkCamelotCompatibility(trackKey) {
        if (!trackKey || trackKey === "") return 0;
        var d1 = (deck1KeyProxy.value || "").toString().trim().toUpperCase();
        var d2 = (deck2KeyProxy.value || "").toString().trim().toUpperCase();
        var tk = trackKey.toString().trim().toUpperCase();

        function matchOne(deckKey, tKey) {
            if (!deckKey || deckKey === "") return 0;
            if (deckKey === tKey) return 2; // Perfect exact match

            var m1 = deckKey.match(/^(\d{1,2})([AB])$/);
            var m2 = tKey.match(/^(\d{1,2})([AB])$/);
            if (m1 && m2) {
                var num1 = parseInt(m1[1]);
                var let1 = m1[2];
                var num2 = parseInt(m2[1]);
                var let2 = m2[2];

                if (let1 === let2) {
                    var diff = Math.abs(num1 - num2);
                    if (diff === 1 || diff === 11) return 1; // Harmonic match (+/- 1 step)
                }
                if (num1 === num2 && let1 !== let2) return 1; // Relative major/minor
            }
            return 0;
        }

        var res1 = matchOne(d1, tk);
        var res2 = matchOne(d2, tk);
        return Math.max(res1, res2);
    }

    component KeyDelegate: LibraryComponent.Cell {
        id: keyCell

        readonly property var caps: capabilities
        readonly property bool isPlayedInSession: Boolean((keyCell.parent && typeof keyCell.parent.played_in_session !== "undefined") ? keyCell.parent.played_in_session : (typeof played_in_session !== "undefined" ? played_in_session : false))
        readonly property bool isMissingTrack: Boolean((keyCell.parent && typeof keyCell.parent.is_missing !== "undefined") ? keyCell.parent.is_missing : (typeof is_missing !== "undefined" ? is_missing : false))
        readonly property int compat: root.checkCamelotCompatibility(display)

        LibraryComponent.Track {
            id: keyDragArea
            anchors.fill: parent
            capabilities: keyCell.caps

            tap.onDoubleTapped: {
                tableView.selectionModel.selectRow(row);
                // [AI-GENERATED DISCLAIMER START: Autonomously generated by an AI agent]
                if (tableView.loadTarget && tableView.loadTarget.length > 0) {
                    tableView.loadSelectedTrack(tableView.loadTarget, false);
                } else {
                    tableView.loadSelectedTrackIntoNextAvailableDeck(false);
                }
                // [AI-GENERATED DISCLAIMER END: Autonomously generated by an AI agent]
            }
            tap.onTapped: (eventPoint, button) => {
                tableView.selectionModel.selectRow(row);
            }
        }

        Rectangle {
            anchors.centerIn: parent
            width: Math.min(parent.width - 6, keyText.implicitWidth + (keyCell.compat === 2 ? 22 : 14))
            height: Math.min(22, Math.max(16, ((Mixxx.Config.libraryRowHeight >= 22 && Mixxx.Config.libraryRowHeight <= 52) ? Mixxx.Config.libraryRowHeight : 26) - 6))
            radius: 4
            color: keyCell.compat === 2 ? Theme.libraryKeyMatchBackground : (keyCell.compat === 1 ? Theme.libraryKeyHarmonicBackground : "transparent")
            border.color: keyCell.compat === 2 ? Theme.libraryKeyMatchColor : (keyCell.compat === 1 ? Theme.libraryKeyHarmonicColor : "transparent")
            border.width: keyCell.compat > 0 ? 1 : 0

            Row {
                anchors.centerIn: parent
                spacing: 3

                Text {
                    visible: keyCell.compat === 2
                    text: "★"
                    font.pixelSize: 10
                    color: Theme.libraryKeyMatchColor
                }

                Text {
                    id: keyText
                    font.bold: keyCell.compat > 0
                    font.pixelSize: 12
                    color: selected ? Theme.white : (keyCell.isMissingTrack ? "#F59E0B" : (keyCell.isPlayedInSession ? "#dc2626" : (keyCell.compat === 2 ? Theme.libraryKeyMatchColor : (keyCell.compat === 1 ? Theme.libraryKeyHarmonicText : Theme.textColor))))
                    text: display ?? ""
                }
            }
        }
    }
}
