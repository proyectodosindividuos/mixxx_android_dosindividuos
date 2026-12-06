#include "qml/qmldualdeckproxy.h"

#include <QCryptographicHash>
#include <QDir>
#include <QFileInfo>
#include <QHostAddress>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QNetworkInterface>
#include <QSettings>
#include <QSqlDatabase>
#include <QSqlQuery>
#include <QStandardPaths>
#include <QUrlQuery>

#include "control/controlobject.h"
#include "moc_qmldualdeckproxy.cpp"
#include "qml/qmlconfigproxy.h"

namespace mixxx {
namespace qml {

namespace {
constexpr quint16 kDualDeckPort = 9980;
constexpr quint16 kDualDeckHttpPort = 9981;
constexpr int kMaxSlaves = 4;
constexpr qint64 kHttpChunkSize = 65536;
constexpr char kWsGuid[] = "258EAFA5-E914-47DA-95CA-C5AB0DC85B11";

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

    m_pHttpServer = new QTcpServer(this);
    connect(m_pHttpServer, &QTcpServer::newConnection, this, &QmlDualDeckProxy::onHttpNewConnection);
    if (!m_pHttpServer->listen(QHostAddress::AnyIPv4, kDualDeckHttpPort)) {
        setStatus(tr("Master WS ok, HTTP port %1 failed").arg(kDualDeckHttpPort));
    } else {
        setStatus(tr("Master active: %1:%2 (HTTP %3)").arg(m_localAddress).arg(kDualDeckPort).arg(kDualDeckHttpPort));
    }

    m_role = QStringLiteral("master");
    m_connected = true;
    m_broadcastTimer.start(33); // 30 Hz telemetry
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
                {QStringLiteral("http_port"), kDualDeckHttpPort},
        };
        client->write(encodeWsTextFrame(QJsonDocument(ack).toJson(QJsonDocument::Compact)));
        emit slavesChanged();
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
        } else if (action == QLatin1String("loop_toggle")) {
            const int beats = qMax(1, obj.value(QStringLiteral("value")).toInt(4));
            ControlObject::set(ConfigKey(group, QStringLiteral("beatloop_%1_toggle").arg(beats)), 1.0);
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

void QmlDualDeckProxy::extractAndLoadTrack(const QVariantMap& trackItem, int targetDeck) {
    if (!isSlave()) {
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
    if (type == QLatin1String("deck_state")) {
        m_slavePlaying = obj.value(QStringLiteral("playing")).toBool();
        m_slaveBpm = obj.value(QStringLiteral("bpm")).toDouble();
        m_slaveTitle = obj.value(QStringLiteral("title")).toString();
        m_slaveArtist = obj.value(QStringLiteral("artist")).toString();
        m_slavePositionMs = obj.value(QStringLiteral("position_ms")).toDouble();
        m_slaveDurationMs = obj.value(QStringLiteral("duration_ms")).toDouble();
        m_slavePitch = obj.value(QStringLiteral("pitch")).toDouble();
        emit telemetryChanged();
    } else if (type == QLatin1String("browser_playlists_result")) {
        m_masterPlaylists = obj.value(QStringLiteral("playlists")).toArray().toVariantList();
        emit browserUpdated();
    } else if (type == QLatin1String("browser_results")) {
        m_masterSearchResults = obj.value(QStringLiteral("items")).toArray().toVariantList();
        emit browserUpdated();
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
