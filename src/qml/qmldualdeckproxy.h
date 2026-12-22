#pragma once

#include <QByteArray>
#include <QFile>
#include <QHash>
#include <QObject>
#include <QQmlEngine>
#include <QString>
#include <QTcpServer>
#include <QTcpSocket>
#include <QTimer>
#include <QUdpSocket>
#include <QVariantList>
#include <QVariantMap>

namespace mixxx {
namespace qml {

class QmlDualDeckProxy : public QObject {
    Q_OBJECT
    QML_NAMED_ELEMENT(DualDeck)
    QML_SINGLETON

    Q_PROPERTY(QString role READ role NOTIFY stateChanged) // "standalone" | "master" | "slave"
    Q_PROPERTY(bool isMaster READ isMaster NOTIFY stateChanged)
    Q_PROPERTY(bool isSlave READ isSlave NOTIFY stateChanged)
    Q_PROPERTY(bool connected READ connected NOTIFY stateChanged)
    Q_PROPERTY(QString localAddress READ localAddress NOTIFY stateChanged)
    Q_PROPERTY(QString networkTransport READ networkTransport NOTIFY stateChanged)
    Q_PROPERTY(int primarySlaveDeck READ primarySlaveDeck NOTIFY slavesChanged)
    Q_PROPERTY(int connectedSlavesCount READ connectedSlavesCount NOTIFY slavesChanged)
    Q_PROPERTY(QVariantList slaveDecks READ slaveDecks NOTIFY slavesChanged)
    Q_PROPERTY(QVariantList deckMap READ deckMap NOTIFY telemetryChanged)
    Q_PROPERTY(QString deviceAlias READ deviceAlias WRITE setDeviceAlias NOTIFY stateChanged)
    Q_PROPERTY(int latencyMs READ latencyMs NOTIFY telemetryChanged)
    Q_PROPERTY(bool autoReconnect READ autoReconnect WRITE setAutoReconnect NOTIFY stateChanged)
    Q_PROPERTY(bool autoCloseOnConnect READ autoCloseOnConnect WRITE setAutoCloseOnConnect NOTIFY stateChanged)
    Q_PROPERTY(bool singleDeckMode READ singleDeckMode WRITE setSingleDeckMode NOTIFY stateChanged)
    Q_PROPERTY(bool showStackedWaveform READ showStackedWaveform WRITE setShowStackedWaveform NOTIFY stateChanged)
    Q_PROPERTY(bool showPhaseMeter READ showPhaseMeter WRITE setShowPhaseMeter NOTIFY stateChanged)
    Q_PROPERTY(int assignedDeck READ assignedDeck WRITE setAssignedDeck NOTIFY stateChanged)
    Q_PROPERTY(QString masterHost READ masterHost WRITE setMasterHost NOTIFY stateChanged)
    Q_PROPERTY(QString statusText READ statusText NOTIFY statusChanged)

    // Slave live telemetry
    Q_PROPERTY(bool slavePlaying READ slavePlaying NOTIFY telemetryChanged)
    Q_PROPERTY(double slaveBpm READ slaveBpm NOTIFY telemetryChanged)
    Q_PROPERTY(QString slaveTitle READ slaveTitle NOTIFY telemetryChanged)
    Q_PROPERTY(QString slaveArtist READ slaveArtist NOTIFY telemetryChanged)
    Q_PROPERTY(double slavePositionMs READ slavePositionMs NOTIFY telemetryChanged)
    Q_PROPERTY(double slaveDurationMs READ slaveDurationMs NOTIFY telemetryChanged)
    Q_PROPERTY(double slavePitch READ slavePitch NOTIFY telemetryChanged)
    Q_PROPERTY(double slaveBeatDistance READ slaveBeatDistance NOTIFY telemetryChanged)
    Q_PROPERTY(double masterBeatDistance READ masterBeatDistance NOTIFY telemetryChanged)
    Q_PROPERTY(double masterBpm READ masterBpm NOTIFY telemetryChanged)
    Q_PROPERTY(bool masterPlaying READ masterPlaying NOTIFY telemetryChanged)
    Q_PROPERTY(QVariantList occupiedDecks READ occupiedDecks NOTIFY telemetryChanged)

    // Master library browsing & track extraction (for slaves)
    Q_PROPERTY(QVariantList masterPlaylists READ masterPlaylists NOTIFY browserUpdated)
    Q_PROPERTY(QVariantList masterSearchResults READ masterSearchResults NOTIFY browserUpdated)
    Q_PROPERTY(QVariantList discoveredMasters READ discoveredMasters NOTIFY discoveryUpdated)
    Q_PROPERTY(bool downloading READ downloading NOTIFY downloadStateChanged)
    Q_PROPERTY(double downloadProgress READ downloadProgress NOTIFY downloadStateChanged)
    Q_PROPERTY(QString downloadFileName READ downloadFileName NOTIFY downloadStateChanged)

  public:
    explicit QmlDualDeckProxy(QObject* parent = nullptr);
    ~QmlDualDeckProxy() override;

    static QmlDualDeckProxy* create(QQmlEngine* pQmlEngine, QJSEngine* pJsEngine);

    QString role() const { return m_role; }
    bool isMaster() const { return m_role == QLatin1String("master"); }
    bool isSlave() const { return m_role == QLatin1String("slave"); }
    bool connected() const { return m_connected; }
    QString localAddress() const { return m_localAddress; }
    QString networkTransport() const { return m_networkTransport; }
    int primarySlaveDeck() const;
    int connectedSlavesCount() const;
    QVariantList slaveDecks() const;
    QVariantList deckMap() const;
    QString deviceAlias() const { return m_deviceAlias; }
    int latencyMs() const { return m_latencyMs; }
    bool autoReconnect() const { return m_autoReconnect; }
    bool autoCloseOnConnect() const { return m_autoCloseOnConnect; }
    bool singleDeckMode() const { return m_singleDeckMode; }
    bool showStackedWaveform() const { return m_showStackedWaveform; }
    bool showPhaseMeter() const { return m_showPhaseMeter; }
    int assignedDeck() const { return m_assignedDeck; }
    QString masterHost() const { return m_masterHost; }
    QString statusText() const { return m_statusText; }

    bool slavePlaying() const { return m_slavePlaying; }
    double slaveBpm() const { return m_slaveBpm; }
    QString slaveTitle() const { return m_slaveTitle; }
    QString slaveArtist() const { return m_slaveArtist; }
    double slavePositionMs() const { return m_slavePositionMs; }
    double slaveDurationMs() const { return m_slaveDurationMs; }
    double slavePitch() const { return m_slavePitch; }
    double slaveBeatDistance() const { return m_slaveBeatDistance; }
    double masterBeatDistance() const { return m_masterBeatDistance; }
    double masterBpm() const { return m_masterBpm; }
    bool masterPlaying() const { return m_masterPlaying; }
    QVariantList occupiedDecks() const { return m_occupiedDecks; }

    QVariantList masterPlaylists() const { return m_masterPlaylists; }
    QVariantList masterSearchResults() const { return m_masterSearchResults; }
    QVariantList discoveredMasters() const;
    bool downloading() const { return m_downloading; }
    double downloadProgress() const { return m_downloadProgress; }
    QString downloadFileName() const { return m_downloadFileName; }

    void setAssignedDeck(int deck);
    void setMasterHost(const QString& host);
    void setDeviceAlias(const QString& alias);
    void setAutoReconnect(bool enabled);
    void setAutoCloseOnConnect(bool enabled);
    void setSingleDeckMode(bool enabled);
    void setShowStackedWaveform(bool enabled);
    void setShowPhaseMeter(bool enabled);

    Q_INVOKABLE void startMaster();
    Q_INVOKABLE void connectSlave(const QString& host, int deck);
    Q_INVOKABLE void stopDualDeck();
    Q_INVOKABLE void pingMaster();
    Q_INVOKABLE void reassignSlaveDeck(int currentDeck, int newDeck);
    Q_INVOKABLE void disconnectSlaveByDeck(int deck);
    Q_INVOKABLE void sendDeckCommand(const QString& action, const QVariant& value = QVariant());

    // Slave library browser & track loading / HTTP extraction
    Q_INVOKABLE void requestMasterPlaylists();
    Q_INVOKABLE void searchMasterLibrary(const QString& query, int playlistId = -1, const QString& crateName = QString());
    Q_INVOKABLE void loadTrackOnMaster(const QVariantMap& trackItem, int targetDeck);
    Q_INVOKABLE void extractAndLoadTrack(const QVariantMap& trackItem, int targetDeck);
    Q_INVOKABLE void syncSlipmatsWithPeer();

  signals:
    void stateChanged();
    void slavesChanged();
    void statusChanged();
    void telemetryChanged();
    void browserUpdated();
    void discoveryUpdated();
    void downloadStateChanged();
    void trackReadyForLocalDeck(const QString& localFileUrl, int deck);
    void slipmatsSynced();

  private slots:
    void onNewConnection();
    void onClientReadyRead();
    void onClientDisconnected();
    void onSlaveReadyRead();
    void onSlaveDisconnected();
    void onBroadcastTick();
    void onDiscoveryTick();
    void onDiscoveryReadyRead();

    // Master HTTP file server
    void onHttpNewConnection();
    void onHttpClientReadyRead();
    void onHttpClientBytesWritten(qint64 bytes);
    void onHttpClientDisconnected();

    // Slave HTTP download client
    void onDownloadReadyRead();
    void onDownloadDisconnected();

  private:
    void setStatus(const QString& text);
    QString detectLocalIp(QString* pTransportOut = nullptr) const;
    QString cacheDirectory() const;
    void handleSlaveJson(QTcpSocket* client, const QJsonObject& obj);
    void handleMasterJson(const QJsonObject& obj);
    QJsonObject buildSlipmatSyncPayload() const;
    int applySlipmatSyncPayload(const QJsonObject& obj);

    QJsonArray queryMasterPlaylistsJson() const;
    QJsonArray queryMasterTracksJson(const QString& query, int playlistId, const QString& crateName) const;
    QString resolveTrackPathById(int trackId) const;

    static QByteArray encodeWsTextFrame(const QByteArray& payload);
    static QList<QByteArray> decodeWsFrames(QByteArray& buffer);

    QString m_role = QStringLiteral("standalone");
    bool m_connected = false;
    QString m_localAddress;
    QString m_networkTransport = QStringLiteral("Wi-Fi");
    QString m_deviceAlias;
    int m_latencyMs = -1;
    qint64 m_lastPingSentMs = 0;
    bool m_autoReconnect = true;
    bool m_autoCloseOnConnect = false;
    bool m_singleDeckMode = true;
    bool m_showStackedWaveform = true;
    bool m_showPhaseMeter = true;
    int m_assignedDeck = 2;
    QString m_masterHost = QStringLiteral("192.168.1.11");
    QString m_statusText;

    // Master WebSocket server state (port 9980)
    QTcpServer* m_pServer = nullptr;
    struct SlaveClient {
        bool wsHandshaked = false;
        int deck = 1;
        QString alias;
        int latencyMs = -1;
        QByteArray rxBuffer;
    };
    QHash<QTcpSocket*, SlaveClient> m_clients;
    QTimer m_broadcastTimer;

    // Master HTTP file server state (port 9981)
    QTcpServer* m_pHttpServer = nullptr;
    struct HttpTransfer {
        QByteArray rxBuffer;
        QFile* file = nullptr;
        bool headersSent = false;
    };
    QHash<QTcpSocket*, HttpTransfer> m_httpClients;

    // Slave WebSocket client state
    QTcpSocket* m_pSlaveSocket = nullptr;
    bool m_slaveWsHandshaked = false;
    QByteArray m_slaveRxBuffer;
    QTimer m_connectTimeoutTimer;

    // UDP LAN discovery (port 9982)
    struct DiscoveredMaster {
        QString host;
        int wsPort = 9980;
        int httpPort = 9981;
        QString name;
        qint64 lastSeenMs = 0;
    };
    QUdpSocket* m_pDiscoverySocket = nullptr;
    QTimer m_discoveryTimer;
    QList<DiscoveredMaster> m_discoveredMasters;

    bool m_slavePlaying = false;
    double m_slaveBpm = 0.0;
    QString m_slaveTitle;
    QString m_slaveArtist;
    double m_slavePositionMs = 0.0;
    double m_slaveDurationMs = 0.0;
    double m_slavePitch = 0.0;
    double m_slaveBeatDistance = 0.0;
    double m_masterBeatDistance = 0.0;
    double m_masterBpm = 0.0;
    bool m_masterPlaying = false;
    QVariantList m_occupiedDecks;
    QVariantList m_remoteDeckMap;
    QByteArray m_lastDeckMapDigest;
    QString m_lastSyncedSlaveTrackB64;
    QString m_lastSyncedMasterTrackB64;

    // Slave browser & HTTP download state
    QVariantList m_masterPlaylists;
    QVariantList m_masterSearchResults;
    bool m_downloading = false;
    double m_downloadProgress = 0.0;
    QString m_downloadFileName;

    QTcpSocket* m_pDownloadSocket = nullptr;
    QFile* m_pDownloadFile = nullptr;
    QString m_downloadDestPath;
    int m_downloadTargetDeck = 1;
    bool m_downloadHeadersParsed = false;
    QByteArray m_downloadRxBuffer;
    qint64 m_downloadTotalBytes = 0;
    qint64 m_downloadReceivedBytes = 0;
    struct PendingExtraction {
        QVariantMap item;
        int targetDeck = 1;
    };
    QList<PendingExtraction> m_pendingExtractions;
};

} // namespace qml
} // namespace mixxx
