#pragma once

#include <QHash>
#include <QObject>
#include <QQmlEngine>
#include <QString>
#include <QStringList>
#include <QTimer>
#include <QVariantList>
#include <QVariantMap>

namespace mixxx {
namespace qml {

struct SeratoFlipAction {
    double sourceSec = 0.0;
    double targetSec = 0.0;
    bool isJump = false;
};

struct SeratoFlipEntry {
    int slot = 0;
    QString name;
    bool loop = false;
    QList<SeratoFlipAction> actions;
};

struct SeratoCrate {
    QString name;
    QString sourcePath;
    bool isSmartCrate = false;
    QStringList tracks;
};

class QmlSeratoSyncProxy : public QObject {
    Q_OBJECT
    QML_NAMED_ELEMENT(SeratoSync)
    QML_SINGLETON

    Q_PROPERTY(QVariantList crates READ crates NOTIFY cratesChanged)
    Q_PROPERTY(QVariantList currentTracks READ currentTracks NOTIFY currentCrateChanged)
    Q_PROPERTY(QString currentCrateName READ currentCrateName NOTIFY currentCrateChanged)
    Q_PROPERTY(QString statusText READ statusText NOTIFY statusChanged)
    Q_PROPERTY(int loadedFlipsCount READ loadedFlipsCount CONSTANT)

  public:
    explicit QmlSeratoSyncProxy(QObject* parent = nullptr);
    ~QmlSeratoSyncProxy() override = default;

    static QmlSeratoSyncProxy* create(QQmlEngine* pQmlEngine, QJSEngine* pJsEngine);

    QVariantList crates() const;
    QVariantList currentTracks() const { return m_currentTracks; }
    QString currentCrateName() const { return m_currentCrateName; }
    QString statusText() const { return m_statusText; }
    int loadedFlipsCount() const { return m_flipsDb.size(); }

    Q_INVOKABLE void scanCrates();
    Q_INVOKABLE void selectCrate(int index);
    Q_INVOKABLE QVariantList getFlipsForTitle(const QString& titleOrFile) const;
    Q_INVOKABLE void triggerFlip(int deck, int slot, const QString& titleOrFile);
    Q_INVOKABLE void stopFlip(int deck);
    Q_INVOKABLE bool isFlipActive(int deck) const;

  signals:
    void cratesChanged();
    void currentCrateChanged();
    void statusChanged();
    void flipStateChanged();

  private slots:
    void onFlipTick();

  private:
    void loadFlipsDatabase();
    SeratoCrate parseSeratoCrateFile(const QString& filePath) const;
    SeratoCrate parseM3u8File(const QString& filePath) const;
    void loadAndroidCratesBundle(const QString& jsonPath);
    static QString normalizeKey(const QString& input);

    QList<SeratoCrate> m_crates;
    QVariantList m_currentTracks;
    QString m_currentCrateName;
    QString m_statusText;

    QHash<QString, QList<SeratoFlipEntry>> m_flipsDb;
    struct ActiveFlip {
        bool active = false;
        SeratoFlipEntry entry;
        double lastPosSec = -1.0;
    };
    QHash<int, ActiveFlip> m_activeFlips;
    QTimer m_flipTimer;
};

} // namespace qml
} // namespace mixxx
