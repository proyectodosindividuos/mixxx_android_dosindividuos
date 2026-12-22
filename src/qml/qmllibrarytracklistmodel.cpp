#include "qml/qmllibrarytracklistmodel.h"

#include <qnamespace.h>

#include <QAbstractProxyModel>
#include <QCoreApplication>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonParseError>
#include <QObject>
#include <QPointer>
#include <QQmlEngine>
#include <QSaveFile>
#include <QSet>
#include <QSortFilterProxyModel>
#include <QStandardItemModel>
#include <QStandardPaths>
#include <QTimer>
#include <QVariant>
#include <functional>
#include <vector>

#include "control/controlobject.h"
#include "library/basetracktablemodel.h"
#include "library/browse/browsetablemodel.h"
#include "library/columncache.h"
#include "mixer/playerinfo.h"
#include "moc_qmllibrarytracklistmodel.cpp"
#include "qml/asyncimageprovider.h"
#include "qml/qmllibrarytracklistcolumn.h"
#include "qml_owned_ptr.h"
#include "qmltrackproxy.h"
#include "track/track.h"
#include "util/assert.h"
#include "util/parented_ptr.h"

namespace mixxx {
namespace qml {
namespace {
const QHash<int, QByteArray> kRoleNames = {
        {Qt::DisplayRole, "display"},
        {Qt::DecorationRole, "decoration"},
        {QmlLibraryTrackListModel::Delegate, "delegate"},
        {QmlLibraryTrackListModel::Track, "track"},
        {QmlLibraryTrackListModel::FileURL, "file_url"},
        {QmlLibraryTrackListModel::CoverArt, "cover_art"},
        {QmlLibraryTrackListModel::PlayedInSession, "played_in_session"},
        {QmlLibraryTrackListModel::IsMissing, "is_missing"},
};

QColor colorFromRgbCode(double colorValue) {
    if (colorValue < 0 || colorValue > 0xFFFFFF) {
        return {};
    }

    QRgb rgbValue = static_cast<QRgb>(colorValue) | 0xFF000000;
    return QColor(rgbValue);
}

/// The folder browser has its own fixed columns
int browseColumn(int column) {
    switch (static_cast<ColumnCache::Column>(column)) {
    case ColumnCache::COLUMN_LIBRARYTABLE_ALBUM:
        return COLUMN_ALBUM;
    case ColumnCache::COLUMN_LIBRARYTABLE_ARTIST:
        return COLUMN_ARTIST;
    case ColumnCache::COLUMN_LIBRARYTABLE_TITLE:
        return COLUMN_TITLE;
    case ColumnCache::COLUMN_LIBRARYTABLE_YEAR:
        return COLUMN_YEAR;
    case ColumnCache::COLUMN_LIBRARYTABLE_BPM:
        return COLUMN_BPM;
    case ColumnCache::COLUMN_LIBRARYTABLE_KEY:
        return COLUMN_KEY;
    case ColumnCache::COLUMN_LIBRARYTABLE_FILETYPE:
        return COLUMN_TYPE;
    case ColumnCache::COLUMN_LIBRARYTABLE_BITRATE:
        return COLUMN_BITRATE;
    // Folders have no "date added", the time the file was last modified
    // takes its place
    case ColumnCache::COLUMN_LIBRARYTABLE_DATETIMEADDED:
        return COLUMN_FILE_MODIFIED_TIME;
    default:
        return column;
    }
}

/// Process-wide tracker that marks a track as "played in session" as soon as
/// it plays audibly on the Master/Main output (fader raised, not muted,
/// crossfader open, Master gain > 0). Cueing only in headphones does NOT count.
class AudiblePlayedTracker {
  public:
    static AudiblePlayedTracker& instance() {
        static AudiblePlayedTracker s_instance;
        return s_instance;
    }

    bool isPlayed(const QString& location) const {
        if (location.isEmpty()) {
            return false;
        }
        return m_playedPaths.contains(location);
    }

    void subscribe(QObject* receiver, std::function<void()> callback) {
        m_listeners.push_back({QPointer<QObject>(receiver), std::move(callback)});
    }

    void clear() {
        m_playedPaths.clear();
        m_suppressedPaths.clear();
        for (int deck = 1; deck <= 4; ++deck) {
            const QString group = QStringLiteral("[Channel%1]").arg(deck);
            if (ControlObject::get(ConfigKey(group, QStringLiteral("play"))) > 0.5) {
                if (const TrackPointer pTrack = PlayerInfo::instance().getTrackInfo(group)) {
                    const QString loc = pTrack->getLocation();
                    if (!loc.isEmpty()) {
                        m_suppressedPaths.insert(loc);
                    }
                }
            }
        }
        saveToDisk();
        notifyListeners();
    }

  private:
    static QString storageFilePath() {
        const QString baseDir = QStandardPaths::writableLocation(QStandardPaths::AppDataLocation);
        if (baseDir.isEmpty()) {
            return {};
        }
        return QDir(baseDir).filePath(QStringLiteral("played_session_paths.json"));
    }

    void loadFromDisk() {
        const QString filePath = storageFilePath();
        if (filePath.isEmpty()) {
            return;
        }
        QFile file(filePath);
        if (!file.open(QIODevice::ReadOnly)) {
            return;
        }
        QJsonParseError parseError;
        const QJsonDocument doc = QJsonDocument::fromJson(file.readAll(), &parseError);
        if (parseError.error != QJsonParseError::NoError || !doc.isArray()) {
            return;
        }
        const QJsonArray arr = doc.array();
        for (const QJsonValue& val : arr) {
            const QString path = val.toString();
            if (!path.isEmpty()) {
                m_playedPaths.insert(path);
            }
        }
    }

    void saveToDisk() const {
        const QString filePath = storageFilePath();
        if (filePath.isEmpty()) {
            return;
        }
        QDir().mkpath(QFileInfo(filePath).absolutePath());
        QSaveFile file(filePath);
        if (!file.open(QIODevice::WriteOnly | QIODevice::Truncate)) {
            return;
        }
        QJsonArray arr;
        for (const QString& path : m_playedPaths) {
            arr.append(path);
        }
        file.write(QJsonDocument(arr).toJson(QJsonDocument::Compact));
        file.commit();
    }

    AudiblePlayedTracker() {
        loadFromDisk();
        auto* pTimer = new QTimer(QCoreApplication::instance());
        pTimer->setInterval(250);
        QObject::connect(pTimer, &QTimer::timeout, pTimer, [this]() {
            pollDecks();
        });
        pTimer->start();
    }

    void notifyListeners() {
        std::vector<Listener> alive;
        alive.reserve(m_listeners.size());
        for (auto& listener : m_listeners) {
            if (listener.receiver) {
                listener.callback();
                alive.push_back(std::move(listener));
            }
        }
        m_listeners.swap(alive);
    }

    void pollDecks() {
        const double masterGain = ControlObject::get(ConfigKey(QStringLiteral("[Master]"), QStringLiteral("gain")));
        const double xfader = ControlObject::get(ConfigKey(QStringLiteral("[Master]"), QStringLiteral("crossfader")));
        QSet<QString> playingNow;
        bool changed = false;
        for (int deck = 1; deck <= 4; ++deck) {
            const QString group = QStringLiteral("[Channel%1]").arg(deck);
            if (ControlObject::get(ConfigKey(group, QStringLiteral("play"))) <= 0.5) {
                continue;
            }
            const TrackPointer pTrack = PlayerInfo::instance().getTrackInfo(group);
            if (!pTrack) {
                continue;
            }
            const QString loc = pTrack->getLocation();
            if (loc.isEmpty()) {
                continue;
            }
            playingNow.insert(loc);
            if (m_suppressedPaths.contains(loc)) {
                continue;
            }
            if (masterGain <= 0.05) {
                continue;
            }
            if (ControlObject::get(ConfigKey(group, QStringLiteral("mute"))) > 0.5) {
                continue;
            }
            if (ControlObject::get(ConfigKey(group, QStringLiteral("volume"))) <= 0.05) {
                continue;
            }
            const int orientation = static_cast<int>(
                    ControlObject::get(ConfigKey(group, QStringLiteral("orientation"))));
            const bool audibleXfader = (orientation == 1) ||
                    (orientation == 0 && xfader < 0.95) ||
                    (orientation == 2 && xfader > -0.95);
            if (!audibleXfader) {
                continue;
            }
            if (!m_playedPaths.contains(loc)) {
                m_playedPaths.insert(loc);
                changed = true;
            }
        }
        // Release suppression once a track stops playing or is unloaded
        for (auto it = m_suppressedPaths.begin(); it != m_suppressedPaths.end();) {
            if (!playingNow.contains(*it)) {
                it = m_suppressedPaths.erase(it);
            } else {
                ++it;
            }
        }
        if (changed) {
            saveToDisk();
            notifyListeners();
        }
    }

    struct Listener {
        QPointer<QObject> receiver;
        std::function<void()> callback;
    };

    QSet<QString> m_playedPaths;
    QSet<QString> m_suppressedPaths;
    std::vector<Listener> m_listeners;
};
} // namespace

void clearAudiblePlayedTracks() {
    AudiblePlayedTracker::instance().clear();
}

int QmlLibraryTrackListModel::sourceColumn(int column) const {
    if (column < 0) {
        return column;
    }
    if (auto* const pTrackTableModel = qobject_cast<BaseTrackTableModel*>(sourceModel())) {
        return pTrackTableModel->fieldIndex(static_cast<ColumnCache::Column>(column));
    }
    // The folder browser is wrapped in a ProxyTrackModel, which keeps the
    // columns of its source
    QAbstractItemModel* pModel = sourceModel();
    while (auto* const pProxyModel = qobject_cast<QAbstractProxyModel*>(pModel)) {
        pModel = pProxyModel->sourceModel();
    }
    if (qobject_cast<BrowseTableModel*>(pModel)) {
        return browseColumn(column);
    }
    return column;
}

QmlLibraryTrackListModel::QmlLibraryTrackListModel(
        const QList<QmlLibraryTrackListColumn*>& librarySource,
        QAbstractItemModel* pModel,
        QObject* pParent)
        : QIdentityProxyModel(pParent),
          m_columns() {
    m_columns.reserve(librarySource.size());
    for (auto* pColumn : std::as_const(librarySource)) {
        auto pCopy = make_parented<QmlLibraryTrackListColumn>(this,
                pColumn->label(),
                pColumn->fillSpan(),
                pColumn->columnIdx(),
                pColumn->preferredWidth(),
                pColumn->autoHideWidth(),
                pColumn->delegate(),
                pColumn->role());
        pCopy->setHidden(pColumn->hidden());
        QmlLibraryTrackListColumn* pRawCopy = pCopy.get();
        connect(pColumn, &QmlLibraryTrackListColumn::hiddenChanged, pRawCopy, [pRawCopy, pColumn]() {
            pRawCopy->setHidden(pColumn->hidden());
        });
        m_columns.emplace_back(std::move(pCopy));
    }

    auto* pTrackModel = dynamic_cast<TrackModel*>(pModel);
    VERIFY_OR_DEBUG_ASSERT(pTrackModel) {
        return;
    }
    pTrackModel->select();
    setSourceModel(pModel);

    // Re-emit PlayedInSession across all visible columns whenever the source
    // model updates a row so played tracks turn blood-red immediately without
    // changing folders or scrolling.
    connect(pModel,
            &QAbstractItemModel::dataChanged,
            this,
            [this](const QModelIndex& topLeft,
                    const QModelIndex& bottomRight,
                    const QList<int>& roles) {
                Q_UNUSED(roles);
                if (!topLeft.isValid() || !bottomRight.isValid() || m_columns.empty()) {
                    return;
                }
                const int firstRow = topLeft.row();
                const int lastRow = bottomRight.row();
                if (firstRow < 0 || lastRow < firstRow) {
                    return;
                }
                const QModelIndex proxyTopLeft = index(firstRow, 0);
                const QModelIndex proxyBottomRight = index(lastRow, m_columns.size() - 1);
                if (proxyTopLeft.isValid() && proxyBottomRight.isValid()) {
                    emit dataChanged(proxyTopLeft, proxyBottomRight, {PlayedInSession});
                }
            });

    // Live update whenever a deck plays audibly on Master/Main output
    AudiblePlayedTracker::instance().subscribe(this, [this]() {
        const int rows = rowCount();
        if (rows <= 0 || m_columns.empty()) {
            return;
        }
        emit dataChanged(index(0, 0),
                index(rows - 1, static_cast<int>(m_columns.size()) - 1),
                {PlayedInSession});
    });
}

QVariant QmlLibraryTrackListModel::data(const QModelIndex& proxyIndex, int role) const {
    if (!proxyIndex.isValid()) {
        return {};
    }

    VERIFY_OR_DEBUG_ASSERT(checkIndex(proxyIndex)) {
        return {};
    }
    auto columnIdx = proxyIndex.column();
    VERIFY_OR_DEBUG_ASSERT(columnIdx >= 0 || columnIdx < m_columns.size()) {
        return {};
    }

    auto* const pTrackTableModel = qobject_cast<BaseTrackTableModel*>(sourceModel());
    auto* const pTrackModel = dynamic_cast<TrackModel*>(sourceModel());

    const auto& pColumn = m_columns[columnIdx];

    switch (role) {
    case Track: {
        // Getting a track from the folder browser adds it to the library
        if (pTrackTableModel == nullptr) {
            return {};
        }
        auto pTrack = make_qml_owned<QmlTrackProxy>(pTrackModel->getTrack(
                QIdentityProxyModel::mapToSource(proxyIndex)));
        return QVariant::fromValue(pTrack.get());
    }
    case Qt::DecorationRole: {
        if (pTrackTableModel == nullptr) {
            return {};
        };
        return colorFromRgbCode(QIdentityProxyModel::data(
                proxyIndex.siblingAtColumn(pTrackTableModel->fieldIndex(
                        ColumnCache::COLUMN_LIBRARYTABLE_COLOR)),
                Qt::DisplayRole)
                        .toDouble());
    }
    case CoverArt: {
        QString location;
        if (pTrackTableModel != nullptr) {
            location = QIdentityProxyModel::data(
                    proxyIndex.siblingAtColumn(pTrackTableModel->fieldIndex(
                            ColumnCache::COLUMN_TRACKLOCATIONSTABLE_LOCATION)),
                    Qt::DisplayRole)
                               .toString();
        }
        if (location.isEmpty()) {
            return {};
        }

        return AsyncImageProvider::trackLocationToCoverArtUrl(location);
    }
    case FileURL: {
        if (pTrackModel == nullptr) {
            return {};
        }
        return pTrackModel->getTrackUrl(QIdentityProxyModel::mapToSource(proxyIndex));
    }
    case Delegate:
        return QVariant::fromValue(pColumn->delegate());
        break;
    case PlayedInSession: {
        // First check live session tracker (audible on Master output)
        if (pTrackModel != nullptr) {
            const QUrl trackUrl = pTrackModel->getTrackUrl(
                    QIdentityProxyModel::mapToSource(proxyIndex));
            const QString localPath = trackUrl.isLocalFile() ? trackUrl.toLocalFile() : trackUrl.toString();
            if (AudiblePlayedTracker::instance().isPlayed(localPath)) {
                return true;
            }
        }
        QAbstractItemModel* pCurModel = sourceModel();
        QModelIndex srcIdx = QIdentityProxyModel::mapToSource(proxyIndex);
        while (auto* const pProxy = qobject_cast<QAbstractProxyModel*>(pCurModel)) {
            srcIdx = pProxy->mapToSource(srcIdx);
            pCurModel = pProxy->sourceModel();
        }
        auto* const pBaseTable = qobject_cast<BaseTrackTableModel*>(pCurModel);
        if (pBaseTable == nullptr || !srcIdx.isValid()) {
            return false;
        }
        const int playedCol = pBaseTable->fieldIndex(ColumnCache::COLUMN_LIBRARYTABLE_PLAYED);
        if (playedCol < 0) {
            return false;
        }
        const QModelIndex playedIdx = srcIdx.siblingAtColumn(playedCol);
        const QVariant editVal = pBaseTable->data(playedIdx, Qt::EditRole);
        if (editVal.toBool() || editVal.toInt() > 0) {
            return true;
        }
        const QVariant checkVal = pBaseTable->data(playedIdx, Qt::CheckStateRole);
        if (checkVal.isValid() && checkVal.toInt() == Qt::Checked) {
            return true;
        }
        const QVariant dispVal = pBaseTable->data(playedIdx, Qt::DisplayRole);
        if (dispVal.isValid() && (dispVal.toBool() || dispVal.toInt() > 0)) {
            return true;
        }
        return false;
    }
    case IsMissing: {
        QAbstractItemModel* pCurModel = sourceModel();
        QModelIndex srcIdx = QIdentityProxyModel::mapToSource(proxyIndex);
        while (auto* const pProxy = qobject_cast<QAbstractProxyModel*>(pCurModel)) {
            srcIdx = pProxy->mapToSource(srcIdx);
            pCurModel = pProxy->sourceModel();
        }
        auto* const pBaseTable = qobject_cast<BaseTrackTableModel*>(pCurModel);
        if (pBaseTable == nullptr || !srcIdx.isValid()) {
            return false;
        }
        const int missingCol = pBaseTable->fieldIndex(ColumnCache::COLUMN_TRACKLOCATIONSTABLE_FSDELETED);
        if (missingCol < 0) {
            return false;
        }
        const QModelIndex missingIdx = srcIdx.siblingAtColumn(missingCol);
        return pBaseTable->data(missingIdx, Qt::EditRole).toBool() ||
                pBaseTable->data(missingIdx, Qt::DisplayRole).toInt() > 0;
    }
    }
    if (pColumn->columnIdx() < 0) {
        // Use proxyIndex.column()
        return QIdentityProxyModel::data(proxyIndex, role);
    }
    return QIdentityProxyModel::data(
            proxyIndex.siblingAtColumn(sourceColumn(pColumn->columnIdx())), role);
}

int QmlLibraryTrackListModel::columnCount(const QModelIndex& parent) const {
    VERIFY_OR_DEBUG_ASSERT(static_cast<QmlLibraryTrackListModel*>(
                                   parent.internalPointer()) != this) {
        return 0;
    }
    return m_columns.size();
}

QVariant QmlLibraryTrackListModel::headerData(
        int section, Qt::Orientation orientation, int role) const {
    VERIFY_OR_DEBUG_ASSERT(section >= 0 || section < m_columns.size()) {
        return {};
    }
    // TODO role
    return m_columns[section]->label();
}

QHash<int, QByteArray> QmlLibraryTrackListModel::roleNames() const {
    return kRoleNames;
}

QUrl QmlLibraryTrackListModel::getUrl(int row) const {
    auto* const pTrackModel = dynamic_cast<TrackModel*>(sourceModel());

    if (pTrackModel == nullptr) {
        // TODO search for column with role
        return {};
    }
    return pTrackModel->getTrackUrl(sourceModel()->index(row, 0));
}

QmlTrackProxy* QmlLibraryTrackListModel::getTrack(int row) const {
    auto* const pTrackModel = dynamic_cast<TrackModel*>(sourceModel());

    if (pTrackModel == nullptr) {
        // TODO search for column with role
        return {};
    }
    return make_qml_owned<QmlTrackProxy>(pTrackModel->getTrack(sourceModel()->index(row, 0)));
}

TrackModel::Capabilities QmlLibraryTrackListModel::getCapabilities() const {
    auto* const pTrackModel = dynamic_cast<TrackModel*>(sourceModel());

    if (pTrackModel != nullptr) {
        return pTrackModel->getCapabilities();
    }
    return TrackModel::Capability::None;
}
bool QmlLibraryTrackListModel::hasCapabilities(TrackModel::Capabilities caps) const {
    return (getCapabilities() & caps) == caps;
}

void QmlLibraryTrackListModel::search(const QString& searchText) {
    auto* const pTrackModel = dynamic_cast<TrackModel*>(sourceModel());
    VERIFY_OR_DEBUG_ASSERT(pTrackModel) {
        return;
    }
    pTrackModel->search(searchText);
}

void QmlLibraryTrackListModel::sort(int column, Qt::SortOrder order) {
    VERIFY_OR_DEBUG_ASSERT(column >= 0 || column < m_columns.size()) {
        return;
    }
    const auto& pColumn = m_columns[column];
    emit layoutAboutToBeChanged(QList<QPersistentModelIndex>(),
            QAbstractItemModel::VerticalSortHint);
    if (pColumn->columnIdx() < 0) {
        // Use proxyIndex.column()
        return sourceModel()->sort(column, order);
    }
    sourceModel()->sort(sourceColumn(pColumn->columnIdx()), order);
    emit layoutChanged(QList<QPersistentModelIndex>(), QAbstractItemModel::VerticalSortHint);
}

} // namespace qml
} // namespace mixxx
