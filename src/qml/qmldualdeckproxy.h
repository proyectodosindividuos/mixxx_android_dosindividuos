#pragma once

#include <QByteArray>
#include <QHash>
#include <QObject>
#include <QQmlEngine>
#include <QString>
#include <QTcpServer>
#include <QTcpSocket>
#include <QTimer>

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
    Q_PROPERTY(int connectedSlavesCount READ connectedSlavesCount NOTIFY slavesChanged)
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

  public:
    explicit QmlDualDeckProxy(QObject* parent = nullptr);
    ~QmlDualDeckProxy() override;

    static QmlDualDeckProxy* create(QQmlEngine* pQmlEngine, QJSEngine* pJsEngine);

    QString role() const { return m_role; }
    bool isMaster() const { return m_role == QLatin1String("master"); }
    bool isSlave() const { return m_role == QLatin1String("slave"); }
    bool connected() const { return m_connected; }
    QString localAddress() const { return m_localAddress; }
    int connectedSlavesCount() const;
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

    void setAssignedDeck(int deck);
    void setMasterHost(const QString& host);

    Q_INVOKABLE void startMaster();
    Q_INVOKABLE void connectSlave(const QString& host, int deck);
    Q_INVOKABLE void stopDualDeck();
    Q_INVOKABLE void sendDeckCommand(const QString& action, const QVariant& value = QVariant());

  signals:
    void stateChanged();
    void slavesChanged();
    void statusChanged();
    void telemetryChanged();

  private slots:
    void onNewConnection();
    void onClientReadyRead();
    void onClientDisconnected();
    void onSlaveReadyRead();
    void onSlaveDisconnected();
    void onBroadcastTick();

  private:
    void setStatus(const QString& text);
    QString detectLocalIp() const;
    void handleSlaveJson(QTcpSocket* client, const QJsonObject& obj);
    void handleMasterJson(const QJsonObject& obj);
    static QByteArray encodeWsTextFrame(const QByteArray& payload);
    static QList<QByteArray> decodeWsFrames(QByteArray& buffer);

    QString m_role = QStringLiteral("standalone");
    bool m_connected = false;
    QString m_localAddress;
    int m_assignedDeck = 1;
    QString m_masterHost = QStringLiteral("192.168.0.10");
    QString m_statusText;

    // Master server state
    QTcpServer* m_pServer = nullptr;
    struct SlaveClient {
        bool wsHandshaked = false;
        int deck = 1;
        QByteArray rxBuffer;
    };
    QHash<QTcpSocket*, SlaveClient> m_clients;
    QTimer m_broadcastTimer;

    // Slave client state
    QTcpSocket* m_pSlaveSocket = nullptr;
    bool m_slaveWsHandshaked = false;
    QByteArray m_slaveRxBuffer;

    bool m_slavePlaying = false;
    double m_slaveBpm = 0.0;
    QString m_slaveTitle;
    QString m_slaveArtist;
    double m_slavePositionMs = 0.0;
    double m_slaveDurationMs = 0.0;
    double m_slavePitch = 0.0;
};

} // namespace qml
} // namespace mixxx
