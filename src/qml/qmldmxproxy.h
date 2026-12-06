#pragma once

#include <QByteArray>
#include <QHash>
#include <QList>
#include <QObject>
#include <QQmlEngine>
#include <QString>
#include <QStringList>
#include <QTcpSocket>
#include <QTimer>
#include <QVariantList>
#include <QVariantMap>
#include <memory>
#include <vector>

class ControlObject;
class ControlProxy;
class ControlPushButton;
class ControlPotmeter;

namespace mixxx {
namespace qml {

struct DmxChannelValue {
    int channel = 0; // 0-based (0..511)
    quint8 value = 0;
};

struct DmxChaserStep {
    int sceneId = -1;
    int holdMs = 500;
};

struct DmxFunction {
    int id = -1;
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
    Q_PROPERTY(QString statusText READ statusText NOTIFY statusChanged)
    Q_PROPERTY(QString lightsDirectory READ lightsDirectory CONSTANT)
    Q_PROPERTY(QStringList availableProjects READ availableProjects NOTIFY projectsChanged)
    Q_PROPERTY(QString currentProjectName READ currentProjectName NOTIFY projectLoaded)
    Q_PROPERTY(QVariantList scenes READ scenes NOTIFY projectLoaded)
    Q_PROPERTY(int activeSceneIndex READ activeSceneIndex NOTIFY activeSceneChanged)
    Q_PROPERTY(bool blackout READ blackout WRITE setBlackout NOTIFY stateChanged)
    Q_PROPERTY(bool strobe READ strobe WRITE setStrobe NOTIFY stateChanged)
    Q_PROPERTY(bool autoBpm READ autoBpm WRITE setAutoBpm NOTIFY stateChanged)
    Q_PROPERTY(double masterDimmer READ masterDimmer WRITE setMasterDimmer NOTIFY stateChanged)
    Q_PROPERTY(bool tricolorEq READ tricolorEq WRITE setTricolorEq NOTIFY stateChanged)
    Q_PROPERTY(bool motorActive READ motorActive WRITE setMotorActive NOTIFY stateChanged)
    Q_PROPERTY(bool slaveMode READ slaveMode WRITE setSlaveMode NOTIFY stateChanged)

    // Live fixture monitor (for UI & VJ Stage)
    Q_PROPERTY(QString liveColor READ liveColor NOTIFY universeChanged)
    Q_PROPERTY(bool liveLaserRed READ liveLaserRed NOTIFY universeChanged)
    Q_PROPERTY(bool liveLaserGreen READ liveLaserGreen NOTIFY universeChanged)
    Q_PROPERTY(int livePan READ livePan NOTIFY universeChanged)
    Q_PROPERTY(int liveTilt1 READ liveTilt1 NOTIFY universeChanged)
    Q_PROPERTY(int liveTilt2 READ liveTilt2 NOTIFY universeChanged)
    Q_PROPERTY(double liveDimmer READ liveDimmer NOTIFY universeChanged)
    Q_PROPERTY(bool livePlatinum READ livePlatinum NOTIFY universeChanged)
    Q_PROPERTY(bool liveBeatPulse READ liveBeatPulse NOTIFY universeChanged)
    Q_PROPERTY(double liveVu READ liveVu NOTIFY universeChanged)

    // 6-Module Lighting Rack State ([Lighting],*)
    Q_PROPERTY(QVariantMap lightingState READ lightingState NOTIFY lightingStateChanged)
    Q_PROPERTY(bool wsConnected READ wsConnected NOTIFY wsConnectionChanged)
    Q_PROPERTY(QString pcHost READ pcHost WRITE setPcHost NOTIFY wsConnectionChanged)

  public:
    explicit QmlDmxProxy(QObject* parent = nullptr);
    ~QmlDmxProxy() override;

    static QmlDmxProxy* create(QQmlEngine* pQmlEngine, QJSEngine* pJsEngine);

    bool connected() const { return m_connected; }
    QString deviceName() const { return m_deviceName; }
    QString statusText() const { return m_statusText; }
    QString lightsDirectory() const { return m_lightsDirectory; }
    QStringList availableProjects() const { return m_availableProjects; }
    QString currentProjectName() const { return m_currentProjectName; }
    QVariantList scenes() const;
    int activeSceneIndex() const { return m_activeSceneIndex; }
    bool blackout() const { return m_blackout; }
    bool strobe() const { return m_strobe; }
    bool autoBpm() const { return m_autoBpm; }
    double masterDimmer() const { return m_masterDimmer; }
    bool tricolorEq() const { return m_tricolorEq; }
    bool motorActive() const { return m_motorActive; }
    bool slaveMode() const { return m_slaveMode; }

    QString liveColor() const { return m_liveColor; }
    bool liveLaserRed() const { return m_liveLaserRed; }
    bool liveLaserGreen() const { return m_liveLaserGreen; }
    int livePan() const { return m_livePan; }
    int liveTilt1() const { return m_liveTilt1; }
    int liveTilt2() const { return m_liveTilt2; }
    double liveDimmer() const { return m_liveDimmer; }
    bool livePlatinum() const { return m_livePlatinum; }
    bool liveBeatPulse() const { return m_liveBeatPulse; }
    double liveVu() const { return m_liveVu; }

    QVariantMap lightingState() const { return m_lightingState; }
    bool wsConnected() const { return m_wsConnected; }
    QString pcHost() const { return m_pcHost; }

    void setBlackout(bool on);
    void setStrobe(bool on);
    void setAutoBpm(bool on);
    void setMasterDimmer(double val);
    void setTricolorEq(bool on);
    void setMotorActive(bool on);
    void setSlaveMode(bool on);
    void setPcHost(const QString& host);

    Q_INVOKABLE void connectUdmx();
    Q_INVOKABLE void disconnectUdmx();
    Q_INVOKABLE void connectPcWs(const QString& host);
    Q_INVOKABLE void disconnectPcWs();

    Q_INVOKABLE void refreshProjects();
    Q_INVOKABLE bool loadProject(const QString& filePath);
    Q_INVOKABLE bool loadCustomScenesJson();
    Q_INVOKABLE void triggerPlatinum();
    Q_INVOKABLE void triggerScene(int index);
    Q_INVOKABLE void setManualChannel(int channel1Based, int value);
    Q_INVOKABLE void copyLightsPathToClipboard();

    // 6-Module Lighting Rack controls & Scene Management
    Q_INVOKABLE void setLightingParam(const QString& key, const QVariant& value);
    Q_INVOKABLE void cycleLightingParam(const QString& key, int maxStates);
    Q_INVOKABLE void dispatchHotCueLifo(int pad1Based, bool pressed);
    Q_INVOKABLE void captureCurrentScene();
    Q_INVOKABLE void renameCurrentScene(const QString& newName);
    Q_INVOKABLE void createNewScene(const QString& name);

  signals:
    void connectionChanged();
    void statusChanged();
    void projectsChanged();
    void projectLoaded();
    void activeSceneChanged();
    void stateChanged();
    void universeChanged();
    void lightingStateChanged();
    void wsConnectionChanged();

  private slots:
    void onTick();
    void onWsReadyRead();
    void onWsDisconnected();

  private:
    void initControls();
    void initDefaultLightingState();
    void buildDefaultDemoScenes();
    void applySceneValues(const DmxFunction& fn, QByteArray& universe);
    void applyColorByIndex(int colorIdx, QByteArray& out) const;
    void setStatus(const QString& text);
    void sendWsSyncState(const QVariantMap& partial = QVariantMap());
    void saveCustomScenesJson();

    static QByteArray encodeWsTextFrame(const QByteArray& payload);
    static QList<QByteArray> decodeWsFrames(QByteArray& buffer);

    QTimer m_timer;
    QByteArray m_universe;
    bool m_connected = false;
    QString m_deviceName;
    QString m_statusText;
    QString m_lightsDirectory;
    QStringList m_availableProjects;
    QString m_currentProjectName;

    QHash<int, DmxFunction> m_functionsById;
    QList<DmxFunction> m_playableFunctions;
    int m_activeSceneIndex = -1;
    int m_chaserStepIndex = 0;
    qint64 m_lastStepMs = 0;

    bool m_blackout = false;
    bool m_strobe = false;
    bool m_strobePhase = false;
    bool m_autoBpm = true;
    double m_masterDimmer = 1.0;
    bool m_tricolorEq = false;
    bool m_motorActive = false;
    bool m_slaveMode = false;
    double m_motorPhase = 0.0;

    QString m_liveColor = QStringLiteral("#000000");
    bool m_liveLaserRed = false;
    bool m_liveLaserGreen = false;
    int m_livePan = 128;
    int m_liveTilt1 = 64;
    int m_liveTilt2 = 64;
    double m_liveDimmer = 0.0;
    bool m_livePlatinum = false;
    bool m_liveBeatPulse = false;
    double m_liveVu = 0.0;

    // 6-Module state
    QVariantMap m_lightingState;
    int m_beatCounter = 0;
    bool m_prevBeatActive = false;
    qint64 m_beatFlashUntilMs = 0;
    qint64 m_lastMusicPlayingMs = 0;
    double m_vuEnvFast = 0.0;
    double m_vuEnvSlow = 0.0;

    // HotCue LIFO coalescing state
    bool m_hotcueFlashActive = false;
    int m_hotcueLastPad = 0;
    qint64 m_lastMicroShakeMs = 0;

    // WebSocket PC transport (ws://<PC_IP>:9999/qlcplusWS)
    QTcpSocket* m_pWsSocket = nullptr;
    bool m_wsHandshaked = false;
    bool m_wsConnected = false;
    QString m_pcHost = QStringLiteral("192.168.0.10");
    QByteArray m_wsRxBuffer;

    // Mixxx engine controls
    std::unique_ptr<ControlPushButton> m_pBlackoutControl;
    std::unique_ptr<ControlPushButton> m_pStrobeControl;
    std::unique_ptr<ControlPushButton> m_pAutoBpmControl;
    std::unique_ptr<ControlPotmeter> m_pMasterDimmerControl;
    std::vector<std::unique_ptr<ControlPushButton>> m_sceneControls;
    std::unique_ptr<ControlProxy> m_pMasterBpm;
    std::unique_ptr<ControlProxy> m_pMainVu;
    std::unique_ptr<ControlProxy> m_pCh1Play;
    std::unique_ptr<ControlProxy> m_pCh1Beat;
    std::unique_ptr<ControlProxy> m_pCh2Play;
    std::unique_ptr<ControlProxy> m_pCh2Beat;
    std::unique_ptr<ControlProxy> m_pCh1EqLow;
    std::unique_ptr<ControlProxy> m_pCh1EqMid;
    std::unique_ptr<ControlProxy> m_pCh1EqHigh;
    std::vector<std::unique_ptr<ControlProxy>> m_hotcueProxies;
};

} // namespace qml
} // namespace mixxx
