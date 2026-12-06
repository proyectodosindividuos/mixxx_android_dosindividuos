#include "qml/qmldualdeckproxy.h"

#include <QCryptographicHash>
#include <QHostAddress>
#include <QJsonDocument>
#include <QJsonObject>
#include <QNetworkInterface>
#include <QSettings>

#include "control/controlobject.h"
#include "moc_qmldualdeckproxy.cpp"

namespace mixxx {
namespace qml {

namespace {
constexpr quint16 kDualDeckPort = 9980;
constexpr int kMaxSlaves = 4;
constexpr char kWsGuid[] = "258EAFA5-E914-47DA-95CA-C5AB0DC85B11";
} // namespace

QmlDualDeckProxy::QmlDualDeckProxy(QObject* parent)
        : QObject(parent) {
    QSettings settings;
    m_assignedDeck = qBound(1, settings.value(QStringLiteral("DualDeck/assignedDeck"), 1).toInt(), 4);
    m_masterHost = settings.value(QStringLiteral("DualDeck/masterHost"), QStringLiteral("192.168.0.10")).toString();
    m_localAddress = detectLocalIp();

    connect(&m_broadcastTimer, &QTimer::timeout, this, &QmlDualDeckProxy::onBroadcastTick);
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

QString QmlDualDeckProxy::detectLocalIp() const {
    for (const QNetworkInterface& iface : QNetworkInterface::allInterfaces()) {
        if (!(iface.flags() & QNetworkInterface::IsUp) ||
                (iface.flags() & QNetworkInterface::IsLoopBack)) {
            continue;
        }
        for (const QNetworkAddressEntry& entry : iface.addressEntries()) {
            const QHostAddress ip = entry.ip();
            if (ip.protocol() == QAbstractSocket::IPv4Protocol) {
                return ip.toString();
            }
        }
    }
    return QStringLiteral("127.0.0.1");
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
    m_localAddress = detectLocalIp();
    m_pServer = new QTcpServer(this);
    connect(m_pServer, &QTcpServer::newConnection, this, &QmlDualDeckProxy::onNewConnection);
    if (!m_pServer->listen(QHostAddress::AnyIPv4, kDualDeckPort)) {
        setStatus(tr("Failed to listen on port %1").arg(kDualDeckPort));
        delete m_pServer;
        m_pServer = nullptr;
        return;
    }
    m_role = QStringLiteral("master");
    m_connected = true;
    m_broadcastTimer.start(33); // 30 Hz telemetry
    setStatus(tr("Master active: %1:%2").arg(m_localAddress).arg(kDualDeckPort));
    emit stateChanged();
}

void QmlDualDeckProxy::connectSlave(const QString& host, int deck) {
    stopDualDeck();
    setAssignedDeck(deck);
    setMasterHost(host);

    m_role = QStringLiteral("slave");
    m_connected = false;
    m_slaveWsHandshaked = false;
    m_slaveRxBuffer.clear();

    m_pSlaveSocket = new QTcpSocket(this);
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
    m_pSlaveSocket->connectToHost(m_masterHost, kDualDeckPort);
    setStatus(tr("Connecting to %1:%2 (Deck %3)...").arg(m_masterHost).arg(kDualDeckPort).arg(m_assignedDeck));
    emit stateChanged();
}

void QmlDualDeckProxy::stopDualDeck() {
    m_broadcastTimer.stop();
    for (auto it = m_clients.begin(); it != m_clients.end(); ++it) {
        it.key()->deleteLater();
    }
    m_clients.clear();
    if (m_pServer) {
        m_pServer->close();
        m_pServer->deleteLater();
        m_pServer = nullptr;
    }
    if (m_pSlaveSocket) {
        m_pSlaveSocket->disconnectFromHost();
        m_pSlaveSocket->deleteLater();
        m_pSlaveSocket = nullptr;
    }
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
        QJsonObject ack{
                {QStringLiteral("type"), QStringLiteral("registered")},
                {QStringLiteral("deck"), deck},
                {QStringLiteral("master_platform"), QStringLiteral("android")},
        };
        client->write(encodeWsTextFrame(QJsonDocument(ack).toJson(QJsonDocument::Compact)));
        emit slavesChanged();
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
        if (action == QLatin1String("play")) {
            const double cur = ControlObject::get(ConfigKey(group, QStringLiteral("play")));
            ControlObject::set(ConfigKey(group, QStringLiteral("play")), cur > 0.0 ? 0.0 : 1.0);
        } else if (action == QLatin1String("cue")) {
            ControlObject::set(ConfigKey(group, QStringLiteral("cue_default")), obj.value(QStringLiteral("value")).toDouble(1.0));
        } else if (action == QLatin1String("sync")) {
            ControlObject::set(ConfigKey(group, QStringLiteral("beatsync")), 1.0);
        } else if (action == QLatin1String("pitch_set")) {
            ControlObject::set(ConfigKey(group, QStringLiteral("rate")), obj.value(QStringLiteral("value")).toDouble(0.0));
        } else if (action == QLatin1String("hotcue_press")) {
            const int hc = qBound(1, obj.value(QStringLiteral("value")).toInt(1), 8);
            ControlObject::set(ConfigKey(group, QStringLiteral("hotcue_%1_activate").arg(hc)), 1.0);
        } else if (action == QLatin1String("hotcue_release")) {
            const int hc = qBound(1, obj.value(QStringLiteral("value")).toInt(1), 8);
            ControlObject::set(ConfigKey(group, QStringLiteral("hotcue_%1_activate").arg(hc)), 0.0);
        } else if (action == QLatin1String("loop_toggle")) {
            const int beats = qMax(1, obj.value(QStringLiteral("value")).toInt(4));
            ControlObject::set(ConfigKey(group, QStringLiteral("beatloop_%1_toggle").arg(beats)), 1.0);
        }
    }
}

void QmlDualDeckProxy::onBroadcastTick() {
    if (!isMaster() || m_clients.isEmpty()) {
        return;
    }
    for (auto it = m_clients.constBegin(); it != m_clients.constEnd(); ++it) {
        if (!it->wsHandshaked) {
            continue;
        }
        const int d = it->deck;
        const QString group = QStringLiteral("[Channel%1]").arg(d);
        const double duration = ControlObject::get(ConfigKey(group, QStringLiteral("duration")));
        const double normPos = ControlObject::get(ConfigKey(group, QStringLiteral("playposition")));
        QJsonObject state{
                {QStringLiteral("type"), QStringLiteral("deck_state")},
                {QStringLiteral("deck"), d},
                {QStringLiteral("playing"), ControlObject::get(ConfigKey(group, QStringLiteral("play"))) > 0.0},
                {QStringLiteral("bpm"), ControlObject::get(ConfigKey(group, QStringLiteral("bpm")))},
                {QStringLiteral("duration_ms"), duration * 1000.0},
                {QStringLiteral("position_ms"), normPos * duration * 1000.0},
                {QStringLiteral("pitch"), ControlObject::get(ConfigKey(group, QStringLiteral("rate")))},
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
        m_slaveRxBuffer.remove(0, idx + 4);
        m_slaveWsHandshaked = true;
        m_connected = true;
        QJsonObject reg{
                {QStringLiteral("type"), QStringLiteral("register")},
                {QStringLiteral("device_id"), QStringLiteral("android-slave")},
                {QStringLiteral("deck"), m_assignedDeck},
                {QStringLiteral("remember_assignment"), true},
        };
        m_pSlaveSocket->write(encodeWsTextFrame(QJsonDocument(reg).toJson(QJsonDocument::Compact)));
        setStatus(tr("Connected to Master as Deck %1").arg(m_assignedDeck));
        emit stateChanged();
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
    if (type == QLatin1String("deck_state")) {
        m_slavePlaying = obj.value(QStringLiteral("playing")).toBool();
        m_slaveBpm = obj.value(QStringLiteral("bpm")).toDouble();
        m_slaveTitle = obj.value(QStringLiteral("title")).toString();
        m_slaveArtist = obj.value(QStringLiteral("artist")).toString();
        m_slavePositionMs = obj.value(QStringLiteral("position_ms")).toDouble();
        m_slaveDurationMs = obj.value(QStringLiteral("duration_ms")).toDouble();
        m_slavePitch = obj.value(QStringLiteral("pitch")).toDouble();
        emit telemetryChanged();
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
    const int len = payload.size();
    if (len < 126) {
        frame.append(static_cast<char>(len));
    } else if (len < 65536) {
        frame.append(static_cast<char>(126));
        frame.append(static_cast<char>((len >> 8) & 0xFF));
        frame.append(static_cast<char>(len & 0xFF));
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
        }
        const int maskBytes = masked ? 4 : 0;
        if (buffer.size() < offset + maskBytes + static_cast<int>(len)) {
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
