#include "qml/qmldualdeckproxy.h"

#include <QCryptographicHash>
#include <QDateTime>
#include <QDir>
#include <QFileInfo>
#include <QHostAddress>
#include <QHostInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QNetworkInterface>
#include <QSaveFile>
#include <QSettings>
#include <QSqlDatabase>
#include <QSqlQuery>
#include <QStandardPaths>
#include <QSysInfo>
#include <QUrlQuery>

#include "control/controlobject.h"
#include "mixer/playerinfo.h"
#include "moc_qmldualdeckproxy.cpp"
#include "qml/qmlconfigproxy.h"
#include "track/cue.h"
#include "track/track.h"
#include "util/color/rgbcolor.h"

namespace mixxx {
namespace qml {

namespace {
constexpr quint16 kDualDeckPort = 9980;
constexpr quint16 kDualDeckHttpPort = 9981;
constexpr quint16 kDualDeckDiscoveryPort = 9982;
constexpr int kMaxSlaves = 4;
constexpr qint64 kHttpChunkSize = 65536;
constexpr qint64 kDiscoveryStaleMs = 4500;
constexpr char kWsGuid[] = "258EAFA5-E914-47DA-95CA-C5AB0DC85B11";

bool isPrivateLanIpv4(const QHostAddress& ip) {
    if (ip.protocol() != QAbstractSocket::IPv4Protocol) {
        return false;
    }
    const quint32 addr = ip.toIPv4Address();
    // 192.168.0.0/16, 10.0.0.0/8, 172.16.0.0/12, 169.254.0.0/16 (USB-Ethernet link-local)
    return (addr & 0xFFFF0000U) == 0xC0A80000U ||
            (addr & 0xFF000000U) == 0x0A000000U ||
            (addr & 0xFFF00000U) == 0xAC100000U ||
            (addr & 0xFFFF0000U) == 0xA9FE0000U;
}

bool isWiredUsbLanInterface(const QString& ifaceName) {
    const QString name = ifaceName.toLower();
    return name.startsWith(QLatin1String("eth")) ||
            name.startsWith(QLatin1String("en")) ||
            name.startsWith(QLatin1String("usb")) ||
            name.startsWith(QLatin1String("rndis"));
}

int interfaceLanPriority(const QNetworkInterface& iface, const QHostAddress& ip) {
    const QString name = iface.name().toLower();
    if (name.contains(QLatin1String("rmnet")) ||
            name.contains(QLatin1String("ccmni")) ||
            name.contains(QLatin1String("tun")) ||
            name.contains(QLatin1String("ppp")) ||
            name.contains(QLatin1String("dummy"))) {
        return -1;
    }
    int score = 0;
    if (isWiredUsbLanInterface(name)) {
        score += 200; // Prioritize USB-Ethernet hub / wired LAN over Wi-Fi
    } else if (name.startsWith(QLatin1String("wlan")) ||
            name.startsWith(QLatin1String("ap")) ||
            name.startsWith(QLatin1String("swlan")) ||
            name.contains(QLatin1String("wifi"))) {
        score += 100;
    }
    const quint32 addr = ip.toIPv4Address();
    if ((addr & 0xFFFF0000U) == 0xC0A80000U) {
        score += 50; // 192.168.x.x (standard LAN / Wi-Fi / Android Hotspot)
    } else if ((addr & 0xFFFF0000U) == 0xA9FE0000U) {
        score += 40; // 169.254.x.x (direct USB-Ethernet cable without DHCP)
    } else if ((addr & 0xFFF00000U) == 0xAC100000U) {
        score += 30;
    } else if ((addr & 0xFF000000U) == 0x0A000000U) {
        score += 20;
    }
    return score;
}

QSqlDatabase openMasterReadOnlyDb() {
    const QString connName = QStringLiteral("DualDeckReadOnlyDb");
    if (QSqlDatabase::contains(connName)) {
        QSqlDatabase existing = QSqlDatabase::database(connName);
        if (existing.isOpen()) {
            return existing;
        }
    }
    QString dbPath;
    if (QmlConfigProxy::get()) {
        dbPath = QmlConfigProxy::get()->getSettingsPath() + QStringLiteral("/mixxxdb.sqlite");
    }
    if (dbPath.isEmpty() || !QFile::exists(dbPath)) {
        dbPath = QStandardPaths::writableLocation(QStandardPaths::AppDataLocation) +
                QStringLiteral("/mixxxdb.sqlite");
    }
    QSqlDatabase db = QSqlDatabase::contains(connName)
            ? QSqlDatabase::database(connName)
            : QSqlDatabase::addDatabase(QStringLiteral("QSQLITE"), connName);
    db.setDatabaseName(dbPath);
    db.setConnectOptions(QStringLiteral("QSQLITE_OPEN_READONLY"));
    db.open();
    return db;
}

bool isAudioFileExtension(const QString& path) {
    const QString ext = QFileInfo(path).suffix().toLower();
    return ext == QLatin1String("mp3") || ext == QLatin1String("flac") ||
            ext == QLatin1String("wav") || ext == QLatin1String("m4a") ||
            ext == QLatin1String("aac") || ext == QLatin1String("ogg") ||
            ext == QLatin1String("aiff") || ext == QLatin1String("aif") ||
            ext == QLatin1String("opus");
}
} // namespace

QmlDualDeckProxy::QmlDualDeckProxy(QObject* parent)
        : QObject(parent) {
    QSettings settings;
    m_assignedDeck = qBound(1, settings.value(QStringLiteral("DualDeck/assignedDeck"), 1).toInt(), 4);
    m_masterHost = settings.value(QStringLiteral("DualDeck/masterHost"), QStringLiteral("192.168.0.10")).toString();
    const QString defaultAlias = QSysInfo::prettyProductName().trimmed().isEmpty()
            ? QHostInfo::localHostName()
            : QSysInfo::prettyProductName().trimmed();
    m_deviceAlias = settings.value(QStringLiteral("DualDeck/deviceAlias"), defaultAlias).toString();
    m_autoReconnect = settings.value(QStringLiteral("DualDeck/autoReconnect"), true).toBool();
    m_autoCloseOnConnect = settings.value(QStringLiteral("DualDeck/autoCloseOnConnect"), false).toBool();
    m_singleDeckMode = settings.value(QStringLiteral("DualDeck/singleDeckMode"), true).toBool();
    m_showStackedWaveform = settings.value(QStringLiteral("DualDeck/showStackedWaveform"), true).toBool();
    m_showPhaseMeter = settings.value(QStringLiteral("DualDeck/showPhaseMeter"), true).toBool();
    m_localAddress = detectLocalIp(&m_networkTransport);

    connect(&m_broadcastTimer, &QTimer::timeout, this, &QmlDualDeckProxy::onBroadcastTick);

    m_connectTimeoutTimer.setSingleShot(true);
    m_connectTimeoutTimer.setInterval(5000);
    connect(&m_connectTimeoutTimer, &QTimer::timeout, this, [this]() {
        if (m_pSlaveSocket && !m_slaveWsHandshaked) {
            m_pSlaveSocket->abort();
            m_connected = false;
            setStatus(tr("Timeout connecting to %1:%2").arg(m_masterHost).arg(kDualDeckPort));
            emit stateChanged();
        }
    });

    m_pDiscoverySocket = new QUdpSocket(this);
    if (m_pDiscoverySocket->bind(QHostAddress::AnyIPv4,
                kDualDeckDiscoveryPort,
                QUdpSocket::ShareAddress | QUdpSocket::ReuseAddressHint)) {
        connect(m_pDiscoverySocket,
                &QUdpSocket::readyRead,
                this,
                &QmlDualDeckProxy::onDiscoveryReadyRead);
    }
    connect(&m_discoveryTimer, &QTimer::timeout, this, &QmlDualDeckProxy::onDiscoveryTick);
    m_discoveryTimer.start(1000);
}

QmlDualDeckProxy::~QmlDualDeckProxy() {
    stopDualDeck();
}

QmlDualDeckProxy* QmlDualDeckProxy::create(QQmlEngine* pQmlEngine, [[maybe_unused]] QJSEngine* pJsEngine) {
    return new QmlDualDeckProxy(pQmlEngine);
}

void QmlDualDeckProxy::setStatus(const QString& text) {
    if (m_statusText != text) {
        m_statusText = text;
        emit statusChanged();
    }
}

QString QmlDualDeckProxy::cacheDirectory() const {
#ifdef Q_OS_ANDROID
    const QString dir = QStringLiteral("/storage/emulated/0/Mixxx/DualDeckCache");
#else
    const QString dir = QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation) +
            QStringLiteral("/Mixxx/DualDeckCache");
#endif
    QDir().mkpath(dir);
    return dir;
}

QString QmlDualDeckProxy::detectLocalIp(QString* pTransportOut) const {
    QString bestIp;
    QString bestTransport = QStringLiteral("Wi-Fi");
    int bestScore = -1;
    for (const QNetworkInterface& iface : QNetworkInterface::allInterfaces()) {
        if (!(iface.flags() & QNetworkInterface::IsUp) ||
                (iface.flags() & QNetworkInterface::IsLoopBack)) {
            continue;
        }
        for (const QNetworkAddressEntry& entry : iface.addressEntries()) {
            const QHostAddress ip = entry.ip();
            if (ip.protocol() != QAbstractSocket::IPv4Protocol) {
                continue;
            }
            const int score = interfaceLanPriority(iface, ip);
            if (score > bestScore) {
                bestScore = score;
                bestIp = ip.toString();
                bestTransport = isWiredUsbLanInterface(iface.name())
                        ? QStringLiteral("LAN USB")
                        : QStringLiteral("Wi-Fi");
            } else if (bestIp.isEmpty() && score >= 0) {
                bestIp = ip.toString();
                bestTransport = isWiredUsbLanInterface(iface.name())
                        ? QStringLiteral("LAN USB")
                        : QStringLiteral("Wi-Fi");
            }
        }
    }
    if (pTransportOut) {
        *pTransportOut = bestIp.isEmpty() ? QStringLiteral("Local") : bestTransport;
    }
    return bestIp.isEmpty() ? QStringLiteral("127.0.0.1") : bestIp;
}

int QmlDualDeckProxy::primarySlaveDeck() const {
    for (auto it = m_clients.constBegin(); it != m_clients.constEnd(); ++it) {
        if (it->wsHandshaked && it->deck > 1) {
            return it->deck;
        }
    }
    return 2;
}

QVariantList QmlDualDeckProxy::discoveredMasters() const {
    QVariantList list;
    list.reserve(m_discoveredMasters.size());
    for (const auto& m : m_discoveredMasters) {
        list.append(QVariantMap{
                {QStringLiteral("host"), m.host},
                {QStringLiteral("wsPort"), m.wsPort},
                {QStringLiteral("httpPort"), m.httpPort},
                {QStringLiteral("name"), m.name},
        });
    }
    return list;
}

void QmlDualDeckProxy::onDiscoveryTick() {
    const qint64 now = QDateTime::currentMSecsSinceEpoch();
    if (isMaster() && m_pDiscoverySocket) {
        QString newTransport;
        const QString newIp = detectLocalIp(&newTransport);
        if (newIp != m_localAddress || newTransport != m_networkTransport) {
            m_localAddress = newIp;
            m_networkTransport = newTransport;
            emit stateChanged();
        }
        QJsonObject beacon{
                {QStringLiteral("type"), QStringLiteral("mixxx_dualdeck_beacon")},
                {QStringLiteral("host"), m_localAddress},
                {QStringLiteral("ws_port"), kDualDeckPort},
                {QStringLiteral("http_port"), kDualDeckHttpPort},
                {QStringLiteral("name"), m_deviceAlias.isEmpty() ? QHostInfo::localHostName() : m_deviceAlias},
        };
        const QByteArray payload = QJsonDocument(beacon).toJson(QJsonDocument::Compact);
        m_pDiscoverySocket->writeDatagram(payload, QHostAddress::Broadcast, kDualDeckDiscoveryPort);
        for (const QNetworkInterface& iface : QNetworkInterface::allInterfaces()) {
            if (!(iface.flags() & QNetworkInterface::IsUp) ||
                    (iface.flags() & QNetworkInterface::IsLoopBack) ||
                    !(iface.flags() & QNetworkInterface::CanBroadcast)) {
                continue;
            }
            for (const QNetworkAddressEntry& entry : iface.addressEntries()) {
                if (isPrivateLanIpv4(entry.ip()) && !entry.broadcast().isNull()) {
                    m_pDiscoverySocket->writeDatagram(payload, entry.broadcast(), kDualDeckDiscoveryPort);
                }
            }
        }
        return;
    }

    if (isSlave() && m_slaveWsHandshaked) {
        if (now - m_lastPingSentMs >= 2000) {
            pingMaster();
        }
    }

    bool changed = false;
    for (int i = m_discoveredMasters.size() - 1; i >= 0; --i) {
        if (now - m_discoveredMasters[i].lastSeenMs > kDiscoveryStaleMs) {
            m_discoveredMasters.removeAt(i);
            changed = true;
        }
    }
    if (changed) {
        emit discoveryUpdated();
    }
}

void QmlDualDeckProxy::onDiscoveryReadyRead() {
    if (!m_pDiscoverySocket || isMaster()) {
        while (m_pDiscoverySocket && m_pDiscoverySocket->hasPendingDatagrams()) {
            m_pDiscoverySocket->readDatagram(nullptr, 0);
        }
        return;
    }
    const qint64 now = QDateTime::currentMSecsSinceEpoch();
    if (isSlave() && m_slaveWsHandshaked) {
        if (now - m_lastPingSentMs >= 2000) {
            pingMaster();
        }
    }

    bool changed = false;
    while (m_pDiscoverySocket->hasPendingDatagrams()) {
        QByteArray datagram;
        datagram.resize(static_cast<int>(m_pDiscoverySocket->pendingDatagramSize()));
        QHostAddress senderIp;
        m_pDiscoverySocket->readDatagram(datagram.data(), datagram.size(), &senderIp);

        const QJsonDocument doc = QJsonDocument::fromJson(datagram);
        if (!doc.isObject()) {
            continue;
        }
        const QJsonObject obj = doc.object();
        if (obj.value(QStringLiteral("type")).toString() != QLatin1String("mixxx_dualdeck_beacon")) {
            continue;
        }
        QString host = senderIp.toString();
        if (host.startsWith(QLatin1String("::ffff:"))) {
            host = host.mid(7);
        }
        if (host.isEmpty() || host == QLatin1String("127.0.0.1")) {
            host = obj.value(QStringLiteral("host")).toString();
        }
        if (host.isEmpty() || host == m_localAddress) {
            continue;
        }
        const int wsPort = obj.value(QStringLiteral("ws_port")).toInt(kDualDeckPort);
        const int httpPort = obj.value(QStringLiteral("http_port")).toInt(kDualDeckHttpPort);
        QString name = obj.value(QStringLiteral("name")).toString();
        if (name.isEmpty()) {
            name = host;
        }

        bool found = false;
        for (auto& m : m_discoveredMasters) {
            if (m.host == host) {
                m.wsPort = wsPort;
                m.httpPort = httpPort;
                m.name = name;
                m.lastSeenMs = now;
                found = true;
                break;
            }
        }
        if (!found) {
            m_discoveredMasters.append(DiscoveredMaster{host, wsPort, httpPort, name, now});
            changed = true;
        }
    }
    if (changed) {
        emit discoveryUpdated();
    }
}

int QmlDualDeckProxy::connectedSlavesCount() const {
    int count = 0;
    for (const auto& c : m_clients) {
        if (c.wsHandshaked) {
            ++count;
        }
    }
    return count;
}

QVariantList QmlDualDeckProxy::slaveDecks() const {
    QVariantList list;
    for (const auto& c : m_clients) {
        if (c.wsHandshaked && !list.contains(c.deck)) {
            list.append(c.deck);
        }
    }
    return list;
}

QVariantList QmlDualDeckProxy::deckMap() const {
    if (isSlave() && !m_remoteDeckMap.isEmpty()) {
        return m_remoteDeckMap;
    }
    QVariantList list;
    for (int d = 1; d <= 4; ++d) {
        const QString group = QStringLiteral("[Channel%1]").arg(d);
        QString title;
        if (TrackPointer pTrack = PlayerInfo::instance().getTrackInfo(group)) {
            title = pTrack->getTitle();
            if (title.isEmpty()) {
                title = QFileInfo(pTrack->getLocation()).completeBaseName();
            }
        }
        const double bpm = ControlObject::get(ConfigKey(group, QStringLiteral("bpm")));
        const bool playing = ControlObject::get(ConfigKey(group, QStringLiteral("play"))) > 0.0 &&
                ControlObject::get(ConfigKey(group, QStringLiteral("scratch2_enable"))) <= 0.0;

        QString roleName = QStringLiteral("free");
        bool occupied = false;
        QString alias;
        int latency = -1;
        if (d == 1) {
            roleName = QStringLiteral("master");
            occupied = true;
            alias = m_deviceAlias.isEmpty() ? QStringLiteral("Maestro") : m_deviceAlias;
            latency = 0;
        } else {
            for (auto it = m_clients.constBegin(); it != m_clients.constEnd(); ++it) {
                if (it->wsHandshaked && it->deck == d) {
                    roleName = QStringLiteral("slave");
                    occupied = true;
                    alias = it->alias.isEmpty() ? QStringLiteral("Esclavo D%1").arg(d) : it->alias;
                    latency = it->latencyMs;
                    break;
                }
            }
        }
        list.append(QVariantMap{
                {QStringLiteral("deck"), d},
                {QStringLiteral("role"), roleName},
                {QStringLiteral("occupied"), occupied},
                {QStringLiteral("alias"), alias},
                {QStringLiteral("latencyMs"), latency},
                {QStringLiteral("title"), title},
                {QStringLiteral("bpm"), bpm},
                {QStringLiteral("playing"), playing},
        });
    }
    return list;
}

void QmlDualDeckProxy::setDeviceAlias(const QString& alias) {
    const QString clean = alias.trimmed().left(24);
    if (m_deviceAlias != clean) {
        m_deviceAlias = clean;
        QSettings settings;
        settings.setValue(QStringLiteral("DualDeck/deviceAlias"), clean);
        emit stateChanged();
        emit telemetryChanged();
    }
}

void QmlDualDeckProxy::setAutoReconnect(bool enabled) {
    if (m_autoReconnect != enabled) {
        m_autoReconnect = enabled;
        QSettings().setValue(QStringLiteral("DualDeck/autoReconnect"), enabled);
        emit stateChanged();
    }
}

void QmlDualDeckProxy::setAutoCloseOnConnect(bool enabled) {
    if (m_autoCloseOnConnect != enabled) {
        m_autoCloseOnConnect = enabled;
        QSettings().setValue(QStringLiteral("DualDeck/autoCloseOnConnect"), enabled);
        emit stateChanged();
    }
}

void QmlDualDeckProxy::setSingleDeckMode(bool enabled) {
    if (m_singleDeckMode != enabled) {
        m_singleDeckMode = enabled;
        QSettings().setValue(QStringLiteral("DualDeck/singleDeckMode"), enabled);
        emit stateChanged();
    }
}

void QmlDualDeckProxy::setShowStackedWaveform(bool enabled) {
    if (m_showStackedWaveform != enabled) {
        m_showStackedWaveform = enabled;
        QSettings().setValue(QStringLiteral("DualDeck/showStackedWaveform"), enabled);
        emit stateChanged();
    }
}

void QmlDualDeckProxy::setShowPhaseMeter(bool enabled) {
    if (m_showPhaseMeter != enabled) {
        m_showPhaseMeter = enabled;
        QSettings().setValue(QStringLiteral("DualDeck/showPhaseMeter"), enabled);
        emit stateChanged();
    }
}

void QmlDualDeckProxy::pingMaster() {
    if (!isSlave() || !m_pSlaveSocket || !m_slaveWsHandshaked) {
        return;
    }
    m_lastPingSentMs = QDateTime::currentMSecsSinceEpoch();
    QJsonObject ping{
            {QStringLiteral("type"), QStringLiteral("ping")},
            {QStringLiteral("ts"), m_lastPingSentMs},
            {QStringLiteral("last_latency_ms"), m_latencyMs},
    };
    m_pSlaveSocket->write(encodeWsTextFrame(QJsonDocument(ping).toJson(QJsonDocument::Compact)));
}

void QmlDualDeckProxy::reassignSlaveDeck(int currentDeck, int newDeck) {
    if (!isMaster()) {
        return;
    }
    const int target = qBound(2, newDeck, 4);
    for (auto it = m_clients.begin(); it != m_clients.end(); ++it) {
        if (it->wsHandshaked && it->deck == currentDeck) {
            it->deck = target;
            QJsonObject msg{
                    {QStringLiteral("type"), QStringLiteral("assign_deck")},
                    {QStringLiteral("deck"), target},
            };
            it.key()->write(encodeWsTextFrame(QJsonDocument(msg).toJson(QJsonDocument::Compact)));
            emit slavesChanged();
            emit telemetryChanged();
            break;
        }
    }
}

void QmlDualDeckProxy::disconnectSlaveByDeck(int deck) {
    if (!isMaster()) {
        return;
    }
    for (auto it = m_clients.begin(); it != m_clients.end(); ++it) {
        if (it->wsHandshaked && it->deck == deck) {
            QJsonObject msg{{QStringLiteral("type"), QStringLiteral("kick")}};
            it.key()->write(encodeWsTextFrame(QJsonDocument(msg).toJson(QJsonDocument::Compact)));
            it.key()->disconnectFromHost();
            break;
        }
    }
}

void QmlDualDeckProxy::setAssignedDeck(int deck) {
    const int d = qBound(1, deck, 4);
    if (m_assignedDeck != d) {
        m_assignedDeck = d;
        QSettings settings;
        settings.setValue(QStringLiteral("DualDeck/assignedDeck"), d);
        emit stateChanged();
    }
}

void QmlDualDeckProxy::setMasterHost(const QString& host) {
    if (m_masterHost != host) {
        m_masterHost = host;
        QSettings settings;
        settings.setValue(QStringLiteral("DualDeck/masterHost"), host);
        emit stateChanged();
    }
}

void QmlDualDeckProxy::startMaster() {
    stopDualDeck();
    m_localAddress = detectLocalIp(&m_networkTransport);

    m_pServer = new QTcpServer(this);
    connect(m_pServer, &QTcpServer::newConnection, this, &QmlDualDeckProxy::onNewConnection);
    if (!m_pServer->listen(QHostAddress::AnyIPv4, kDualDeckPort)) {
        setStatus(tr("Failed to listen on port %1").arg(kDualDeckPort));
        delete m_pServer;
        m_pServer = nullptr;
        return;
    }

    m_pHttpServer = new QTcpServer(this);
    connect(m_pHttpServer, &QTcpServer::newConnection, this, &QmlDualDeckProxy::onHttpNewConnection);
    if (!m_pHttpServer->listen(QHostAddress::AnyIPv4, kDualDeckHttpPort)) {
        setStatus(tr("Master WS ok, HTTP port %1 failed").arg(kDualDeckHttpPort));
    } else {
        setStatus(tr("Master active: %1:%2 (HTTP %3)").arg(m_localAddress).arg(kDualDeckPort).arg(kDualDeckHttpPort));
    }

    m_role = QStringLiteral("master");
    m_connected = true;
    m_broadcastTimer.start(16); // 60 Hz smooth telemetry
    emit stateChanged();
}

void QmlDualDeckProxy::connectSlave(const QString& host, int deck) {
    stopDualDeck();
    const QString cleanHost = host.trimmed();
    if (cleanHost.isEmpty()) {
        setStatus(tr("Enter Master IP or tap a discovered device"));
        return;
    }
    setAssignedDeck(deck);
    setMasterHost(cleanHost);

    m_role = QStringLiteral("slave");
    m_connected = false;
    m_slaveWsHandshaked = false;
    m_slaveRxBuffer.clear();

    m_pSlaveSocket = new QTcpSocket(this);
    m_pSlaveSocket->setSocketOption(QAbstractSocket::LowDelayOption, 1);
    connect(m_pSlaveSocket, &QTcpSocket::connected, this, [this]() {
        const QByteArray key = QByteArray("mixxxdualdeckkey").toBase64();
        const QByteArray req =
                "GET /deck HTTP/1.1\r\n"
                "Host: " + m_masterHost.toUtf8() + ":9980\r\n"
                "Upgrade: websocket\r\n"
                "Connection: Upgrade\r\n"
                "Sec-WebSocket-Key: " + key + "\r\n"
                "Sec-WebSocket-Version: 13\r\n\r\n";
        m_pSlaveSocket->write(req);
    });
    connect(m_pSlaveSocket, &QTcpSocket::readyRead, this, &QmlDualDeckProxy::onSlaveReadyRead);
    connect(m_pSlaveSocket, &QTcpSocket::disconnected, this, &QmlDualDeckProxy::onSlaveDisconnected);
    connect(m_pSlaveSocket,
            &QAbstractSocket::errorOccurred,
            this,
            [this](QAbstractSocket::SocketError) {
                m_connectTimeoutTimer.stop();
                m_connected = false;
                m_slaveWsHandshaked = false;
                const QString err = m_pSlaveSocket ? m_pSlaveSocket->errorString() : tr("Socket error");
                setStatus(tr("Connection error (%1): %2").arg(m_masterHost, err));
                emit stateChanged();
            });
    m_connectTimeoutTimer.start();
    m_pSlaveSocket->connectToHost(m_masterHost, kDualDeckPort);
    setStatus(tr("Connecting to %1:%2 (Deck %3)...").arg(m_masterHost).arg(kDualDeckPort).arg(m_assignedDeck));
    emit stateChanged();
}

void QmlDualDeckProxy::stopDualDeck() {
    m_connectTimeoutTimer.stop();
    m_broadcastTimer.stop();
    m_lastSyncedSlaveTrackB64.clear();
    m_lastSyncedMasterTrackB64.clear();
    m_occupiedDecks.clear();
    for (auto it = m_clients.begin(); it != m_clients.end(); ++it) {
        it.key()->deleteLater();
    }
    m_clients.clear();

    for (auto it = m_httpClients.begin(); it != m_httpClients.end(); ++it) {
        if (it->file) {
            it->file->close();
            delete it->file;
        }
        it.key()->deleteLater();
    }
    m_httpClients.clear();

    if (m_pServer) {
        m_pServer->close();
        m_pServer->deleteLater();
        m_pServer = nullptr;
    }
    if (m_pHttpServer) {
        m_pHttpServer->close();
        m_pHttpServer->deleteLater();
        m_pHttpServer = nullptr;
    }
    if (m_pSlaveSocket) {
        m_pSlaveSocket->disconnectFromHost();
        m_pSlaveSocket->deleteLater();
        m_pSlaveSocket = nullptr;
    }
    if (m_pDownloadSocket) {
        m_pDownloadSocket->abort();
        m_pDownloadSocket->deleteLater();
        m_pDownloadSocket = nullptr;
    }
    if (m_pDownloadFile) {
        m_pDownloadFile->close();
        delete m_pDownloadFile;
        m_pDownloadFile = nullptr;
    }
    if (m_downloading) {
        m_downloading = false;
        m_downloadProgress = 0.0;
        emit downloadStateChanged();
    }
    m_pendingExtractions.clear();

    m_role = QStringLiteral("standalone");
    m_connected = false;
    setStatus(tr("Standalone mode"));
    emit stateChanged();
    emit slavesChanged();
}

void QmlDualDeckProxy::onNewConnection() {
    while (m_pServer && m_pServer->hasPendingConnections()) {
        QTcpSocket* client = m_pServer->nextPendingConnection();
        if (m_clients.size() >= kMaxSlaves) {
            client->close();
            client->deleteLater();
            continue;
        }
        m_clients.insert(client, SlaveClient{});
        client->setSocketOption(QAbstractSocket::LowDelayOption, 1);
        connect(client, &QTcpSocket::readyRead, this, &QmlDualDeckProxy::onClientReadyRead);
        connect(client, &QTcpSocket::disconnected, this, &QmlDualDeckProxy::onClientDisconnected);
    }
}

void QmlDualDeckProxy::onClientDisconnected() {
    auto* client = qobject_cast<QTcpSocket*>(sender());
    if (client) {
        m_clients.remove(client);
        client->deleteLater();
        emit slavesChanged();
    }
}

void QmlDualDeckProxy::onClientReadyRead() {
    auto* client = qobject_cast<QTcpSocket*>(sender());
    if (!client || !m_clients.contains(client)) {
        return;
    }
    SlaveClient& state = m_clients[client];
    state.rxBuffer.append(client->readAll());

    if (!state.wsHandshaked) {
        const int idx = state.rxBuffer.indexOf("\r\n\r\n");
        if (idx < 0) {
            return;
        }
        const QByteArray headers = state.rxBuffer.left(idx);
        state.rxBuffer.remove(0, idx + 4);

        QByteArray wsKey;
        for (const QByteArray& line : headers.split('\n')) {
            if (line.toLower().startsWith("sec-websocket-key:")) {
                wsKey = line.mid(18).trimmed();
                break;
            }
        }
        const QByteArray accept = QCryptographicHash::hash(wsKey + kWsGuid, QCryptographicHash::Sha1).toBase64();
        const QByteArray resp =
                "HTTP/1.1 101 Switching Protocols\r\n"
                "Upgrade: websocket\r\n"
                "Connection: Upgrade\r\n"
                "Sec-WebSocket-Accept: " + accept + "\r\n\r\n";
        client->write(resp);
        state.wsHandshaked = true;
        emit slavesChanged();
    }

    for (const QByteArray& msg : decodeWsFrames(state.rxBuffer)) {
        const QJsonDocument doc = QJsonDocument::fromJson(msg);
        if (doc.isObject()) {
            handleSlaveJson(client, doc.object());
        }
    }
}

void QmlDualDeckProxy::handleSlaveJson(QTcpSocket* client, const QJsonObject& obj) {
    const QString type = obj.value(QStringLiteral("type")).toString();
    if (type == QLatin1String("register")) {
        const int deck = qBound(1, obj.value(QStringLiteral("deck")).toInt(1), 4);
        m_clients[client].deck = deck;
        m_clients[client].alias = obj.value(QStringLiteral("alias")).toString().trimmed();
        QJsonObject ack{
                {QStringLiteral("type"), QStringLiteral("registered")},
                {QStringLiteral("deck"), deck},
                {QStringLiteral("master_platform"), QStringLiteral("android")},
                {QStringLiteral("http_port"), kDualDeckHttpPort},
        };
        client->write(encodeWsTextFrame(QJsonDocument(ack).toJson(QJsonDocument::Compact)));
        emit slavesChanged();
        emit telemetryChanged();
        return;
    }

    if (type == QLatin1String("ping")) {
        const qint64 ts = obj.value(QStringLiteral("ts")).toInteger();
        const int reportedLatency = obj.value(QStringLiteral("last_latency_ms")).toInt(-1);
        if (reportedLatency >= 0 && m_clients.contains(client)) {
            m_clients[client].latencyMs = reportedLatency;
        }
        QJsonObject pong{
                {QStringLiteral("type"), QStringLiteral("pong")},
                {QStringLiteral("ts"), ts},
        };
        client->write(encodeWsTextFrame(QJsonDocument(pong).toJson(QJsonDocument::Compact)));
        return;
    }

    if (type == QLatin1String("browser_playlists")) {
        QJsonObject resp{
                {QStringLiteral("type"), QStringLiteral("browser_playlists_result")},
                {QStringLiteral("playlists"), queryMasterPlaylistsJson()},
        };
        client->write(encodeWsTextFrame(QJsonDocument(resp).toJson(QJsonDocument::Compact)));
        return;
    }

    if (type == QLatin1String("browser_query")) {
        const QString query = obj.value(QStringLiteral("query")).toString();
        const int playlistId = obj.value(QStringLiteral("playlist_id")).toInt(-1);
        const QString crateName = obj.value(QStringLiteral("crate_name")).toString();
        QJsonObject resp{
                {QStringLiteral("type"), QStringLiteral("browser_results")},
                {QStringLiteral("items"), queryMasterTracksJson(query, playlistId, crateName)},
        };
        client->write(encodeWsTextFrame(QJsonDocument(resp).toJson(QJsonDocument::Compact)));
        return;
    }

    if (type == QLatin1String("deck_cmd")) {
        const int deck = qBound(1, obj.value(QStringLiteral("deck")).toInt(1), 4);
        const QString action = obj.value(QStringLiteral("action")).toString();
        // Security: reject any DMX command from slaves
        if (action.startsWith(QLatin1String("dmx"), Qt::CaseInsensitive)) {
            return;
        }
        const QString group = QStringLiteral("[Channel%1]").arg(deck);
        if (action == QLatin1String("play") || action == QLatin1String("play_toggle")) {
            const double cur = ControlObject::get(ConfigKey(group, QStringLiteral("play")));
            ControlObject::set(ConfigKey(group, QStringLiteral("play")), cur > 0.0 ? 0.0 : 1.0);
        } else if (action == QLatin1String("cue")) {
            ControlObject::set(ConfigKey(group, QStringLiteral("cue_default")), obj.value(QStringLiteral("value")).toDouble(1.0));
        } else if (action == QLatin1String("sync")) {
            ControlObject::set(ConfigKey(group, QStringLiteral("beatsync")), 1.0);
        } else if (action == QLatin1String("pitch_set")) {
            ControlObject::set(ConfigKey(group, QStringLiteral("rate")), obj.value(QStringLiteral("value")).toDouble(0.0));
        } else if (action == QLatin1String("pitch_delta")) {
            const double cur = ControlObject::get(ConfigKey(group, QStringLiteral("rate")));
            ControlObject::set(ConfigKey(group, QStringLiteral("rate")), cur + obj.value(QStringLiteral("value")).toDouble(0.0));
        } else if (action == QLatin1String("hotcue_press") || action == QLatin1String("hotcue")) {
            const int hc = qBound(1, obj.value(QStringLiteral("value")).toInt(1), 8);
            ControlObject::set(ConfigKey(group, QStringLiteral("hotcue_%1_activate").arg(hc)), 1.0);
        } else if (action == QLatin1String("hotcue_release")) {
            const int hc = qBound(1, obj.value(QStringLiteral("value")).toInt(1), 8);
            ControlObject::set(ConfigKey(group, QStringLiteral("hotcue_%1_activate").arg(hc)), 0.0);
        } else if (action == QLatin1String("hotcue_clear")) {
            const int hc = qBound(1, obj.value(QStringLiteral("value")).toInt(1), 8);
            ControlObject::set(ConfigKey(group, QStringLiteral("hotcue_%1_clear").arg(hc)), 1.0);
        } else if (action == QLatin1String("loop_toggle")) {
            const int beats = qMax(1, obj.value(QStringLiteral("value")).toInt(4));
            ControlObject::set(ConfigKey(group, QStringLiteral("beatloop_%1_toggle").arg(beats)), 1.0);
        } else if (action == QLatin1String("loop_halve")) {
            ControlObject::set(ConfigKey(group, QStringLiteral("loop_halve")), 1.0);
        } else if (action == QLatin1String("loop_double")) {
            ControlObject::set(ConfigKey(group, QStringLiteral("loop_double")), 1.0);
        } else if (action == QLatin1String("reloop_toggle")) {
            ControlObject::set(ConfigKey(group, QStringLiteral("reloop_toggle")), 1.0);
        } else if (action == QLatin1String("reverse")) {
            ControlObject::set(ConfigKey(group, QStringLiteral("reverseroll")), obj.value(QStringLiteral("value")).toDouble(0.0));
        } else if (action == QLatin1String("keylock")) {
            const double cur = ControlObject::get(ConfigKey(group, QStringLiteral("keylock")));
            ControlObject::set(ConfigKey(group, QStringLiteral("keylock")), cur > 0.0 ? 0.0 : 1.0);
        } else if (action == QLatin1String("slip_enabled")) {
            const double cur = ControlObject::get(ConfigKey(group, QStringLiteral("slip_enabled")));
            ControlObject::set(ConfigKey(group, QStringLiteral("slip_enabled")), cur > 0.0 ? 0.0 : 1.0);
        } else if (action.startsWith(QLatin1String("fx_assign_"))) {
            bool okUnit = false;
            const int unit = action.mid(10).toInt(&okUnit);
            if (okUnit >= 1 && unit <= 4) {
                const QString unitGroup = QStringLiteral("[EffectRack1_EffectUnit%1]").arg(unit);
                const QString assignKey = QStringLiteral("group_%1_enable").arg(group);
                const double val = obj.value(QStringLiteral("value")).toDouble(-1.0);
                if (val >= 0.0) {
                    ControlObject::set(ConfigKey(unitGroup, assignKey), val > 0.0 ? 1.0 : 0.0);
                } else {
                    const double cur = ControlObject::get(ConfigKey(unitGroup, assignKey));
                    ControlObject::set(ConfigKey(unitGroup, assignKey), cur > 0.0 ? 0.0 : 1.0);
                }
            }
        } else if (action == QLatin1String("beatjump")) {
            ControlObject::set(ConfigKey(group, QStringLiteral("beatjump")), obj.value(QStringLiteral("value")).toDouble(4.0));
        } else if (action == QLatin1String("scratch_pos_enable")) {
            ControlObject::set(ConfigKey(group, QStringLiteral("scratch_position_enable")), obj.value(QStringLiteral("value")).toDouble(0.0));
        } else if (action == QLatin1String("scratch_pos")) {
            ControlObject::set(ConfigKey(group, QStringLiteral("scratch_position")), obj.value(QStringLiteral("value")).toDouble(0.0));
        } else if (action == QLatin1String("seek")) {
            const double pos = qBound(0.0, obj.value(QStringLiteral("value")).toDouble(0.0), 1.0);
            ControlObject::set(ConfigKey(group, QStringLiteral("playposition")), pos);
        } else if (action == QLatin1String("quantize")) {
            const double qVal = obj.value(QStringLiteral("value")).toDouble(0.0) > 0.0 ? 1.0 : 0.0;
            for (int d = 1; d <= 4; ++d) {
                ControlObject::set(ConfigKey(QStringLiteral("[Channel%1]").arg(d), QStringLiteral("quantize")), qVal);
            }
        }
        return;
    }

    if (type == QLatin1String("slipmat_sync_push")) {
        const int added = applySlipmatSyncPayload(obj);
        setStatus(tr("Slipmats sincronizados (%1 nuevos)").arg(added));
        emit slipmatsSynced();
        // Broadcast to other slaves so everyone stays in sync
        const QByteArray forward = encodeWsTextFrame(
                QJsonDocument(obj).toJson(QJsonDocument::Compact));
        for (auto it = m_clients.begin(); it != m_clients.end(); ++it) {
            if (it.key() != client && it.value().wsHandshaked) {
                it.key()->write(forward);
            }
        }
        return;
    }

    if (type == QLatin1String("load_track")) {
        const int deck = qBound(1, obj.value(QStringLiteral("deck")).toInt(1), 4);
        const int id = obj.value(QStringLiteral("id")).toInt(-1);
        const QString pathB64 = obj.value(QStringLiteral("path_b64")).toString();
        QString filePath;
        if (id > 0) {
            filePath = resolveTrackPathById(id);
        } else if (!pathB64.isEmpty()) {
            const QString decoded = QString::fromUtf8(
                    QByteArray::fromBase64(pathB64.toLatin1(), QByteArray::Base64UrlEncoding));
            if (isAudioFileExtension(decoded)) {
                filePath = decoded;
            }
        }
        if (!filePath.isEmpty() && QFile::exists(filePath)) {
            setStatus(tr("Loading on Master Deck %1: %2").arg(deck).arg(QFileInfo(filePath).fileName()));
            emit trackReadyForLocalDeck(QUrl::fromLocalFile(filePath).toString(), deck);
        } else {
            setStatus(tr("Track not found on Master (Deck %1)").arg(deck));
        }
    }
}

QJsonArray QmlDualDeckProxy::queryMasterPlaylistsJson() const {
    QJsonArray arr;
    arr.append(QJsonObject{
            {QStringLiteral("kind"), QStringLiteral("all")},
            {QStringLiteral("id"), -1},
            {QStringLiteral("name"), QStringLiteral("Toda la Biblioteca")},
    });

    QSqlDatabase db = openMasterReadOnlyDb();
    if (db.isOpen()) {
        QSqlQuery q(db);
        if (q.exec(QStringLiteral("SELECT id, name FROM Playlists WHERE hidden = 0 ORDER BY name ASC"))) {
            while (q.next()) {
                arr.append(QJsonObject{
                        {QStringLiteral("kind"), QStringLiteral("playlist")},
                        {QStringLiteral("id"), q.value(0).toInt()},
                        {QStringLiteral("name"), q.value(1).toString()},
                });
            }
        }
    }

    // Also include Serato / DriveSync crates from android_crates_bundle.json
#ifdef Q_OS_ANDROID
    const QString bundlePath = QStringLiteral("/storage/emulated/0/Mixxx/Serato/android_crates_bundle.json");
#else
    const QString bundlePath = QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation) +
            QStringLiteral("/Mixxx/Serato/android_crates_bundle.json");
#endif
    QFile f(bundlePath);
    if (f.open(QIODevice::ReadOnly)) {
        const QJsonDocument doc = QJsonDocument::fromJson(f.readAll());
        const QJsonArray crates = doc.isObject() ? doc.object().value(QStringLiteral("crates")).toArray() : doc.array();
        for (const QJsonValue& v : crates) {
            const QString cName = v.toObject().value(QStringLiteral("name")).toString();
            if (!cName.isEmpty()) {
                arr.append(QJsonObject{
                        {QStringLiteral("kind"), QStringLiteral("crate")},
                        {QStringLiteral("id"), -2},
                        {QStringLiteral("crate_name"), cName},
                        {QStringLiteral("name"), QStringLiteral("Crate: %1").arg(cName)},
                });
            }
        }
    }
    return arr;
}

QJsonArray QmlDualDeckProxy::queryMasterTracksJson(const QString& query, int playlistId, const QString& crateName) const {
    QJsonArray arr;
    const QString trimmed = query.trimmed();
    const QStringList tokens = trimmed.split(QLatin1Char(' '), Qt::SkipEmptyParts);

    if (!crateName.isEmpty()) {
#ifdef Q_OS_ANDROID
        const QString bundlePath = QStringLiteral("/storage/emulated/0/Mixxx/Serato/android_crates_bundle.json");
#else
        const QString bundlePath = QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation) +
                QStringLiteral("/Mixxx/Serato/android_crates_bundle.json");
#endif
        QFile f(bundlePath);
        if (f.open(QIODevice::ReadOnly)) {
            const QJsonDocument doc = QJsonDocument::fromJson(f.readAll());
            const QJsonArray crates = doc.isObject() ? doc.object().value(QStringLiteral("crates")).toArray() : doc.array();
            for (const QJsonValue& v : crates) {
                const QJsonObject obj = v.toObject();
                if (obj.value(QStringLiteral("name")).toString() == crateName) {
                    const QJsonArray tracks = obj.value(QStringLiteral("tracks")).toArray();
                    int count = 0;
                    for (const QJsonValue& tv : tracks) {
                        const QString path = tv.isString() ? tv.toString() : tv.toObject().value(QStringLiteral("path")).toString();
                        const QFileInfo fi(path);
                        const QString title = fi.completeBaseName();
                        bool allMatch = true;
                        for (const QString& tok : tokens) {
                            if (!title.contains(tok, Qt::CaseInsensitive) &&
                                    !fi.fileName().contains(tok, Qt::CaseInsensitive)) {
                                allMatch = false;
                                break;
                            }
                        }
                        if (!allMatch) {
                            continue;
                        }
                        arr.append(QJsonObject{
                                {QStringLiteral("id"), -1},
                                {QStringLiteral("title"), title},
                                {QStringLiteral("artist"), crateName},
                                {QStringLiteral("bpm"), 0.0},
                                {QStringLiteral("file_name"), fi.fileName()},
                                {QStringLiteral("file_size"), fi.exists() ? fi.size() : 0},
                                {QStringLiteral("path_b64"), QString::fromLatin1(path.toUtf8().toBase64(QByteArray::Base64UrlEncoding))},
                        });
                        if (++count >= 80) {
                            break;
                        }
                    }
                    break;
                }
            }
        }
        return arr;
    }

    QSqlDatabase db = openMasterReadOnlyDb();
    if (!db.isOpen()) {
        return arr;
    }

    QString sql = QStringLiteral(
            "SELECT l.id, l.title, l.artist, l.bpm, tl.filename, tl.filesize ");
    if (playlistId > 0) {
        sql += QStringLiteral(
                "FROM PlaylistTracks pt "
                "JOIN library l ON pt.track_id = l.id "
                "JOIN track_locations tl ON l.location = tl.id "
                "WHERE pt.playlist_id = :pid AND l.mixxx_deleted = 0 ");
    } else {
        sql += QStringLiteral(
                "FROM library l "
                "JOIN track_locations tl ON l.location = tl.id "
                "WHERE l.mixxx_deleted = 0 ");
    }
    for (int i = 0; i < tokens.size(); ++i) {
        sql += QStringLiteral("AND (l.title LIKE :tok%1 OR l.artist LIKE :tok%1 OR tl.filename LIKE :tok%1 OR l.genre LIKE :tok%1) ").arg(i);
    }
    sql += playlistId > 0
            ? QStringLiteral("ORDER BY pt.position ASC LIMIT 80")
            : QStringLiteral("ORDER BY l.title ASC LIMIT 80");

    QSqlQuery q(db);
    q.prepare(sql);
    if (playlistId > 0) {
        q.bindValue(QStringLiteral(":pid"), playlistId);
    }
    for (int i = 0; i < tokens.size(); ++i) {
        q.bindValue(QStringLiteral(":tok%1").arg(i), QStringLiteral("%%1%").arg(tokens[i]));
    }

    if (q.exec()) {
        while (q.next()) {
            arr.append(QJsonObject{
                    {QStringLiteral("id"), q.value(0).toInt()},
                    {QStringLiteral("title"), q.value(1).toString()},
                    {QStringLiteral("artist"), q.value(2).toString()},
                    {QStringLiteral("bpm"), q.value(3).toDouble()},
                    {QStringLiteral("file_name"), q.value(4).toString()},
                    {QStringLiteral("file_size"), q.value(5).toLongLong()},
            });
        }
    }
    return arr;
}

QString QmlDualDeckProxy::resolveTrackPathById(int trackId) const {
    QSqlDatabase db = openMasterReadOnlyDb();
    if (!db.isOpen()) {
        return {};
    }
    QSqlQuery q(db);
    q.prepare(QStringLiteral(
            "SELECT tl.location FROM library l "
            "JOIN track_locations tl ON l.location = tl.id "
            "WHERE l.id = :id LIMIT 1"));
    q.bindValue(QStringLiteral(":id"), trackId);
    if (q.exec() && q.next()) {
        return q.value(0).toString();
    }
    return {};
}

// --- Master HTTP File Server (port 9981) ---

void QmlDualDeckProxy::onHttpNewConnection() {
    while (m_pHttpServer && m_pHttpServer->hasPendingConnections()) {
        QTcpSocket* sock = m_pHttpServer->nextPendingConnection();
        m_httpClients.insert(sock, HttpTransfer{});
        connect(sock, &QTcpSocket::readyRead, this, &QmlDualDeckProxy::onHttpClientReadyRead);
        connect(sock, &QTcpSocket::bytesWritten, this, &QmlDualDeckProxy::onHttpClientBytesWritten);
        connect(sock, &QTcpSocket::disconnected, this, &QmlDualDeckProxy::onHttpClientDisconnected);
    }
}

void QmlDualDeckProxy::onHttpClientReadyRead() {
    auto* sock = qobject_cast<QTcpSocket*>(sender());
    if (!sock || !m_httpClients.contains(sock)) {
        return;
    }
    HttpTransfer& tx = m_httpClients[sock];
    if (tx.headersSent) {
        return;
    }
    tx.rxBuffer.append(sock->readAll());
    const int headerEnd = tx.rxBuffer.indexOf("\r\n\r\n");
    if (headerEnd < 0) {
        return;
    }

    const QByteArray firstLine = tx.rxBuffer.left(tx.rxBuffer.indexOf("\r\n"));
    const QList<QByteArray> parts = firstLine.split(' ');
    if (parts.size() < 2) {
        sock->write("HTTP/1.1 400 Bad Request\r\nConnection: close\r\n\r\n");
        sock->disconnectFromHost();
        return;
    }

    const QUrl url(QString::fromUtf8(parts[1]));
    const QUrlQuery uq(url);
    QString filePath;

    if (url.path() == QLatin1String("/track")) {
        const int id = uq.queryItemValue(QStringLiteral("id")).toInt();
        if (id > 0) {
            filePath = resolveTrackPathById(id);
        }
    } else if (url.path() == QLatin1String("/crate_track")) {
        const QByteArray b64 = uq.queryItemValue(QStringLiteral("path")).toLatin1();
        const QString decoded = QString::fromUtf8(QByteArray::fromBase64(b64, QByteArray::Base64UrlEncoding));
        if (isAudioFileExtension(decoded)) {
            filePath = decoded;
        }
    }

    if (filePath.isEmpty() || !QFile::exists(filePath)) {
        sock->write("HTTP/1.1 404 Not Found\r\nConnection: close\r\n\r\n");
        sock->disconnectFromHost();
        return;
    }

    auto* f = new QFile(filePath, this);
    if (!f->open(QIODevice::ReadOnly)) {
        delete f;
        sock->write("HTTP/1.1 500 Internal Server Error\r\nConnection: close\r\n\r\n");
        sock->disconnectFromHost();
        return;
    }

    tx.file = f;
    tx.headersSent = true;
    const QByteArray respHeaders =
            "HTTP/1.1 200 OK\r\n"
            "Content-Type: application/octet-stream\r\n"
            "Content-Length: " + QByteArray::number(f->size()) + "\r\n"
            "Connection: close\r\n\r\n";
    sock->write(respHeaders);

    const QByteArray chunk = f->read(kHttpChunkSize);
    if (!chunk.isEmpty()) {
        sock->write(chunk);
    } else {
        sock->disconnectFromHost();
    }
}

void QmlDualDeckProxy::onHttpClientBytesWritten([[maybe_unused]] qint64 bytes) {
    auto* sock = qobject_cast<QTcpSocket*>(sender());
    if (!sock || !m_httpClients.contains(sock)) {
        return;
    }
    HttpTransfer& tx = m_httpClients[sock];
    if (!tx.file || sock->bytesToWrite() > kHttpChunkSize * 2) {
        return;
    }
    if (tx.file->atEnd()) {
        tx.file->close();
        delete tx.file;
        tx.file = nullptr;
        sock->disconnectFromHost();
        return;
    }
    const QByteArray chunk = tx.file->read(kHttpChunkSize);
    if (!chunk.isEmpty()) {
        sock->write(chunk);
    }
}

void QmlDualDeckProxy::onHttpClientDisconnected() {
    auto* sock = qobject_cast<QTcpSocket*>(sender());
    if (!sock) {
        return;
    }
    if (m_httpClients.contains(sock)) {
        HttpTransfer tx = m_httpClients.take(sock);
        if (tx.file) {
            tx.file->close();
            delete tx.file;
        }
    }
    sock->deleteLater();
}

// --- Slave Browser & HTTP Extraction ---

void QmlDualDeckProxy::requestMasterPlaylists() {
    if (!isSlave() || !m_pSlaveSocket || !m_slaveWsHandshaked) {
        return;
    }
    QJsonObject req{{QStringLiteral("type"), QStringLiteral("browser_playlists")}};
    m_pSlaveSocket->write(encodeWsTextFrame(QJsonDocument(req).toJson(QJsonDocument::Compact)));
}

void QmlDualDeckProxy::searchMasterLibrary(const QString& query, int playlistId, const QString& crateName) {
    if (!isSlave() || !m_pSlaveSocket || !m_slaveWsHandshaked) {
        return;
    }
    QJsonObject req{
            {QStringLiteral("type"), QStringLiteral("browser_query")},
            {QStringLiteral("query"), query},
            {QStringLiteral("playlist_id"), playlistId},
            {QStringLiteral("crate_name"), crateName},
    };
    m_pSlaveSocket->write(encodeWsTextFrame(QJsonDocument(req).toJson(QJsonDocument::Compact)));
}

void QmlDualDeckProxy::loadTrackOnMaster(const QVariantMap& trackItem, int targetDeck) {
    if (!isSlave() || !m_pSlaveSocket || !m_slaveWsHandshaked) {
        setStatus(tr("Connect to Master first"));
        return;
    }
    const int deck = qBound(1, targetDeck, 4);
    const int id = trackItem.value(QStringLiteral("id"), -1).toInt();
    const QString pathB64 = trackItem.value(QStringLiteral("path_b64")).toString();
    const QString fileName = trackItem.value(QStringLiteral("file_name")).toString();
    QJsonObject req{
            {QStringLiteral("type"), QStringLiteral("load_track")},
            {QStringLiteral("deck"), deck},
            {QStringLiteral("id"), id},
            {QStringLiteral("path_b64"), pathB64},
            {QStringLiteral("file_name"), fileName},
    };
    m_pSlaveSocket->write(encodeWsTextFrame(QJsonDocument(req).toJson(QJsonDocument::Compact)));
    setStatus(tr("Sent load to Master Deck %1: %2").arg(deck).arg(fileName));
}

void QmlDualDeckProxy::extractAndLoadTrack(const QVariantMap& trackItem, int targetDeck) {
    if (!isSlave()) {
        return;
    }
    if (m_downloading) {
        for (int i = m_pendingExtractions.size() - 1; i >= 0; --i) {
            if (m_pendingExtractions[i].targetDeck == targetDeck) {
                m_pendingExtractions.removeAt(i);
            }
        }
        m_pendingExtractions.append(PendingExtraction{trackItem, targetDeck});
        return;
    }
    const int id = trackItem.value(QStringLiteral("id"), -1).toInt();
    const QString pathB64 = trackItem.value(QStringLiteral("path_b64")).toString();
    QString fileName = trackItem.value(QStringLiteral("file_name")).toString();
    if (fileName.isEmpty()) {
        fileName = QStringLiteral("track_%1.mp3").arg(id > 0 ? id : 0);
    }
    fileName.replace(QLatin1Char('/'), QLatin1Char('_'));
    fileName.replace(QLatin1Char('\\'), QLatin1Char('_'));

    const qint64 expectedSize = trackItem.value(QStringLiteral("file_size")).toLongLong();
    const QString destPath = cacheDirectory() + QLatin1Char('/') + fileName;

    // Instant load if already cached with matching size
    if (QFile::exists(destPath)) {
        const QFileInfo fi(destPath);
        if (expectedSize <= 0 || fi.size() == expectedSize) {
            setStatus(tr("Cached: %1 -> Deck %2").arg(fileName).arg(targetDeck));
            emit trackReadyForLocalDeck(QUrl::fromLocalFile(destPath).toString(), targetDeck);
            return;
        }
    }

    if (m_pDownloadSocket) {
        m_pDownloadSocket->abort();
        m_pDownloadSocket->deleteLater();
        m_pDownloadSocket = nullptr;
    }
    if (m_pDownloadFile) {
        m_pDownloadFile->close();
        delete m_pDownloadFile;
        m_pDownloadFile = nullptr;
    }

    m_downloadDestPath = destPath;
    m_downloadTargetDeck = qBound(1, targetDeck, 4);
    m_downloadHeadersParsed = false;
    m_downloadRxBuffer.clear();
    m_downloadTotalBytes = expectedSize;
    m_downloadReceivedBytes = 0;

    m_pDownloadFile = new QFile(destPath + QStringLiteral(".part"), this);
    if (!m_pDownloadFile->open(QIODevice::WriteOnly | QIODevice::Truncate)) {
        delete m_pDownloadFile;
        m_pDownloadFile = nullptr;
        setStatus(tr("Cannot write cache file: %1").arg(fileName));
        return;
    }

    m_downloading = true;
    m_downloadProgress = 0.0;
    m_downloadFileName = fileName;
    emit downloadStateChanged();

    const QString endpoint = (id > 0)
            ? QStringLiteral("/track?id=%1").arg(id)
            : QStringLiteral("/crate_track?path=%1").arg(pathB64);

    m_pDownloadSocket = new QTcpSocket(this);
    connect(m_pDownloadSocket, &QTcpSocket::connected, this, [this, endpoint]() {
        const QByteArray req =
                "GET " + endpoint.toUtf8() + " HTTP/1.1\r\n"
                "Host: " + m_masterHost.toUtf8() + ":" + QByteArray::number(kDualDeckHttpPort) + "\r\n"
                "Connection: close\r\n\r\n";
        m_pDownloadSocket->write(req);
    });
    connect(m_pDownloadSocket, &QTcpSocket::readyRead, this, &QmlDualDeckProxy::onDownloadReadyRead);
    connect(m_pDownloadSocket, &QTcpSocket::disconnected, this, &QmlDualDeckProxy::onDownloadDisconnected);
    m_pDownloadSocket->connectToHost(m_masterHost, kDualDeckHttpPort);
    setStatus(tr("Extracting %1...").arg(fileName));
}

void QmlDualDeckProxy::onDownloadReadyRead() {
    if (!m_pDownloadSocket || !m_pDownloadFile) {
        return;
    }
    if (!m_downloadHeadersParsed) {
        m_downloadRxBuffer.append(m_pDownloadSocket->readAll());
        const int headerEnd = m_downloadRxBuffer.indexOf("\r\n\r\n");
        if (headerEnd < 0) {
            return;
        }
        const QByteArray headers = m_downloadRxBuffer.left(headerEnd);
        m_downloadRxBuffer.remove(0, headerEnd + 4);
        m_downloadHeadersParsed = true;

        if (!headers.startsWith("HTTP/1.1 200") && !headers.startsWith("HTTP/1.0 200")) {
            setStatus(tr("Master returned error for %1").arg(m_downloadFileName));
            m_pDownloadSocket->abort();
            return;
        }
        for (const QByteArray& line : headers.split('\n')) {
            if (line.toLower().startsWith("content-length:")) {
                const qint64 len = line.mid(15).trimmed().toLongLong();
                if (len > 0) {
                    m_downloadTotalBytes = len;
                }
            }
        }
        if (!m_downloadRxBuffer.isEmpty()) {
            m_pDownloadFile->write(m_downloadRxBuffer);
            m_downloadReceivedBytes += m_downloadRxBuffer.size();
            m_downloadRxBuffer.clear();
        }
    } else {
        const QByteArray data = m_pDownloadSocket->readAll();
        if (!data.isEmpty()) {
            m_pDownloadFile->write(data);
            m_downloadReceivedBytes += data.size();
        }
    }

    if (m_downloadTotalBytes > 0) {
        m_downloadProgress = qBound(0.0, static_cast<double>(m_downloadReceivedBytes) / m_downloadTotalBytes, 1.0);
        emit downloadStateChanged();
    }
}

void QmlDualDeckProxy::onDownloadDisconnected() {
    const bool ok = m_pDownloadFile && m_downloadHeadersParsed && m_downloadReceivedBytes > 0 &&
            (m_downloadTotalBytes <= 0 || m_downloadReceivedBytes >= m_downloadTotalBytes);

    if (m_pDownloadFile) {
        const QString partPath = m_pDownloadFile->fileName();
        m_pDownloadFile->close();
        delete m_pDownloadFile;
        m_pDownloadFile = nullptr;
        if (ok) {
            if (QFile::exists(m_downloadDestPath)) {
                QFile::remove(m_downloadDestPath);
            }
            QFile::rename(partPath, m_downloadDestPath);
        } else {
            QFile::remove(partPath);
        }
    }

    if (m_pDownloadSocket) {
        m_pDownloadSocket->deleteLater();
        m_pDownloadSocket = nullptr;
    }

    m_downloading = false;
    m_downloadProgress = ok ? 1.0 : 0.0;
    emit downloadStateChanged();

    if (ok) {
        setStatus(tr("Extracted: %1 -> Deck %2").arg(m_downloadFileName).arg(m_downloadTargetDeck));
        emit trackReadyForLocalDeck(QUrl::fromLocalFile(m_downloadDestPath).toString(), m_downloadTargetDeck);
    } else {
        setStatus(tr("Extraction failed: %1").arg(m_downloadFileName));
    }

    if (!m_pendingExtractions.isEmpty()) {
        const PendingExtraction next = m_pendingExtractions.takeFirst();
        extractAndLoadTrack(next.item, next.targetDeck);
    }
}

void QmlDualDeckProxy::onBroadcastTick() {
    if (!isMaster() || m_clients.isEmpty()) {
        return;
    }
    const QString masterGroup = QStringLiteral("[Channel1]");
    const double masterBeatDist = ControlObject::get(ConfigKey(masterGroup, QStringLiteral("beat_distance")));
    const double masterBpm = ControlObject::get(ConfigKey(masterGroup, QStringLiteral("bpm")));
    const bool masterScratch = ControlObject::get(ConfigKey(masterGroup, QStringLiteral("scratch2_enable"))) > 0.0 ||
            ControlObject::get(ConfigKey(masterGroup, QStringLiteral("scratch_position_enable"))) > 0.0;
    const bool masterPlaying = ControlObject::get(ConfigKey(masterGroup, QStringLiteral("play"))) > 0.0 && !masterScratch;
    const double masterNormPos = ControlObject::get(ConfigKey(masterGroup, QStringLiteral("playposition")));
    const double masterPregain = ControlObject::get(ConfigKey(masterGroup, QStringLiteral("pregain")));
    QString masterPathB64;
    QString masterFileName;
    qint64 masterFileSize = 0;
    if (TrackPointer pMasterTrack = PlayerInfo::instance().getTrackInfo(masterGroup)) {
        const QString loc = pMasterTrack->getLocation();
        masterPathB64 = QString::fromUtf8(loc.toUtf8().toBase64(QByteArray::Base64UrlEncoding));
        const QFileInfo fi(loc);
        masterFileName = fi.fileName();
        masterFileSize = fi.size();
    }
    QJsonArray occupiedArr;
    for (auto it2 = m_clients.constBegin(); it2 != m_clients.constEnd(); ++it2) {
        if (it2->wsHandshaked) {
            occupiedArr.append(it2->deck);
        }
    }
    QJsonArray deckMapArr;
    const QVariantList localMap = deckMap();
    for (const QVariant& v : localMap) {
        deckMapArr.append(QJsonObject::fromVariantMap(v.toMap()));
    }
    const QByteArray mapBytes = QJsonDocument(deckMapArr).toJson(QJsonDocument::Compact);
    if (mapBytes != m_lastDeckMapDigest) {
        m_lastDeckMapDigest = mapBytes;
        emit telemetryChanged();
    }

    const auto readCueLoopState = [](const QString& grp) -> QJsonObject {
        TrackPointer pCueTrack = PlayerInfo::instance().getTrackInfo(grp);
        QJsonArray cues;
        for (int hc = 1; hc <= 8; ++hc) {
            const double status = ControlObject::get(ConfigKey(grp, QStringLiteral("hotcue_%1_status").arg(hc)));
            const double pos = ControlObject::get(ConfigKey(grp, QStringLiteral("hotcue_%1_position").arg(hc)));
            const double col = ControlObject::get(ConfigKey(grp, QStringLiteral("hotcue_%1_color").arg(hc)));
            QString label;
            if (pCueTrack) {
                if (CuePointer pCue = pCueTrack->findHotcueByIndex(hc - 1)) {
                    label = pCue->getLabel();
                }
            }
            cues.append(QJsonObject{
                    {QStringLiteral("n"), hc},
                    {QStringLiteral("s"), status > 0.0 ? 1 : 0},
                    {QStringLiteral("p"), pos},
                    {QStringLiteral("c"), col},
                    {QStringLiteral("l"), label},
            });
        }
        return QJsonObject{
                {QStringLiteral("loop_on"), ControlObject::get(ConfigKey(grp, QStringLiteral("loop_enabled"))) > 0.0},
                {QStringLiteral("loop_start"), ControlObject::get(ConfigKey(grp, QStringLiteral("loop_start_position")))},
                {QStringLiteral("loop_end"), ControlObject::get(ConfigKey(grp, QStringLiteral("loop_end_position")))},
                {QStringLiteral("cues"), cues},
        };
    };

    for (auto it = m_clients.constBegin(); it != m_clients.constEnd(); ++it) {
        if (!it->wsHandshaked) {
            continue;
        }
        const int d = it->deck;
        const QString group = QStringLiteral("[Channel%1]").arg(d);
        const double duration = ControlObject::get(ConfigKey(group, QStringLiteral("duration")));
        const double normPos = ControlObject::get(ConfigKey(group, QStringLiteral("playposition")));
        const bool slaveScratch = ControlObject::get(ConfigKey(group, QStringLiteral("scratch2_enable"))) > 0.0 ||
                ControlObject::get(ConfigKey(group, QStringLiteral("scratch_position_enable"))) > 0.0;
        const bool slavePlay = ControlObject::get(ConfigKey(group, QStringLiteral("play"))) > 0.0 && !slaveScratch;
        QString title;
        QString artist;
        QString trackPathB64;
        QString fileName;
        qint64 fileSize = 0;
        if (TrackPointer pTrack = PlayerInfo::instance().getTrackInfo(group)) {
            title = pTrack->getTitle();
            artist = pTrack->getArtist();
            const QString loc = pTrack->getLocation();
            trackPathB64 = QString::fromUtf8(loc.toUtf8().toBase64(QByteArray::Base64UrlEncoding));
            const QFileInfo fi(loc);
            fileName = fi.fileName();
            fileSize = fi.size();
        }
        QJsonObject state{
                {QStringLiteral("type"), QStringLiteral("deck_state")},
                {QStringLiteral("deck"), d},
                {QStringLiteral("playing"), slavePlay},
                {QStringLiteral("scratch"), slaveScratch},
                {QStringLiteral("pregain"), ControlObject::get(ConfigKey(group, QStringLiteral("pregain")))},
                {QStringLiteral("bpm"), ControlObject::get(ConfigKey(group, QStringLiteral("bpm")))},
                {QStringLiteral("title"), title},
                {QStringLiteral("artist"), artist},
                {QStringLiteral("duration_ms"), duration * 1000.0},
                {QStringLiteral("position_ms"), normPos * duration * 1000.0},
                {QStringLiteral("playposition"), normPos},
                {QStringLiteral("pitch"), ControlObject::get(ConfigKey(group, QStringLiteral("rate")))},
                {QStringLiteral("beat_distance"), ControlObject::get(ConfigKey(group, QStringLiteral("beat_distance")))},
                {QStringLiteral("quantize"), ControlObject::get(ConfigKey(group, QStringLiteral("quantize"))) > 0.0},
                {QStringLiteral("cue_loop"), readCueLoopState(group)},
                {QStringLiteral("track_path_b64"), trackPathB64},
                {QStringLiteral("file_name"), fileName},
                {QStringLiteral("file_size"), fileSize},
                {QStringLiteral("master_beat_distance"), masterBeatDist},
                {QStringLiteral("master_bpm"), masterBpm},
                {QStringLiteral("master_pitch"), ControlObject::get(ConfigKey(masterGroup, QStringLiteral("rate")))},
                {QStringLiteral("master_playing"), masterPlaying},
                {QStringLiteral("master_scratch"), masterScratch},
                {QStringLiteral("master_quantize"), ControlObject::get(ConfigKey(masterGroup, QStringLiteral("quantize"))) > 0.0},
                {QStringLiteral("master_pregain"), masterPregain},
                {QStringLiteral("master_playposition"), masterNormPos},
                {QStringLiteral("master_cue_loop"), readCueLoopState(masterGroup)},
                {QStringLiteral("master_track_path_b64"), masterPathB64},
                {QStringLiteral("master_file_name"), masterFileName},
                {QStringLiteral("master_file_size"), masterFileSize},
                {QStringLiteral("occupied_decks"), occupiedArr},
                {QStringLiteral("deck_map"), deckMapArr},
        };
        it.key()->write(encodeWsTextFrame(QJsonDocument(state).toJson(QJsonDocument::Compact)));
    }
}

void QmlDualDeckProxy::onSlaveReadyRead() {
    if (!m_pSlaveSocket) {
        return;
    }
    m_slaveRxBuffer.append(m_pSlaveSocket->readAll());
    if (!m_slaveWsHandshaked) {
        const int idx = m_slaveRxBuffer.indexOf("\r\n\r\n");
        if (idx < 0) {
            return;
        }
        const QByteArray respHeaders = m_slaveRxBuffer.left(idx);
        m_slaveRxBuffer.remove(0, idx + 4);
        if (!respHeaders.contains("101")) {
            m_connectTimeoutTimer.stop();
            setStatus(tr("WebSocket handshake rejected by %1").arg(m_masterHost));
            m_pSlaveSocket->abort();
            return;
        }
        m_connectTimeoutTimer.stop();
        m_slaveWsHandshaked = true;
        m_connected = true;
        QJsonObject reg{
                {QStringLiteral("type"), QStringLiteral("register")},
                {QStringLiteral("device_id"), QStringLiteral("android-slave")},
                {QStringLiteral("alias"), m_deviceAlias},
                {QStringLiteral("deck"), m_assignedDeck},
                {QStringLiteral("remember_assignment"), true},
        };
        m_pSlaveSocket->write(encodeWsTextFrame(QJsonDocument(reg).toJson(QJsonDocument::Compact)));
        setStatus(tr("Connected to Master as Deck %1").arg(m_assignedDeck));
        emit stateChanged();
        pingMaster();
        requestMasterPlaylists();
    }

    for (const QByteArray& msg : decodeWsFrames(m_slaveRxBuffer)) {
        const QJsonDocument doc = QJsonDocument::fromJson(msg);
        if (doc.isObject()) {
            handleMasterJson(doc.object());
        }
    }
}

void QmlDualDeckProxy::onSlaveDisconnected() {
    m_connected = false;
    m_slaveWsHandshaked = false;
    setStatus(tr("Disconnected from Master"));
    emit stateChanged();
}

void QmlDualDeckProxy::handleMasterJson(const QJsonObject& obj) {
    const QString type = obj.value(QStringLiteral("type")).toString();
    if (type == QLatin1String("pong")) {
        const qint64 ts = obj.value(QStringLiteral("ts")).toInteger();
        if (ts > 0) {
            m_latencyMs = static_cast<int>(qMax<qint64>(0, QDateTime::currentMSecsSinceEpoch() - ts));
            emit telemetryChanged();
        }
        return;
    }
    if (type == QLatin1String("assign_deck")) {
        const int newDeck = qBound(2, obj.value(QStringLiteral("deck")).toInt(2), 4);
        if (newDeck != m_assignedDeck) {
            m_lastSyncedSlaveTrackB64.clear();
            setAssignedDeck(newDeck);
            setStatus(tr("Deck reasignado por el Maestro: D%1").arg(newDeck));
        }
        return;
    }
    if (type == QLatin1String("kick")) {
        stopDualDeck();
        setStatus(tr("Desconectado por el Maestro"));
        return;
    }
    if (type == QLatin1String("deck_state")) {
        m_slavePlaying = obj.value(QStringLiteral("playing")).toBool();
        m_slaveBpm = obj.value(QStringLiteral("bpm")).toDouble();
        m_slaveTitle = obj.value(QStringLiteral("title")).toString();
        m_slaveArtist = obj.value(QStringLiteral("artist")).toString();
        m_slavePositionMs = obj.value(QStringLiteral("position_ms")).toDouble();
        m_slaveDurationMs = obj.value(QStringLiteral("duration_ms")).toDouble();
        m_slavePitch = obj.value(QStringLiteral("pitch")).toDouble();
        m_slaveBeatDistance = obj.value(QStringLiteral("beat_distance")).toDouble();
        m_masterBeatDistance = obj.value(QStringLiteral("master_beat_distance")).toDouble();
        m_masterBpm = obj.value(QStringLiteral("master_bpm")).toDouble();
        m_masterPlaying = obj.value(QStringLiteral("master_playing")).toBool();
        m_occupiedDecks = obj.value(QStringLiteral("occupied_decks")).toArray().toVariantList();
        m_remoteDeckMap = obj.value(QStringLiteral("deck_map")).toArray().toVariantList();

        // Keep local slave visual decks muted, 1:1 on jogwheel scratch, and 60fps smooth on play
        const auto syncVisualDeck = [](const QString& group,
                                            bool remotePlaying,
                                            bool remoteScratch,
                                            double remoteRate,
                                            double remotePos,
                                            double remotePregain,
                                            const QJsonObject& cueLoop) {
            if (ControlObject::get(ConfigKey(group, QStringLiteral("track_loaded"))) <= 0.0) {
                return;
            }
            ControlObject::set(ConfigKey(group, QStringLiteral("volume")), 0.0);
            ControlObject::set(ConfigKey(group, QStringLiteral("pfl")), 0.0);
            ControlObject::set(ConfigKey(group, QStringLiteral("rate")), remoteRate);
            ControlObject::set(ConfigKey(group, QStringLiteral("pregain")), remotePregain);

            const bool shouldPlay = remotePlaying && !remoteScratch;
            const bool localPlaying = ControlObject::get(ConfigKey(group, QStringLiteral("play"))) > 0.0;
            if (localPlaying != shouldPlay) {
                ControlObject::set(ConfigKey(group, QStringLiteral("play")), shouldPlay ? 1.0 : 0.0);
            }
            const double localPos = ControlObject::get(ConfigKey(group, QStringLiteral("playposition")));
            const double diff = std::abs(localPos - remotePos);
            if (remoteScratch) {
                if (diff > 0.0001) {
                    ControlObject::set(ConfigKey(group, QStringLiteral("playposition")), remotePos);
                }
            } else if (!remotePlaying) {
                if (diff > 0.001) {
                    ControlObject::set(ConfigKey(group, QStringLiteral("playposition")), remotePos);
                }
            } else if (diff > 0.004) {
                ControlObject::set(ConfigKey(group, QStringLiteral("playposition")), remotePos);
            }

            if (!cueLoop.isEmpty()) {
                const double rLoopStart = cueLoop.value(QStringLiteral("loop_start")).toDouble(-1.0);
                const double rLoopEnd = cueLoop.value(QStringLiteral("loop_end")).toDouble(-1.0);
                const bool rLoopOn = cueLoop.value(QStringLiteral("loop_on")).toBool(false);
                if (std::abs(ControlObject::get(ConfigKey(group, QStringLiteral("loop_start_position"))) - rLoopStart) > 0.5) {
                    ControlObject::set(ConfigKey(group, QStringLiteral("loop_start_position")), rLoopStart);
                }
                if (std::abs(ControlObject::get(ConfigKey(group, QStringLiteral("loop_end_position"))) - rLoopEnd) > 0.5) {
                    ControlObject::set(ConfigKey(group, QStringLiteral("loop_end_position")), rLoopEnd);
                }
                const bool lLoopOn = ControlObject::get(ConfigKey(group, QStringLiteral("loop_enabled"))) > 0.0;
                if (lLoopOn != rLoopOn) {
                    ControlObject::set(ConfigKey(group, QStringLiteral("reloop_toggle")), 1.0);
                }

                TrackPointer pLocalTrack = PlayerInfo::instance().getTrackInfo(group);
                const QJsonArray cues = cueLoop.value(QStringLiteral("cues")).toArray();
                for (const QJsonValue& cv : cues) {
                    const QJsonObject cObj = cv.toObject();
                    const int hc = cObj.value(QStringLiteral("n")).toInt();
                    const int status = cObj.value(QStringLiteral("s")).toInt();
                    const double pos = cObj.value(QStringLiteral("p")).toDouble(-1.0);
                    const double col = cObj.value(QStringLiteral("c")).toDouble(-1.0);
                    const QString label = cObj.value(QStringLiteral("l")).toString();
                    if (hc < 1 || hc > 8) {
                        continue;
                    }
                    const int idx = hc - 1;
                    if (pLocalTrack) {
                        CuePointer pCue = pLocalTrack->findHotcueByIndex(idx);
                        if (status == 0) {
                            if (pCue) {
                                pLocalTrack->removeCue(pCue);
                            }
                        } else if (pos >= 0.0) {
                            const mixxx::RgbColor cueColor = col >= 0.0
                                    ? mixxx::RgbColor(static_cast<mixxx::RgbColor::code_t>(col))
                                    : mixxx::PredefinedColorPalettes::kDefaultCueColor;
                            const auto framePos = mixxx::audio::FramePos::fromEngineSamplePosMaybeInvalid(pos);
                            if (!pCue) {
                                pCue = pLocalTrack->createAndAddCue(
                                        mixxx::CueType::HotCue,
                                        idx,
                                        framePos,
                                        mixxx::audio::kInvalidFramePos,
                                        cueColor);
                                if (pCue && !label.isEmpty()) {
                                    pCue->setLabel(label);
                                }
                            } else {
                                if (!pCue->getPosition().isValid() ||
                                        std::abs(pCue->getPosition().toEngineSamplePos() - pos) > 0.5) {
                                    pCue->setStartPosition(framePos);
                                }
                                if (col >= 0.0 && pCue->getColor() != cueColor) {
                                    pCue->setColor(cueColor);
                                }
                                if (pCue->getLabel() != label) {
                                    pCue->setLabel(label);
                                }
                            }
                        }
                    } else {
                        const double localPosHc = ControlObject::get(ConfigKey(group, QStringLiteral("hotcue_%1_position").arg(hc)));
                        const double localStatusHc = ControlObject::get(ConfigKey(group, QStringLiteral("hotcue_%1_status").arg(hc)));
                        if (status == 0 && localStatusHc > 0.0) {
                            ControlObject::set(ConfigKey(group, QStringLiteral("hotcue_%1_clear").arg(hc)), 1.0);
                        } else if (status > 0 && std::abs(localPosHc - pos) > 0.5) {
                            ControlObject::set(ConfigKey(group, QStringLiteral("hotcue_%1_position").arg(hc)), pos);
                            if (col >= 0.0) {
                                ControlObject::set(ConfigKey(group, QStringLiteral("hotcue_%1_color").arg(hc)), col);
                            }
                        }
                    }
                }
            }
        };
        const QString slaveGroup = QStringLiteral("[Channel%1]").arg(m_assignedDeck);
        const double slaveQuant = obj.value(QStringLiteral("quantize")).toBool(false) ? 1.0 : 0.0;
        if (ControlObject::get(ConfigKey(slaveGroup, QStringLiteral("quantize"))) != slaveQuant) {
            ControlObject::set(ConfigKey(slaveGroup, QStringLiteral("quantize")), slaveQuant);
        }
        syncVisualDeck(
                slaveGroup,
                m_slavePlaying,
                obj.value(QStringLiteral("scratch")).toBool(),
                m_slavePitch,
                obj.value(QStringLiteral("playposition")).toDouble(),
                obj.value(QStringLiteral("pregain")).toDouble(1.0),
                obj.value(QStringLiteral("cue_loop")).toObject());

        const QString masterGroup = QStringLiteral("[Channel1]");
        if (m_assignedDeck != 1) {
            const double masterQuant = obj.value(QStringLiteral("master_quantize")).toBool(false) ? 1.0 : 0.0;
            if (ControlObject::get(ConfigKey(masterGroup, QStringLiteral("quantize"))) != masterQuant) {
                ControlObject::set(ConfigKey(masterGroup, QStringLiteral("quantize")), masterQuant);
            }
            syncVisualDeck(
                    masterGroup,
                    m_masterPlaying,
                    obj.value(QStringLiteral("master_scratch")).toBool(),
                    obj.value(QStringLiteral("master_pitch")).toDouble(),
                    obj.value(QStringLiteral("master_playposition")).toDouble(),
                    obj.value(QStringLiteral("master_pregain")).toDouble(1.0),
                    obj.value(QStringLiteral("master_cue_loop")).toObject());
        }

        // Auto-extract remote tracks onto Slave local decks (queued cleanly if busy)
        const QString trackB64 = obj.value(QStringLiteral("track_path_b64")).toString();
        const QString masterB64 = obj.value(QStringLiteral("master_track_path_b64")).toString();
        if (!trackB64.isEmpty() && trackB64 != m_lastSyncedSlaveTrackB64) {
            m_lastSyncedSlaveTrackB64 = trackB64;
            QVariantMap item;
            item[QStringLiteral("path_b64")] = trackB64;
            item[QStringLiteral("file_name")] = obj.value(QStringLiteral("file_name")).toString();
            item[QStringLiteral("file_size")] = obj.value(QStringLiteral("file_size")).toInteger();
            extractAndLoadTrack(item, m_assignedDeck);
        }
        if (m_assignedDeck != 1 && !masterB64.isEmpty() && masterB64 != m_lastSyncedMasterTrackB64) {
            m_lastSyncedMasterTrackB64 = masterB64;
            QVariantMap item;
            item[QStringLiteral("path_b64")] = masterB64;
            item[QStringLiteral("file_name")] = obj.value(QStringLiteral("master_file_name")).toString();
            item[QStringLiteral("file_size")] = obj.value(QStringLiteral("master_file_size")).toInteger();
            extractAndLoadTrack(item, 1);
        }

        emit telemetryChanged();
    } else if (type == QLatin1String("browser_playlists_result")) {
        m_masterPlaylists = obj.value(QStringLiteral("playlists")).toArray().toVariantList();
        emit browserUpdated();
    } else if (type == QLatin1String("browser_results")) {
        m_masterSearchResults = obj.value(QStringLiteral("items")).toArray().toVariantList();
        emit browserUpdated();
    } else if (type == QLatin1String("slipmat_sync_push")) {
        const int added = applySlipmatSyncPayload(obj);
        setStatus(tr("Slipmats sincronizados (%1 nuevos)").arg(added));
        emit slipmatsSynced();
    }
}

QJsonObject QmlDualDeckProxy::buildSlipmatSyncPayload() const {
    QJsonObject payload;
    payload[QStringLiteral("type")] = QStringLiteral("slipmat_sync_push");

    const QString baseDir = QStandardPaths::writableLocation(QStandardPaths::AppDataLocation);
    if (baseDir.isEmpty()) {
        return payload;
    }
    const QString statePath = QDir(baseDir).filePath(QStringLiteral("slipmat_state.json"));
    QFile sf(statePath);
    if (sf.open(QIODevice::ReadOnly)) {
        const QJsonDocument doc = QJsonDocument::fromJson(sf.readAll());
        if (doc.isObject()) {
            payload[QStringLiteral("state")] = doc.object();
        }
    }

    QJsonArray filesArr;
    const QString customDir = QDir(baseDir).filePath(QStringLiteral("custom_slipmats"));
    QDir dir(customDir);
    if (dir.exists()) {
        const QFileInfoList entries = dir.entryInfoList(QDir::Files | QDir::Readable);
        for (const QFileInfo& fi : entries) {
            if (fi.size() <= 0 || fi.size() > 8 * 1024 * 1024) {
                continue;
            }
            QFile f(fi.absoluteFilePath());
            if (f.open(QIODevice::ReadOnly)) {
                QJsonObject fo;
                fo[QStringLiteral("name")] = fi.fileName();
                fo[QStringLiteral("b64")] = QString::fromLatin1(f.readAll().toBase64());
                filesArr.append(fo);
            }
        }
    }
    payload[QStringLiteral("files")] = filesArr;
    return payload;
}

int QmlDualDeckProxy::applySlipmatSyncPayload(const QJsonObject& obj) {
    const QString baseDir = QStandardPaths::writableLocation(QStandardPaths::AppDataLocation);
    if (baseDir.isEmpty()) {
        return 0;
    }
    const QString customDir = QDir(baseDir).filePath(QStringLiteral("custom_slipmats"));
    QDir().mkpath(customDir);

    int addedFiles = 0;
    const QJsonArray filesArr = obj.value(QStringLiteral("files")).toArray();
    for (const QJsonValue& fv : filesArr) {
        const QJsonObject fo = fv.toObject();
        const QString rawName = QFileInfo(fo.value(QStringLiteral("name")).toString()).fileName();
        const QString b64 = fo.value(QStringLiteral("b64")).toString();
        if (rawName.isEmpty() || b64.isEmpty()) {
            continue;
        }
        const QString destPath = QDir(customDir).filePath(rawName);
        if (QFile::exists(destPath)) {
            continue;
        }
        const QByteArray bytes = QByteArray::fromBase64(b64.toLatin1());
        if (bytes.isEmpty()) {
            continue;
        }
        QSaveFile out(destPath);
        if (out.open(QIODevice::WriteOnly | QIODevice::Truncate)) {
            out.write(bytes);
            if (out.commit()) {
                addedFiles++;
            }
        }
    }

    const QJsonObject incomingState = obj.value(QStringLiteral("state")).toObject();
    if (!incomingState.isEmpty()) {
        const QString statePath = QDir(baseDir).filePath(QStringLiteral("slipmat_state.json"));
        QJsonObject mergedState = incomingState;

        // Normalize customSlipmats URLs to point to this device's custom_slipmats dir
        QJsonArray mergedCustoms;
        QSet<QString> seenIds;
        const QJsonArray incCustoms = incomingState.value(QStringLiteral("customSlipmats")).toArray();
        for (const QJsonValue& cv : incCustoms) {
            QJsonObject co = cv.toObject();
            const QString id = co.value(QStringLiteral("id")).toString();
            const QString oldUrl = co.value(QStringLiteral("url")).toString();
            const QString fn = QFileInfo(QUrl(oldUrl).isLocalFile() ? QUrl(oldUrl).toLocalFile() : oldUrl).fileName();
            if (!fn.isEmpty()) {
                const QString localDest = QDir(customDir).filePath(fn);
                if (QFile::exists(localDest)) {
                    co[QStringLiteral("url")] = QUrl::fromLocalFile(localDest).toString();
                }
            }
            if (!id.isEmpty() && !seenIds.contains(id)) {
                seenIds.insert(id);
                mergedCustoms.append(co);
            }
        }

        // Preserve any local custom slipmats that the sender didn't have
        QFile existingFile(statePath);
        if (existingFile.open(QIODevice::ReadOnly)) {
            const QJsonDocument exDoc = QJsonDocument::fromJson(existingFile.readAll());
            if (exDoc.isObject()) {
                const QJsonArray exCustoms = exDoc.object().value(QStringLiteral("customSlipmats")).toArray();
                for (const QJsonValue& cv : exCustoms) {
                    const QJsonObject co = cv.toObject();
                    const QString id = co.value(QStringLiteral("id")).toString();
                    if (!id.isEmpty() && !seenIds.contains(id)) {
                        seenIds.insert(id);
                        mergedCustoms.append(co);
                    }
                }
            }
        }
        mergedState[QStringLiteral("customSlipmats")] = mergedCustoms;

        // Rewrite active/default URLs if they point to a custom_slipmats file
        const QStringList urlKeys = {
                QStringLiteral("activeSlipmatUrl"),
                QStringLiteral("activeSlipmatUrlDeck1"),
                QStringLiteral("activeSlipmatUrlDeck2"),
                QStringLiteral("defaultSlipmatUrl"),
                QStringLiteral("defaultSlipmatUrlDeck1"),
                QStringLiteral("defaultSlipmatUrlDeck2")};
        for (const QString& key : urlKeys) {
            const QString u = mergedState.value(key).toString();
            if (u.contains(QLatin1String("custom_slipmats/"))) {
                const QString fn = QFileInfo(QUrl(u).isLocalFile() ? QUrl(u).toLocalFile() : u).fileName();
                const QString localDest = QDir(customDir).filePath(fn);
                if (QFile::exists(localDest)) {
                    mergedState[key] = QUrl::fromLocalFile(localDest).toString();
                }
            }
        }

        QSaveFile sf(statePath);
        if (sf.open(QIODevice::WriteOnly | QIODevice::Truncate)) {
            sf.write(QJsonDocument(mergedState).toJson(QJsonDocument::Compact));
            sf.commit();
        }
    }
    return addedFiles;
}

void QmlDualDeckProxy::syncSlipmatsWithPeer() {
    const QJsonObject payload = buildSlipmatSyncPayload();
    const QByteArray frame = encodeWsTextFrame(
            QJsonDocument(payload).toJson(QJsonDocument::Compact));
    if (isMaster()) {
        int sent = 0;
        for (auto it = m_clients.begin(); it != m_clients.end(); ++it) {
            if (it.value().wsHandshaked) {
                it.key()->write(frame);
                sent++;
            }
        }
        setStatus(sent > 0 ? tr("Slipmats enviados a %1 dispositivo(s)").arg(sent)
                           : tr("No hay esclavos conectados"));
    } else if (isSlave() && m_pSlaveSocket && m_slaveWsHandshaked) {
        m_pSlaveSocket->write(frame);
        setStatus(tr("Slipmats enviados al Maestro"));
    } else {
        setStatus(tr("Conecta ambos teléfonos por LINK primero"));
    }
}

void QmlDualDeckProxy::sendDeckCommand(const QString& action, const QVariant& value) {
    if (!isSlave() || !m_pSlaveSocket || !m_slaveWsHandshaked) {
        return;
    }
    if (action.startsWith(QLatin1String("dmx"), Qt::CaseInsensitive)) {
        return;
    }
    QJsonObject cmd{
            {QStringLiteral("type"), QStringLiteral("deck_cmd")},
            {QStringLiteral("deck"), m_assignedDeck},
            {QStringLiteral("action"), action},
            {QStringLiteral("value"), QJsonValue::fromVariant(value)},
    };
    m_pSlaveSocket->write(encodeWsTextFrame(QJsonDocument(cmd).toJson(QJsonDocument::Compact)));
}

QByteArray QmlDualDeckProxy::encodeWsTextFrame(const QByteArray& payload) {
    QByteArray frame;
    frame.append(static_cast<char>(0x81)); // FIN + text frame
    const qint64 len = payload.size();
    if (len < 126) {
        frame.append(static_cast<char>(len));
    } else if (len < 65536) {
        frame.append(static_cast<char>(126));
        frame.append(static_cast<char>((len >> 8) & 0xFF));
        frame.append(static_cast<char>(len & 0xFF));
    } else {
        frame.append(static_cast<char>(127));
        for (int shift = 56; shift >= 0; shift -= 8) {
            frame.append(static_cast<char>((len >> shift) & 0xFF));
        }
    }
    frame.append(payload);
    return frame;
}

QList<QByteArray> QmlDualDeckProxy::decodeWsFrames(QByteArray& buffer) {
    QList<QByteArray> out;
    while (buffer.size() >= 2) {
        const quint8 b0 = static_cast<quint8>(buffer[0]);
        const quint8 b1 = static_cast<quint8>(buffer[1]);
        const bool masked = (b1 & 0x80) != 0;
        quint64 len = b1 & 0x7F;
        int offset = 2;
        if (len == 126) {
            if (buffer.size() < 4) break;
            len = (static_cast<quint8>(buffer[2]) << 8) | static_cast<quint8>(buffer[3]);
            offset = 4;
        } else if (len == 127) {
            if (buffer.size() < 10) break;
            len = 0;
            for (int i = 0; i < 8; ++i) {
                len = (len << 8) | static_cast<quint8>(buffer[2 + i]);
            }
            offset = 10;
        }
        const int maskBytes = masked ? 4 : 0;
        if (static_cast<quint64>(buffer.size()) < static_cast<quint64>(offset + maskBytes) + len) {
            break;
        }
        QByteArray payload = buffer.mid(offset + maskBytes, static_cast<int>(len));
        if (masked) {
            for (int i = 0; i < payload.size(); ++i) {
                payload[i] = payload[i] ^ buffer[offset + (i % 4)];
            }
        }
        buffer.remove(0, offset + maskBytes + static_cast<int>(len));
        if ((b0 & 0x0F) == 0x01 || (b0 & 0x0F) == 0x00) {
            out.append(payload);
        }
    }
    return out;
}

} // namespace qml
} // namespace mixxx
