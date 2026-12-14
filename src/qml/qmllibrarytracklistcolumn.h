#pragma once

#include <QAbstractItemModel>
#include <QObject>
#include <QQmlEngine>
#include <QQmlListProperty>
#include <QQmlParserStatus>
#include <QQuickItem>
#include <QVariant>

#include "library/columncache.h"
#include "qml/qml_owned_ptr.h"

namespace mixxx {
namespace qml {

class QmlLibraryTrackListColumn : public QObject {
    Q_OBJECT
    Q_PROPERTY(QString label MEMBER m_label FINAL)
    Q_PROPERTY(int fillSpan MEMBER m_fillSpan FINAL)
    Q_PROPERTY(int columnIdx MEMBER m_columnIdx FINAL)
    Q_PROPERTY(double preferredWidth MEMBER m_preferredWidth FINAL)
    Q_PROPERTY(double autoHideWidth MEMBER m_autoHideWidth FINAL)
    Q_PROPERTY(QQmlComponent* delegate READ delegate WRITE setDelegate FINAL)
    Q_PROPERTY(Role role MEMBER m_role FINAL)
    Q_PROPERTY(bool hidden MEMBER m_hidden NOTIFY hiddenChanged FINAL)
    QML_NAMED_ELEMENT(TrackListColumn)
  public:
    enum class SQLColumns {
        Album = ColumnCache::COLUMN_LIBRARYTABLE_ALBUM,
        AlbumArtist = ColumnCache::COLUMN_LIBRARYTABLE_ALBUMARTIST,
        Artist = ColumnCache::COLUMN_LIBRARYTABLE_ARTIST,
        Title = ColumnCache::COLUMN_LIBRARYTABLE_TITLE,
        Genre = ColumnCache::COLUMN_LIBRARYTABLE_GENRE,
        Year = ColumnCache::COLUMN_LIBRARYTABLE_YEAR,
        Bpm = ColumnCache::COLUMN_LIBRARYTABLE_BPM,
        Key = ColumnCache::COLUMN_LIBRARYTABLE_KEY,
        Rating = ColumnCache::COLUMN_LIBRARYTABLE_RATING,
        Duration = ColumnCache::COLUMN_LIBRARYTABLE_DURATION,
        Comment = ColumnCache::COLUMN_LIBRARYTABLE_COMMENT,
        Grouping = ColumnCache::COLUMN_LIBRARYTABLE_GROUPING,
        RecordLabel = ColumnCache::COLUMN_LIBRARYTABLE_RECORD_LABEL,
        TrackNumber = ColumnCache::COLUMN_LIBRARYTABLE_TRACKNUMBER,
        Composer = ColumnCache::COLUMN_LIBRARYTABLE_COMPOSER,
        Color = ColumnCache::COLUMN_LIBRARYTABLE_COLOR,
        TimesPlayed = ColumnCache::COLUMN_LIBRARYTABLE_TIMESPLAYED,
        Played = ColumnCache::COLUMN_LIBRARYTABLE_PLAYED,
        LastPlayed = ColumnCache::COLUMN_LIBRARYTABLE_LAST_PLAYED_AT,
        FileType = ColumnCache::COLUMN_LIBRARYTABLE_FILETYPE,
        Bitrate = ColumnCache::COLUMN_LIBRARYTABLE_BITRATE,
        SampleRate = ColumnCache::COLUMN_LIBRARYTABLE_SAMPLERATE,
        Channels = ColumnCache::COLUMN_LIBRARYTABLE_CHANNELS,
        ReplayGain = ColumnCache::COLUMN_LIBRARYTABLE_REPLAYGAIN,
        BpmLock = ColumnCache::COLUMN_LIBRARYTABLE_BPM_LOCK,
        DateAdded = ColumnCache::COLUMN_LIBRARYTABLE_DATETIMEADDED,
        Location = ColumnCache::COLUMN_TRACKLOCATIONSTABLE_LOCATION,
        Position = ColumnCache::COLUMN_PLAYLISTTRACKSTABLE_POSITION,
    };
    Q_ENUM(SQLColumns)
    enum class Role {
        Location,
        Artist,
        Title,
        Cover,
    };
    Q_ENUM(Role)
    explicit QmlLibraryTrackListColumn(QObject* parent = nullptr)
            : QObject(parent) {
    }
    explicit QmlLibraryTrackListColumn(QObject* parent,
            const QString& label,
            int fillSpan,
            int columnIdx,
            double preferredWidth,
            double autoHideWidth,
            QQmlComponent* delegate,
            Role role);
    const QString& label() const {
        return m_label;
    }
    Role role() const {
        return m_role;
    }
    int fillSpan() const {
        return m_fillSpan;
    }
    int columnIdx() const {
        return m_columnIdx;
    }
    double preferredWidth() const {
        return m_preferredWidth;
    }
    double autoHideWidth() const {
        return m_autoHideWidth;
    }
    bool hidden() const {
        return m_hidden;
    }
    void setHidden(bool hidden) {
        if (m_hidden != hidden) {
            m_hidden = hidden;
            emit hiddenChanged();
        }
    }
    QQmlComponent* delegate() const {
        return m_pDelegate;
    }
    void setDelegate(QQmlComponent* delegate) {
        m_pDelegate = qml_owned_ptr(delegate);
    }

  signals:
    void hiddenChanged();

  private:
    QString m_label;
    Role m_role;
    int m_fillSpan{0};
    int m_columnIdx{-1};
    double m_preferredWidth{-1};
    double m_autoHideWidth{-1};
    bool m_hidden{false};
    qml_owned_ptr<QQmlComponent> m_pDelegate;
};
} // namespace qml
} // namespace mixxx
