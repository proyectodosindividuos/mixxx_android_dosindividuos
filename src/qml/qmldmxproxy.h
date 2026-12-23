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

#include "qml/dmxspectrumtap.h"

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
    QString category;
    QString colorHex;
    QString summary;
    bool isChaser = false;
    QList<DmxChannelValue> values;
    QList<DmxChaserStep> steps;
    QVariantMap stateSnapshot;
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
    Q_PROPERTY(QStringList sceneCategories READ sceneCategories NOTIFY projectLoaded)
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
    Q_PROPERTY(double liveEqLow READ liveEqLow NOTIFY universeChanged)
    Q_PROPERTY(double liveEqMid READ liveEqMid NOTIFY universeChanged)
    Q_PROPERTY(double liveEqHigh READ liveEqHigh NOTIFY universeChanged)
    Q_PROPERTY(int livePriorityLevel READ livePriorityLevel NOTIFY universeChanged)
    Q_PROPERTY(QString liveWinnerSummary READ liveWinnerSummary NOTIFY universeChanged)
    Q_PROPERTY(int onAirDeck READ onAirDeck NOTIFY universeChanged)

    // Rack State, Venue Targets, Track Assignment & FX Rules
    Q_PROPERTY(QVariantMap lightingState READ lightingState NOTIFY lightingStateChanged)
    Q_PROPERTY(QVariantMap venueTargets READ venueTargets NOTIFY venueTargetsChanged)
    Q_PROPERTY(QVariantList fxRules READ fxRules NOTIFY lightingStateChanged)
    Q_PROPERTY(QString trackAssignStatus READ trackAssignStatus NOTIFY statusChanged)
    Q_PROPERTY(bool wsConnected READ wsConnected NOTIFY wsConnectionChanged)
    Q_PROPERTY(QString pcHost READ pcHost WRITE setPcHost NOTIFY wsConnectionChanged)

    // Live FFT Spectrum Analyzer for EQ COLOR bands (LOW / MID / HIGH)
    Q_PROPERTY(QVariantList spectrumBars READ spectrumBars NOTIFY spectrumChanged)
    Q_PROPERTY(bool spectrumPopupOpen READ spectrumPopupOpen WRITE setSpectrumPopupOpen NOTIFY spectrumPopupOpenChanged)
    Q_PROPERTY(QVariantMap eqBandsConfig READ eqBandsConfig NOTIFY eqBandsChanged)
    Q_PROPERTY(int eqSpecRequestBand READ eqSpecRequestBand NOTIFY eqSpecPopupRequested)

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
    QStringList sceneCategories() const { return m_sceneCategories; }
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
    double liveEqLow() const { return m_liveEqLow; }
    double liveEqMid() const { return m_liveEqMid; }
    double liveEqHigh() const { return m_liveEqHigh; }
    int livePriorityLevel() const { return m_livePriorityLevel; }
    QString liveWinnerSummary() const { return m_liveWinnerSummary; }
    int onAirDeck() const { return m_onAirDeck; }

    QVariantMap lightingState() const { return m_lightingState; }
    QVariantMap venueTargets() const { return m_venueTargets; }
    QVariantList fxRules() const;
    QString trackAssignStatus() const { return m_trackAssignStatus; }
    bool wsConnected() const { return m_wsConnected; }
    QString pcHost() const { return m_pcHost; }
    QVariantList spectrumBars() const { return m_spectrumBars; }
    bool spectrumPopupOpen() const { return m_spectrumPopupOpen; }
    QVariantMap eqBandsConfig() const { return m_eqBandsConfig; }
    int eqSpecRequestBand() const { return m_eqSpecRequestBand; }

    void setSpectrumPopupOpen(bool open);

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
    Q_INVOKABLE void parkMotors();
    Q_INVOKABLE void testLights();

    // Lighting Rack controls & Scene Management
    Q_INVOKABLE void setLightingParam(const QString& key, const QVariant& value);
    Q_INVOKABLE void cycleLightingParam(const QString& key, int maxStates);
    Q_INVOKABLE void toggleBeatColor(int colorIdx);
    Q_INVOKABLE void dispatchHotCueLifo(int pad1Based, bool pressed);
    Q_INVOKABLE void captureCurrentScene();
    Q_INVOKABLE void renameCurrentScene(const QString& newName);
    Q_INVOKABLE void createNewScene(const QString& name);
    Q_INVOKABLE void deleteCurrentScene();

    // FX Rules
    Q_INVOKABLE void addFxRule(const QString& source, const QString& behavior);
    Q_INVOKABLE void updateFxRule(int index, const QString& key, const QVariant& value);
    Q_INVOKABLE void removeFxRule(int index);

    // Venue Target Points calibration
    Q_INVOKABLE void calibrateVenueTarget(const QString& name, int pan, int tilt1, int tilt2);
    Q_INVOKABLE void applyVenueTarget(const QString& name);
    Q_INVOKABLE void clearVenueTarget();
    Q_INVOKABLE void stopScene();
    Q_INVOKABLE void cycleVenueTarget(const QString& axisPrefix);

    // Dual Per-Track Scene Assignment (Sidecar .dmx.json + MP3 TXXX)
    Q_INVOKABLE bool assignSceneToDeck(int deck1Based);
    Q_INVOKABLE void checkTrackSceneForDeck(int deck1Based, const QString& filePath);

    // Live FFT EQ Band Config
    Q_INVOKABLE void setEqBandParam(const QString& band, const QString& key, double value);
    Q_INVOKABLE void resetEqBandDefaults(const QString& band);
    Q_INVOKABLE void saveEqBandsToCurrentScene();

  signals:
    void connectionChanged();
    void statusChanged();
    void projectsChanged();
    void projectLoaded();
    void activeSceneChanged();
    void stateChanged();
    void universeChanged();
    void lightingStateChanged();
    void venueTargetsChanged();
    void wsConnectionChanged();
    void spectrumChanged();
    void spectrumPopupOpenChanged();
    void eqBandsChanged();
    void eqSpecPopupRequested(int bandIndex);

  private slots:
    void onTick();
    void onWsReadyRead();
    void onWsDisconnected();

  private:
    void initControls();
    void initDefaultLightingState();
    void initDefaultVenueTargets();
    void loadVenueTargetsJson();
    void saveVenueTargetsJson();
    void initDefaultEqBands();
    void loadEqBandsJson();
    void saveEqBandsJson();
    void buildDefaultDemoScenes();
    void applySceneValues(const DmxFunction& fn, QByteArray& universe);
    void applyColorByIndex(int colorIdx, QByteArray& out) const;
    void addWeightedColor(int colorIdx, double weight, double& r, double& g, double& b, double& w, double& platW) const;
    void setStatus(const QString& text);
    void sendWsSyncState(const QVariantMap& partial = QVariantMap());
    void saveCustomScenesJson();
    bool ensureCustomBank();
    void applyStateSnapshot(const QVariantMap& state);
    void syncToggleControls();
    QVariantMap currentSnapshot() const;
    QString trackPathForDeck(int deck1Based) const;
    void applyDeckScene(int deck1Based);
    void updateOnAirDeck(bool anyDeckPlaying);
    // Evaluates one motor axis (pan/tilt1/tilt2) at the current tick. Returns DMX value 0..255.
    double computeAxisValue(
            const QString& prefix,
            int axisIdx,
            double beatsAdvance,
            double unitsPerDeg,
            double fallbackCenter,
            bool advance,
            double& phaseRef,
            double* pCycleBeats) const;
    double resolveAxisCenter(const QString& prefix, int axisIdx, double fallback) const;
    static double normalizeUnit(double v);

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
    QStringList m_sceneCategories;

    QHash<int, DmxFunction> m_functionsById;
    QList<DmxFunction> m_playableFunctions;
    int m_activeSceneIndex = -1;
    int m_chaserStepIndex = 0;
    qint64 m_lastStepMs = 0;

    bool m_blackout = false;
    bool m_strobe = false;
    bool m_autoBpm = true;
    double m_masterDimmer = 1.0;
    bool m_tricolorEq = false;
    bool m_motorActive = false;
    bool m_slaveMode = false;

    // Independent 3-axis motor phases & robot latched values
    double m_panPhase = 0.0;
    double m_tilt1Phase = 0.0;
    double m_tilt2Phase = 0.0;
    int m_panRobotVal = 128;
    int m_tilt1RobotVal = 64;
    int m_tilt2RobotVal = 64;
    int m_panBeatCount = 0;
    int m_tilt1BeatCount = 0;
    int m_tilt2BeatCount = 0;
    int m_lastFrozenPan = 128;
    int m_lastFrozenTilt1 = 64;
    int m_lastFrozenTilt2 = 64;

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
    double m_liveEqLow = 0.0;
    double m_liveEqMid = 0.0;
    double m_liveEqHigh = 0.0;
    int m_livePriorityLevel = 1;
    QString m_liveWinnerSummary = QStringLiteral("LISTO");
    int m_onAirDeck = 1;

    // Rack state & venue targets
    QVariantMap m_lightingState;
    QVariantMap m_venueTargets;
    QString m_trackAssignStatus;
    int m_beatCounter = 0;
    int m_beatColorCursor = 0;
    bool m_prevBeatActive = false;
    qint64 m_beatFlashUntilMs = 0;
    qint64 m_lastMusicPlayingMs = 0;
    double m_vuEnvFast = 0.0;
    double m_vuEnvSlow = 0.0;
    double m_fxTailEnv = 0.0;
    double m_fxSweepPhase = 0.0;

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

    // Mixxx engine controls (MIDI Learn)
    std::unique_ptr<ControlPushButton> m_pBlackoutControl;
    std::unique_ptr<ControlPushButton> m_pStrobeControl;
    std::unique_ptr<ControlPushButton> m_pAutoBpmControl;
    std::unique_ptr<ControlPushButton> m_pParkMotorsControl;
    std::unique_ptr<ControlPushButton> m_pCaptureSceneControl;
    std::unique_ptr<ControlPushButton> m_pEqColorControl;
    std::unique_ptr<ControlPushButton> m_pDimEqControl;
    std::unique_ptr<ControlPushButton> m_pVolDimmerControl;
    std::unique_ptr<ControlPushButton> m_pBeatPulseControl;
    std::unique_ptr<ControlPushButton> m_pTiltLinkControl;
    std::unique_ptr<ControlPotmeter> m_pMasterDimmerControl;
    std::vector<std::unique_ptr<ControlPushButton>> m_sceneControls;

    // Engine telemetry proxies (Deck 1 & Deck 2 On Air)
    std::unique_ptr<ControlProxy> m_pMasterBpm;
    std::unique_ptr<ControlProxy> m_pCh2Bpm;
    std::unique_ptr<ControlProxy> m_pMainVu;
    std::unique_ptr<ControlProxy> m_pCrossfader;
    std::unique_ptr<ControlProxy> m_pCh1Volume;
    std::unique_ptr<ControlProxy> m_pCh2Volume;
    std::unique_ptr<ControlProxy> m_pCh1Play;
    std::unique_ptr<ControlProxy> m_pCh1Beat;
    std::unique_ptr<ControlProxy> m_pCh2Play;
    std::unique_ptr<ControlProxy> m_pCh2Beat;
    std::unique_ptr<ControlProxy> m_pCh1EqLow;
    std::unique_ptr<ControlProxy> m_pCh1EqMid;
    std::unique_ptr<ControlProxy> m_pCh1EqHigh;
    std::unique_ptr<ControlProxy> m_pCh2EqLow;
    std::unique_ptr<ControlProxy> m_pCh2EqMid;
    std::unique_ptr<ControlProxy> m_pCh2EqHigh;
    std::unique_ptr<ControlProxy> m_pCh1Filter;
    std::unique_ptr<ControlProxy> m_pCh2Filter;
    std::vector<std::unique_ptr<ControlProxy>> m_fxUnitMix;
    std::vector<std::unique_ptr<ControlProxy>> m_fxUnitSuper;
    std::vector<std::unique_ptr<ControlProxy>> m_fxUnitEnabled;
    std::vector<std::unique_ptr<ControlProxy>> m_hotcueProxies;
    std::unique_ptr<ControlProxy> m_pCh1TrackLoaded;
    std::unique_ptr<ControlProxy> m_pCh2TrackLoaded;
    // Generic MIDI-Learn controls for every actionable rack button/slider ([DMX],*)
    std::vector<std::unique_ptr<ControlObject>> m_genericControls;
    std::vector<std::pair<ControlPushButton*, QString>> m_toggleMirrors;

    // Per-deck scene payloads loaded from track sidecar / MP3 tag (index 0 = Deck 1)
    QVariantMap m_deckScene[2];
    QString m_deckSceneSource[2];
    int m_lastAppliedDeck = 0;

    // Live FFT Spectrum Analyzer state
    DmxSpectrumAnalyzer m_spectrumAnalyzer;
    QVariantList m_spectrumBars;
    bool m_spectrumPopupOpen = false;
    QVariantMap m_eqBandsConfig;
    int m_eqSpecRequestBand = 0;
};

} // namespace qml
} // namespace mixxx
