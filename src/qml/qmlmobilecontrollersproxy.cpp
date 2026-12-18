#include "qml/qmlmobilecontrollersproxy.h"

#include <QClipboard>
#include <QGuiApplication>
#include <QStandardPaths>

#include "controllers/controller.h"
#include "controllers/mappingmatcher.h"
#include "moc_qmlmobilecontrollersproxy.cpp"
#include "qml/qmlconfigproxy.h"

namespace mixxx {
namespace qml {

QmlMobileControllersProxy::QmlMobileControllersProxy(QObject* pParent)
        : QObject(pParent) {
}

// static
QmlMobileControllersProxy* QmlMobileControllersProxy::create(QQmlEngine* pQmlEngine, QJSEngine*) {
    return new QmlMobileControllersProxy(pQmlEngine);
}

QString QmlMobileControllersProxy::mappingsDirectory() const {
#if defined(Q_OS_ANDROID)
    return QStringLiteral("/storage/emulated/0/Mixxx/controllers/");
#else
    return QStandardPaths::writableLocation(QStandardPaths::AppDataLocation) +
            QStringLiteral("/controllers/");
#endif
}

void QmlMobileControllersProxy::copyToClipboard(const QString& text) const {
    if (auto* pClipboard = QGuiApplication::clipboard()) {
        pClipboard->setText(text);
    }
}

QmlControllerMappingProxy* QmlMobileControllersProxy::suggestedMapping(
        QmlControllerDeviceProxy* pDevice,
        const QmlControllerMappingProxyList& mappings) const {
    if (!pDevice || !pDevice->internal()) {
        return nullptr;
    }
    QmlControllerMappingProxy* pBestMatch = nullptr;
    int bestScore = 0;
    for (auto* pMapping : mappings) {
        if (!pMapping) {
            continue;
        }
        const int score = mixxx::mappingNameMatchScore(
                pDevice->internal()->getName(), pMapping->getName());
        if (score <= 0) {
            continue;
        }
        if (score > bestScore ||
                (score == bestScore &&
                        pMapping->getName().size() < pBestMatch->getName().size())) {
            bestScore = score;
            pBestMatch = pMapping;
        }
    }
    return pBestMatch;
}

int QmlMobileControllersProxy::getDeckPair(
        const QString& deviceName, const QStringList& allDeviceNames) const {
    if (deviceName.isEmpty()) {
        return 0;
    }
    const UserSettingsPointer pConfig = QmlConfigProxy::get();
    const ConfigKey key(QStringLiteral("[Controllers]"), QStringLiteral("DeckPair_") + deviceName);
    int pair = 0;
    if (pConfig && pConfig->exists(key)) {
        pair = pConfig->getValue(key, 0);
    } else if (deviceName.contains(QStringLiteral("Ready"), Qt::CaseInsensitive) ||
            deviceName.contains(QStringLiteral("Starlight"), Qt::CaseInsensitive)) {
        for (const QString& other : allDeviceNames) {
            if (other != deviceName &&
                    (other.contains(QStringLiteral("Scratch"), Qt::CaseInsensitive) ||
                            other.contains(QStringLiteral("8000"), Qt::CaseInsensitive))) {
                pair = 1;
                break;
            }
        }
    }
    pair = (pair == 1) ? 1 : 0;
    Controller::setDeckPairForController(deviceName, pair);
    return pair;
}

void QmlMobileControllersProxy::setDeckPair(const QString& deviceName, int pair) {
    if (deviceName.isEmpty()) {
        return;
    }
    const int normalized = (pair == 1) ? 1 : 0;
    Controller::setDeckPairForController(deviceName, normalized);
    if (const UserSettingsPointer pConfig = QmlConfigProxy::get()) {
        const ConfigKey key(QStringLiteral("[Controllers]"), QStringLiteral("DeckPair_") + deviceName);
        pConfig->setValue(key, normalized);
        pConfig->save();
    }
}

} // namespace qml
} // namespace mixxx
