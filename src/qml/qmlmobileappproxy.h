#pragma once

#include <QObject>
#include <QQmlEngine>
#include <QString>
#include <QStringList>
#include <QUrl>

namespace mixxx {
namespace qml {

/// Application information used by the Android UI, exposed as the
/// `Mixxx.MobileApp` singleton. Kept apart from QmlApplicationProxy so that
/// merging upstream Mixxx stays conflict-free.
class QmlMobileAppProxy : public QObject {
    Q_OBJECT
    /// The version of the installed package (versionName on Android), or
    /// the Mixxx version elsewhere
    Q_PROPERTY(QString packageVersion READ packageVersion CONSTANT)
    /// The skin of the user interface: "Classic", the main window in
    /// res/qml, or the name of a folder in res/qml/Skins with its own
    /// MainWindow.qml. Remembered across restarts.
    Q_PROPERTY(QString skin READ skin WRITE setSkin NOTIFY skinChanged)
    /// The items of the top bar the user hid in the settings, e.g. "wave",
    /// "xy" (see res/qml/+android/MainWindow.qml)
    Q_PROPERTY(QStringList hiddenTopBarItems READ hiddenTopBarItems WRITE
                    setHiddenTopBarItems NOTIFY hiddenTopBarItemsChanged)
    Q_PROPERTY(bool hideMixerForHardware READ hideMixerForHardware WRITE
                    setHideMixerForHardware NOTIFY hideMixerForHardwareChanged)
    Q_PROPERTY(int mobileViewMode READ mobileViewMode WRITE
                    setMobileViewMode NOTIFY mobileViewModeChanged)
    Q_PROPERTY(bool settingsAdvancedMode READ settingsAdvancedMode WRITE
                    setSettingsAdvancedMode NOTIFY settingsAdvancedModeChanged)
    Q_PROPERTY(double uiScaleMode READ uiScaleMode WRITE
                    setUiScaleMode NOTIFY uiScaleModeChanged)
    /// Screen orientation lock mode on Android: "landscape" (default), "auto", or "portrait"
    Q_PROPERTY(QString screenOrientation READ screenOrientation WRITE
                    setScreenOrientation NOTIFY screenOrientationChanged)
    QML_NAMED_ELEMENT(MobileApp)
    QML_SINGLETON

  public:
    explicit QmlMobileAppProxy(QObject* pParent = nullptr);

    static QmlMobileAppProxy* create(QQmlEngine* pQmlEngine, QJSEngine* pJsEngine);

    QString packageVersion() const {
        return installedVersion();
    }
    /// The version of the installed package, see packageVersion
    static QString installedVersion();

    QString skin() const;
    void setSkin(const QString& skin);

    /// "Classic" and the skins in `skinsFolder` (res/qml/Skins), i.e. its
    /// subfolders that contain a MainWindow.qml
    Q_INVOKABLE QStringList skinsIn(const QUrl& skinsFolder) const;

    QStringList hiddenTopBarItems() const;
    void setHiddenTopBarItems(const QStringList& items);

    bool hideMixerForHardware() const;
    void setHideMixerForHardware(bool hide);

    int mobileViewMode() const;
    void setMobileViewMode(int mode);

    bool settingsAdvancedMode() const;
    void setSettingsAdvancedMode(bool advanced);

    double uiScaleMode() const;
    void setUiScaleMode(double scale);

    QString screenOrientation() const;
    void setScreenOrientation(const QString& mode);
    Q_INVOKABLE bool skinSupportsPortrait(const QString& skinName) const;
    Q_INVOKABLE void applyScreenOrientation() const;
    Q_INVOKABLE void pickSlipmatFromGallery() const;
    Q_INVOKABLE void captureSlipmatFromCamera() const;
    Q_INVOKABLE QString takePendingSlipmatPath() const;
    Q_INVOKABLE QString listDeviceImagesJson(int limit = 80) const;
    Q_INVOKABLE QString importLocalSlipmatNoCrop(const QString& srcPath) const;
    Q_INVOKABLE QString saveCroppedSlipmat(const QString& srcUrl, double zoom, double panXNorm, double panYNorm, double rotDeg) const;

  signals:
    void skinChanged();
    void hiddenTopBarItemsChanged();
    void hideMixerForHardwareChanged();
    void mobileViewModeChanged();
    void settingsAdvancedModeChanged();
    void uiScaleModeChanged();
    void screenOrientationChanged();
};

} // namespace qml
} // namespace mixxx
