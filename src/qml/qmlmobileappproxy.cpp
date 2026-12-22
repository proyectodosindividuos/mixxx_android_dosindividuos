#include "qml/qmlmobileappproxy.h"

#include <QDir>
#include <QFileInfo>

#ifdef Q_OS_ANDROID
#include <QCoreApplication>
#include <QJniObject>
#endif

#include "moc_qmlmobileappproxy.cpp"
#include "qml/qmlconfigproxy.h"
#include "util/versionstore.h"

namespace {

const ConfigKey kSkinConfigKey(QStringLiteral("[Config]"), QStringLiteral("AndroidSkin"));
const ConfigKey kSkinDefaultedVersionKey(
        QStringLiteral("[Config]"), QStringLiteral("AndroidSkinDefaultedVersion"));
const QString kClassicSkin = QStringLiteral("Classic");
const QString kDefaultSkin = QStringLiteral("Reloop");
const QString kLabarumSkin = QStringLiteral("LABARUM");
const ConfigKey kHiddenTopBarItemsKey(
        QStringLiteral("[Skin]"), QStringLiteral("AndroidHiddenTopBarItems"));
const ConfigKey kHideMixerForHardwareKey(
        QStringLiteral("[MobileUI]"), QStringLiteral("HideMixerForHardware"));
const ConfigKey kMobileViewModeKey(
        QStringLiteral("[MobileUI]"), QStringLiteral("ViewMode"));
const ConfigKey kSettingsAdvancedModeKey(
        QStringLiteral("[MobileUI]"), QStringLiteral("SettingsAdvancedMode"));
const ConfigKey kUiScaleModeKey(
        QStringLiteral("[MobileUI]"), QStringLiteral("UiScaleMode"));
const ConfigKey kScreenOrientationKey(
        QStringLiteral("[Config]"), QStringLiteral("AndroidScreenOrientation"));
const QString kOrientationAuto = QStringLiteral("auto");
const QString kOrientationLandscape = QStringLiteral("landscape");
const QString kOrientationPortrait = QStringLiteral("portrait");

bool isPortraitCapableSkin(const QString& skinName) {
    return skinName == kLabarumSkin ||
            skinName == QStringLiteral("Booth") ||
            skinName == QStringLiteral("Lite");
}

void applyAndroidOrientationMode(const QString& mode) {
#ifdef Q_OS_ANDROID
    // Android ActivityInfo constants:
    // SCREEN_ORIENTATION_SENSOR_LANDSCAPE = 6
    // SCREEN_ORIENTATION_SENSOR_PORTRAIT  = 7
    // SCREEN_ORIENTATION_FULL_USER        = 13
    jint requested = 13;
    if (mode == kOrientationLandscape) {
        requested = 6;
    } else if (mode == kOrientationPortrait) {
        requested = 7;
    }
    QNativeInterface::QAndroidApplication::runOnAndroidMainThread([requested]() {
        QJniObject activity = QNativeInterface::QAndroidApplication::context();
        if (activity.isValid()) {
            activity.callMethod<void>("setRequestedOrientation", "(I)V", requested);
        }
    });
#else
    Q_UNUSED(mode);
#endif
}

} // namespace

namespace mixxx {
namespace qml {

QmlMobileAppProxy::QmlMobileAppProxy(QObject* pParent)
        : QObject(pParent) {
    applyScreenOrientation();
}

namespace {
void applyDefaultSkinOnNewBuild(const UserSettingsPointer& pConfig) {
    if (!pConfig) {
        return;
    }
    const QString currentVersion = QmlMobileAppProxy::installedVersion();
    if (currentVersion.isEmpty()) {
        return;
    }
    if (pConfig->getValue(kSkinDefaultedVersionKey, QString()) != currentVersion) {
        pConfig->setValue(kSkinConfigKey, kDefaultSkin);
        pConfig->setValue(kSkinDefaultedVersionKey, currentVersion);
        pConfig->save();
    }
}
} // namespace

// static
QmlMobileAppProxy* QmlMobileAppProxy::create(QQmlEngine* pQmlEngine, QJSEngine*) {
    return new QmlMobileAppProxy(pQmlEngine);
}

// static
QString QmlMobileAppProxy::installedVersion() {
#ifdef Q_OS_ANDROID
    QJniObject context = QNativeInterface::QAndroidApplication::context();
    QJniObject packageManager = context.callObjectMethod(
            "getPackageManager", "()Landroid/content/pm/PackageManager;");
    QJniObject packageName = context.callObjectMethod("getPackageName", "()Ljava/lang/String;");
    QJniObject packageInfo = packageManager.callObjectMethod("getPackageInfo",
            "(Ljava/lang/String;I)Landroid/content/pm/PackageInfo;",
            packageName.object<jstring>(),
            jint(0));
    if (packageInfo.isValid()) {
        const QString versionName =
                packageInfo.getObjectField<jstring>("versionName").toString();
        if (!versionName.isEmpty()) {
            return versionName;
        }
    }
#endif
    return VersionStore::version();
}

QString QmlMobileAppProxy::skin() const {
    const UserSettingsPointer pConfig = QmlConfigProxy::get();
    applyDefaultSkinOnNewBuild(pConfig);
    if (!pConfig) {
        return kDefaultSkin;
    }
    const QString savedSkin = pConfig->getValue(kSkinConfigKey, kDefaultSkin);
    if (savedSkin.isEmpty()) {
        return kDefaultSkin;
    }
    if (savedSkin == QStringLiteral("Apex") || savedSkin == QStringLiteral("Nova")) {
        return kLabarumSkin;
    }
    return savedSkin;
}

void QmlMobileAppProxy::setSkin(const QString& skin) {
    const UserSettingsPointer pConfig = QmlConfigProxy::get();
    if (!pConfig || skin.isEmpty() || skin == this->skin()) {
        return;
    }
    pConfig->setValue(kSkinConfigKey, skin);
    pConfig->save();
    emit skinChanged();
    applyScreenOrientation();
}

QStringList QmlMobileAppProxy::skinsIn(const QUrl& skinsFolder) const {
    QStringList skins{kClassicSkin};
    // Without full storage access the QML is loaded from the APK
    // ("assets:/qml/..."), which QDir reads with the scheme as a prefix
    QString path;
    if (skinsFolder.isLocalFile()) {
        path = skinsFolder.toLocalFile();
    } else if (skinsFolder.scheme() == QStringLiteral("qrc")) {
        path = QChar(':') + skinsFolder.path();
    } else if (!skinsFolder.scheme().isEmpty()) {
        path = skinsFolder.scheme() + QChar(':') + skinsFolder.path();
    } else {
        path = skinsFolder.path();
    }
    const QDir dir(path);
    const QStringList folders = dir.entryList(QDir::Dirs | QDir::NoDotAndDotDot, QDir::Name);
    for (const QString& folder : folders) {
        if (folder != kClassicSkin &&
                QFileInfo::exists(dir.filePath(folder + QStringLiteral("/MainWindow.qml")))) {
            skins.append(folder);
        }
    }
    return skins;
}

QStringList QmlMobileAppProxy::hiddenTopBarItems() const {
    const UserSettingsPointer pConfig = QmlConfigProxy::get();
    if (!pConfig) {
        return {};
    }
    return pConfig->getValue(kHiddenTopBarItemsKey, QString())
            .split(QChar(','), Qt::SkipEmptyParts);
}

void QmlMobileAppProxy::setHiddenTopBarItems(const QStringList& items) {
    const UserSettingsPointer pConfig = QmlConfigProxy::get();
    if (!pConfig || items == hiddenTopBarItems()) {
        return;
    }
    pConfig->setValue(kHiddenTopBarItemsKey, items.join(QChar(',')));
    // Android may close the app without the usual shutdown
    pConfig->save();
    emit hiddenTopBarItemsChanged();
}

bool QmlMobileAppProxy::hideMixerForHardware() const {
    const UserSettingsPointer pConfig = QmlConfigProxy::get();
    return pConfig ? pConfig->getValue(kHideMixerForHardwareKey, true) : true;
}

void QmlMobileAppProxy::setHideMixerForHardware(bool hide) {
    const UserSettingsPointer pConfig = QmlConfigProxy::get();
    if (!pConfig || hide == hideMixerForHardware()) {
        return;
    }
    pConfig->setValue(kHideMixerForHardwareKey, hide);
    pConfig->save();
    emit hideMixerForHardwareChanged();
}

int QmlMobileAppProxy::mobileViewMode() const {
    const UserSettingsPointer pConfig = QmlConfigProxy::get();
    return pConfig ? pConfig->getValue(kMobileViewModeKey, 1) : 1;
}

void QmlMobileAppProxy::setMobileViewMode(int mode) {
    const UserSettingsPointer pConfig = QmlConfigProxy::get();
    if (!pConfig || mode == mobileViewMode()) {
        return;
    }
    pConfig->setValue(kMobileViewModeKey, mode);
    pConfig->save();
    emit mobileViewModeChanged();
}

bool QmlMobileAppProxy::settingsAdvancedMode() const {
    const UserSettingsPointer pConfig = QmlConfigProxy::get();
    return pConfig ? pConfig->getValue(kSettingsAdvancedModeKey, false) : false;
}

void QmlMobileAppProxy::setSettingsAdvancedMode(bool advanced) {
    const UserSettingsPointer pConfig = QmlConfigProxy::get();
    if (!pConfig || advanced == settingsAdvancedMode()) {
        return;
    }
    pConfig->setValue(kSettingsAdvancedModeKey, advanced);
    pConfig->save();
    emit settingsAdvancedModeChanged();
}

double QmlMobileAppProxy::uiScaleMode() const {
    const UserSettingsPointer pConfig = QmlConfigProxy::get();
    return pConfig ? pConfig->getValue(kUiScaleModeKey, 0.0) : 0.0;
}

void QmlMobileAppProxy::setUiScaleMode(double scale) {
    const UserSettingsPointer pConfig = QmlConfigProxy::get();
    if (!pConfig || qFuzzyCompare(scale + 1.0, uiScaleMode() + 1.0)) {
        return;
    }
    pConfig->setValue(kUiScaleModeKey, scale);
    pConfig->save();
    emit uiScaleModeChanged();
}

QString QmlMobileAppProxy::screenOrientation() const {
    const UserSettingsPointer pConfig = QmlConfigProxy::get();
    if (!pConfig) {
        return kOrientationLandscape;
    }
    const QString saved = pConfig->getValue(kScreenOrientationKey, kOrientationLandscape);
    if (saved == kOrientationAuto || saved == kOrientationLandscape || saved == kOrientationPortrait) {
        return saved;
    }
    return kOrientationLandscape;
}

void QmlMobileAppProxy::setScreenOrientation(const QString& mode) {
    const QString normalized = (mode == kOrientationAuto || mode == kOrientationPortrait)
            ? mode
            : kOrientationLandscape;
    const UserSettingsPointer pConfig = QmlConfigProxy::get();
    if (pConfig && normalized != screenOrientation()) {
        pConfig->setValue(kScreenOrientationKey, normalized);
        pConfig->save();
        emit screenOrientationChanged();
    }
    applyScreenOrientation();
}

bool QmlMobileAppProxy::skinSupportsPortrait(const QString& skinName) const {
    return isPortraitCapableSkin(skinName);
}

void QmlMobileAppProxy::applyScreenOrientation() const {
    const QString effective = isPortraitCapableSkin(skin())
            ? screenOrientation()
            : kOrientationLandscape;
    applyAndroidOrientationMode(effective);
}

} // namespace qml
void qml::QmlMobileAppProxy::pickSlipmatFromGallery() const {
#ifdef Q_OS_ANDROID
    QJniObject::callStaticMethod<void>(
            "org/mixxx/MainActivity", "pickSlipmatFromGallery", "()V");
#endif
}

void qml::QmlMobileAppProxy::captureSlipmatFromCamera() const {
#ifdef Q_OS_ANDROID
    QJniObject::callStaticMethod<void>(
            "org/mixxx/MainActivity", "captureSlipmatFromCamera", "()V");
#endif
}

QString qml::QmlMobileAppProxy::takePendingSlipmatPath() const {
#ifdef Q_OS_ANDROID
    const QJniObject res = QJniObject::callStaticObjectMethod(
            "org/mixxx/MainActivity",
            "takePendingSlipmatPath",
            "()Ljava/lang/String;");
    if (res.isValid()) {
        return res.toString();
    }
#endif
    return {};
}

QString qml::QmlMobileAppProxy::listDeviceImagesJson(int limit) const {
#ifdef Q_OS_ANDROID
    const QJniObject res = QJniObject::callStaticObjectMethod(
            "org/mixxx/MainActivity",
            "listDeviceImagesJson",
            "(I)Ljava/lang/String;",
            static_cast<jint>(limit));
    if (res.isValid()) {
        return res.toString();
    }
#endif
    Q_UNUSED(limit);
    return QStringLiteral("[]");
}

QString qml::QmlMobileAppProxy::importLocalSlipmatNoCrop(const QString& srcPath) const {
#ifdef Q_OS_ANDROID
    const QJniObject jPath = QJniObject::fromString(srcPath);
    const QJniObject res = QJniObject::callStaticObjectMethod(
            "org/mixxx/MainActivity",
            "importLocalSlipmatNoCrop",
            "(Ljava/lang/String;)Ljava/lang/String;",
            jPath.object<jstring>());
    if (res.isValid()) {
        return res.toString();
    }
#endif
    Q_UNUSED(srcPath);
    return {};
}

QString qml::QmlMobileAppProxy::saveCroppedSlipmat(
        const QString& srcUrl,
        double zoom,
        double panXNorm,
        double panYNorm,
        double rotDeg) const {
#ifdef Q_OS_ANDROID
    const QJniObject jUrl = QJniObject::fromString(srcUrl);
    const QJniObject res = QJniObject::callStaticObjectMethod(
            "org/mixxx/MainActivity",
            "saveCroppedSlipmat",
            "(Ljava/lang/String;FFFF)Ljava/lang/String;",
            jUrl.object<jstring>(),
            static_cast<jfloat>(zoom),
            static_cast<jfloat>(panXNorm),
            static_cast<jfloat>(panYNorm),
            static_cast<jfloat>(rotDeg));
    if (res.isValid()) {
        return res.toString();
    }
#endif
    Q_UNUSED(srcUrl);
    Q_UNUSED(zoom);
    Q_UNUSED(panXNorm);
    Q_UNUSED(panYNorm);
    Q_UNUSED(rotDeg);
    return {};
}

} // namespace mixxx
