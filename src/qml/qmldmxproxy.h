#pragma once

#include <QByteArray>
#include <QDir>
#include <QHash>
#include <QObject>
#include <QQmlEngine>
#include <QString>
#include <QStringList>
#include <QTimer>
#include <QVariantList>
#include <QVariantMap>
#include <memory>
#include <vector>

class ControlPushButton;
class ControlPotmeter;
class ControlProxy;

namespace mixxx {
namespace qml {

struct DmxFixture {
    int id = 0;
    QString name;
    int address = 0; // 0-based DMX address (0..511)
    int channels = 1;
};

struct DmxChannelValue {
    int channel = 0; // 0-based DMX channel (0..511)
    quint8 value = 0;
};

struct DmxChaserStep {
    int sceneId = -1;
    int holdMs = 500;
};

struct DmxFunction {
    int id = 0;
    QString name;
    bool isChaser = false;
    QList<DmxChannelValue> values;
    QList<DmxChaserStep> steps;
};

class QmlDmxProxy : public QObject {
    Q_OBJECT
    QML_NAMED_ELEMENT(Dmx)
    QML_SINGLETON

    Q_PROPERTY(bool connected READ connected NOTIFY connectionChanged)
    Q_PROPERTY(QString deviceName READ deviceName NOTIFY connectionChanged)
    Q_PROPERTY(QString lightsDirectory READ lightsDirectory CONSTANT)
    Q_PROPERTY(QStringList availableProjects READ availableProjects NOTIFY projectsChanged)
    Q_PROPERTY(QString currentProjectName READ currentProjectName NOTIFY projectLoaded)
    Q_PROPERTY(QVariantList scenes READ scenes NOTIFY projectLoaded)
    Q_PROPERTY(int activeSceneIndex READ activeSceneIndex NOTIFY activeSceneChanged)
    Q_PROPERTY(bool blackout READ blackout WRITE setBlackout NOTIFY stateChanged)
    Q_PROPERTY(bool strobe READ strobe WRITE setStrobe NOTIFY stateChanged)
    Q_PROPERTY(bool autoBpm READ autoBpm WRITE setAutoBpm NOTIFY stateChanged)
    Q_PROPERTY(double masterDimmer READ masterDimmer WRITE setMasterDimmer NOTIFY stateChanged)
    Q_PROPERTY(QString statusText READ statusText NOTIFY statusChanged)
    Q_PROPERTY(QString liveColor READ liveColor NOTIFY universeChanged)
    Q_PROPERTY(bool liveLaserRed READ liveLaserRed NOTIFY universeChanged)
    Q_PROPERTY(bool liveLaserGreen READ liveLaserGreen NOTIFY universeChanged)
    Q_PROPERTY(int livePan READ livePan NOTIFY universeChanged)
    Q_PROPERTY(bool tricolorEq READ tricolorEq WRITE setTricolorEq NOTIFY stateChanged)
    Q_PROPERTY(bool motorActive READ motorActive WRITE setMotorActive NOTIFY stateChanged)
    Q_PROPERTY(bool slaveMode READ slaveMode WRITE setSlaveMode NOTIFY stateChanged)

  public:
    explicit QmlDmxProxy(QObject* parent = nullptr);
    ~QmlDmxProxy() override;

    static QmlDmxProxy* create(QQmlEngine* pQmlEngine, QJSEngine* pJsEngine);

    bool connected() const { return m_connected; }
    QString deviceName() const { return m_deviceName; }
    QString lightsDirectory() const { return m_lightsDirectory; }
    QStringList availableProjects() const { return m_availableProjects; }
    QString currentProjectName() const { return m_currentProjectName; }
    QVariantList scenes() const;
    int activeSceneIndex() const { return m_activeSceneIndex; }
    bool blackout() const { return m_blackout; }
    bool strobe() const { return m_strobe; }
    bool autoBpm() const { return m_autoBpm; }
    double masterDimmer() const { return m_masterDimmer; }
    QString statusText() const { return m_statusText; }
    QString liveColor() const { return m_liveColor; }
    bool liveLaserRed() const { return m_liveLaserRed; }
    bool liveLaserGreen() const { return m_liveLaserGreen; }
    int livePan() const { return m_livePan; }
    bool tricolorEq() const { return m_tricolorEq; }
    bool motorActive() const { return m_motorActive; }
    bool slaveMode() const { return m_slaveMode; }

    void setBlackout(bool on);
    void setStrobe(bool on);
    void setAutoBpm(bool on);
    void setMasterDimmer(double val);
    void setTricolorEq(bool on);
    void setMotorActive(bool on);
    void setSlaveMode(bool on);

    Q_INVOKABLE void connectUdmx();
    Q_INVOKABLE void disconnectUdmx();
    Q_INVOKABLE void refreshProjects();
    Q_INVOKABLE bool loadProject(const QString& fileNameOrPath);
    Q_INVOKABLE bool loadCustomScenesJson();
    Q_INVOKABLE void triggerPlatinum();
    Q_INVOKABLE void triggerScene(int index);
    Q_INVOKABLE void setManualChannel(int channel1Based, int value);
    Q_INVOKABLE void copyLightsPathToClipboard();

  signals:
    void connectionChanged();
    void projectsChanged();
    void projectLoaded();
    void activeSceneChanged();
    void stateChanged();
    void statusChanged();
    void universeChanged();

  private slots:
    void onTick();

  private:
    void initControls();
    void setStatus(const QString& text);
    void buildDefaultDemoScenes();
    void applySceneValues(const DmxFunction& fn, QByteArray& universe);

    QString m_lightsDirectory;
    QStringList m_availableProjects;
    QString m_currentProjectName;
    QString m_statusText;
    QString m_liveColor = QStringLiteral("#000000");
    bool m_liveLaserRed = false;
    bool m_liveLaserGreen = false;
    int m_livePan = 128;

    bool m_connected = false;
    QString m_deviceName;

    QHash<int, DmxFixture> m_fixtures;
    QHash<int, DmxFunction> m_functionsById;
    QList<DmxFunction> m_playableFunctions;
    int m_activeSceneIndex = -1;
    int m_chaserStepIndex = 0;
    qint64 m_lastStepMs = 0;
    bool m_strobePhase = false;

    bool m_blackout = false;
    bool m_strobe = false;
    bool m_autoBpm = false;
    bool m_tricolorEq = false;
    bool m_motorActive = false;
    bool m_slaveMode = false;
    double m_motorPhase = 0.0;
    double m_masterDimmer = 1.0;

    QByteArray m_universe;
    QTimer m_timer;

    std::unique_ptr<ControlPushButton> m_pBlackoutControl;
    std::unique_ptr<ControlPushButton> m_pStrobeControl;
    std::unique_ptr<ControlPushButton> m_pAutoBpmControl;
    std::unique_ptr<ControlPotmeter> m_pMasterDimmerControl;
    std::vector<std::unique_ptr<ControlPushButton>> m_sceneControls;
    std::unique_ptr<ControlProxy> m_pMasterBpm;
};

} // namespace qml
} // namespace mixxx
