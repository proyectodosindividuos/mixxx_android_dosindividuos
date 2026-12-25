#include "soundio/soundmanagerandroid.h"

#include <QCoreApplication>
#include <QJniObject>
#include <QTimer>
#include <algorithm>

#include "control/controlobject.h"
#include "controllers/android.h"
#include "moc_soundmanagerandroid.cpp"
#include "soundio/portaudioenumerator.h"
#include "soundio/soundmanager.h"
#ifdef __ANDROID_USB_AUDIO__
#include "soundio/androidusbaudiodevice.h"
#include "soundio/sounddeviceandroidusb.h"
#endif

const ConfigKey SoundManagerAndroid::kUsbDirectModeKey =
        ConfigKey(QStringLiteral("[Soundcard]"), QStringLiteral("AndroidUsbDirectMode"));
const ConfigKey SoundManagerAndroid::kAutoRouteControllerKey =
        ConfigKey(QStringLiteral("[Soundcard]"), QStringLiteral("AndroidAutoRouteController"));

namespace {

bool isConfiguredOutput(const SoundManagerConfig& config, const SoundDevicePointer& pDevice) {
    return config.getOutputs().contains(pDevice->getDeviceId());
}

} // namespace

SoundManagerAndroid::SoundManagerAndroid(SoundManager* pSoundManager)
        : QObject(pSoundManager),
          m_pSoundManager(pSoundManager) {
    SoundManagerConfig& config = m_pSoundManager->m_config;
    if (config.getOutputs().isEmpty()) {
        config.loadDefaults(m_pSoundManager,
                SoundManagerConfig::API | SoundManagerConfig::DEVICES |
                        SoundManagerConfig::OTHER);
        config.writeToDisk();
    }

#ifdef __ANDROID_USB_AUDIO__
    // USB sound cards driven by Mixxx can be plugged in and out at any time
    m_pUsbTimer = new QTimer(this);
    m_pUsbTimer->setSingleShot(true);
    m_pUsbTimer->setInterval(1000);
    connect(m_pUsbTimer,
            &QTimer::timeout,
            this,
            &SoundManagerAndroid::slotUsbDevicesChanged);
    m_usbListenerId = mixxx::android::addDevicesChangedListener([this]() {
        QMetaObject::invokeMethod(
                this, [this]() { m_pUsbTimer->start(); }, Qt::QueuedConnection);
    });
#endif

    m_pAudioTimer = new QTimer(this);
    m_pAudioTimer->setSingleShot(true);
    m_pAudioTimer->setInterval(800);
    connect(m_pAudioTimer,
            &QTimer::timeout,
            this,
            &SoundManagerAndroid::slotAudioDevicesChanged);
    m_audioListenerId = mixxx::android::addAudioDevicesChangedListener([this]() {
        QMetaObject::invokeMethod(
                this, [this]() { m_pAudioTimer->start(); }, Qt::QueuedConnection);
    });
    QNativeInterface::QAndroidApplication::runOnAndroidMainThread([]() {
        QJniObject context = QNativeInterface::QAndroidApplication::context();
        QJniObject::callStaticMethod<void>("org/mixxx/AudioHelper",
                "registerAudioDeviceCallback",
                "(Landroid/content/Context;)V",
                context.object<jobject>());
    });
}

SoundManagerAndroid::~SoundManagerAndroid() {
    mixxx::android::removeAudioDevicesChangedListener(m_audioListenerId);
#ifdef __ANDROID_USB_AUDIO__
    mixxx::android::removeDevicesChangedListener(m_usbListenerId);
#endif
}

void SoundManagerAndroid::slotAudioDevicesChanged() {
    SoundManagerConfig& config = m_pSoundManager->m_config;
    for (const auto& pDevice : m_pSoundManager->m_pEnumerator->queryDevices()) {
        if (!pDevice || !isConfiguredOutput(config, pDevice)) {
            continue;
        }
        const QString name = pDevice->getDisplayName();
        const bool isUsb = name.endsWith(QStringLiteral(": USB")) ||
                name.contains(QStringLiteral("Direct USB"), Qt::CaseInsensitive)
#ifdef __ANDROID_USB_AUDIO__
                || dynamic_cast<const SoundDeviceAndroidUsb*>(pDevice.data()) != nullptr
#endif
                ;
        if (isUsb) {
            return;
        }
        // When Android's native system default output (deviceId = 0) is already active,
        // Android routes live between Bluetooth A2DP, wired, and speaker without closing
        // the stream. Do NOT tear down the stream or block the UI thread with setupDevices().
        if (name.contains(QStringLiteral("Sistema Android: Predeterminado"), Qt::CaseInsensitive)) {
            qInfo() << "System default Oboe output already active; letting Android route Bluetooth live";
            return;
        }
    }

    qInfo() << "Bluetooth/wired audio route changed, refreshing Android audio devices";
    m_pSoundManager->clearAndQueryDevices();
    if (autoRouteBluetoothOrFallback()) {
        m_pSoundManager->setupDevices();
    }
}

void SoundManagerAndroid::slotUsbDevicesChanged() {
#ifdef __ANDROID_USB_AUDIO__
    auto* pEnumerator = dynamic_cast<PortAudioEnumerator*>(m_pSoundManager->m_pEnumerator.get());
    if (!pEnumerator) {
        return;
    }
    std::vector<SoundDevicePointer> removed;
    if (pEnumerator->refreshAndroidUsbDevices(&removed, false)) {
        qInfo() << "USB sound cards changed, reconfiguring the audio devices";
    } else if (pEnumerator->androidUsbOutputFailed()) {
        qWarning() << "The output of a USB sound card stopped, setting the audio devices up again";
    } else {
        return;
    }
    for (const auto& pDevice : removed) {
        // [AI-GENERATED DISCLAIMER START: Autonomously generated by an AI agent]
        if (const auto* pUsb = dynamic_cast<const SoundDeviceAndroidUsb*>(pDevice.data());
                pUsb && pUsb->usbDevice()) {
            pUsb->usbDevice()->flushLogs();
        }
        // [AI-GENERATED DISCLAIMER END: Autonomously generated by an AI agent]
        if (pDevice->isOpen()) {
            pDevice->close();
        }
    }
    // Flush logs for active USB devices outside the real-time USB audio thread.
    for (const auto& pDevice : mixxx::androidusb::AndroidUsbAudioDevice::devices()) {
        if (pDevice) {
            pDevice->flushLogs();
        }
    }
    const bool sleepAfterClosing = false;
    m_pSoundManager->closeDevices(sleepAfterClosing);
    m_pSoundManager->setupDevices();
    emit m_pSoundManager->devicesUpdated();
#endif
}

void SoundManagerAndroid::autoRouteToController() {
    if (!m_pSoundManager->m_pConfig->getValue(kAutoRouteControllerKey, true)) {
        return;
    }
    SoundManagerConfig& config = m_pSoundManager->m_config;
    const auto devices = m_pSoundManager->m_pEnumerator->queryDevices();

    auto isUsbCandidate = [](const SoundDevicePointer& pDevice) {
        const QString name = pDevice->getDisplayName();
        return name.endsWith(QStringLiteral(": USB")) ||
                name.contains(QStringLiteral("Direct USB"), Qt::CaseInsensitive) ||
#ifdef __ANDROID_USB_AUDIO__
                dynamic_cast<const SoundDeviceAndroidUsb*>(pDevice.data()) != nullptr;
#else
                false;
#endif
    };

    SoundDevicePointer pScratch;
    SoundDevicePointer pController;
    for (const auto& pDevice : devices) {
        if (!isUsbCandidate(pDevice)) {
            continue;
        }
        const QString name = pDevice->getDisplayName();
        if (name.contains(QStringLiteral("numark"), Qt::CaseInsensitive) &&
                name.contains(QStringLiteral("scratch"), Qt::CaseInsensitive)) {
            if (!pScratch || pDevice->getNumInputChannels() > pScratch->getNumInputChannels()) {
                pScratch = pDevice;
            }
        }
        if (pDevice->getNumOutputChannels() >= 4 &&
                (!pController ||
                        pDevice->getNumOutputChannels() > pController->getNumOutputChannels())) {
            pController = pDevice;
        }
    }

    // Prioritize Numark Scratch: auto-configure External Mixer outputs (Deck 1/2) + DVS REL inputs (48 kHz)
    if (pScratch) {
        const bool alreadyOut = isConfiguredOutput(config, pScratch);
        const bool hasVinylIn = !config.getInputs().isEmpty();
        if (!alreadyOut || !hasVinylIn) {
            qInfo() << "Numark Scratch detected, auto-configuring External Mixer (Deck 1/2) & DVS (REL, 48 kHz) on"
                    << pScratch->getDisplayName();
            config.clearOutputs();
            if (pScratch->getNumOutputChannels() >= 4) {
                config.addOutput(pScratch->getDeviceId(),
                        AudioOutput(AudioPathType::Deck, 0, mixxx::audio::ChannelCount::stereo(), 0));
                config.addOutput(pScratch->getDeviceId(),
                        AudioOutput(AudioPathType::Deck, 2, mixxx::audio::ChannelCount::stereo(), 1));
            } else {
                config.addOutput(pScratch->getDeviceId(),
                        AudioOutput(AudioPathType::Main, 0, mixxx::audio::ChannelCount::stereo(), 0));
            }
            if (pScratch->getNumInputChannels() >= 2) {
                config.clearInputs();
                config.addInput(pScratch->getDeviceId(),
                        AudioInput(AudioPathType::VinylControl, 0, mixxx::audio::ChannelCount::stereo(), 0));
                if (pScratch->getNumInputChannels() >= 4) {
                    config.addInput(pScratch->getDeviceId(),
                            AudioInput(AudioPathType::VinylControl, 2, mixxx::audio::ChannelCount::stereo(), 1));
                }
            }
            config.setSampleRate(mixxx::audio::SampleRate(48000));
            ControlObject::set(ConfigKey(QStringLiteral("[Master]"), QStringLiteral("headSplit")), 0.0);
            for (int d = 1; d <= 2; ++d) {
                const QString group = QStringLiteral("[Channel%1]").arg(d);
                m_pSoundManager->m_pConfig->set(
                        ConfigKey(group, QStringLiteral("vinylcontrol_vinyl_type")),
                        ConfigValue(QStringLiteral("Serato CV02 Vinyl, Side A")));
                m_pSoundManager->m_pConfig->set(
                        ConfigKey(group, QStringLiteral("vinylcontrol_speed_type")),
                        ConfigValue(QStringLiteral("33.3")));
                ControlObject::set(ConfigKey(group, QStringLiteral("vinylcontrol_mode")), 1.0); // REL
                ControlObject::set(ConfigKey(group, QStringLiteral("vinylcontrol_enabled")), 0.0); // Manual DVS ON
            }
            config.writeToDisk();
        }
        return;
    }

    // If Numark Scratch is already configured, keep audio on it (e.g. when Reloop Ready is added for Decks 3-4)
    for (const auto& pDevice : devices) {
        const QString name = pDevice->getDisplayName();
        if (name.contains(QStringLiteral("numark"), Qt::CaseInsensitive) &&
                name.contains(QStringLiteral("scratch"), Qt::CaseInsensitive) &&
                isConfiguredOutput(config, pDevice)) {
            return;
        }
    }

    if (!pController) {
        return;
    }
    if (isConfiguredOutput(config, pController)) {
        const AudioOutput headphones(
                AudioPathType::Headphones, 2, mixxx::audio::ChannelCount::stereo(), 0);
        bool hasMain = false;
        bool canComplete = true;
        const auto outputs = config.getOutputs();
        for (auto it = outputs.constBegin(); it != outputs.constEnd(); ++it) {
            const bool onController = it.key() == pController->getDeviceId();
            hasMain = hasMain || (onController && it.value().getType() == AudioPathType::Main);
            if (!onController || it.value().getType() == AudioPathType::Headphones ||
                    it.value().getType() == AudioPathType::Deck ||
                    it.value().getType() == AudioPathType::Bus ||
                    it.value().channelsClash(headphones)) {
                canComplete = false;
            }
        }
        if (hasMain && canComplete) {
            qInfo() << "Adding Headphones on channels 3-4 of"
                    << pController->getDisplayName()
                    << "(Main was routed there without cue)";
            config.addOutput(pController->getDeviceId(), headphones);
            ControlObject::set(
                    ConfigKey(QStringLiteral("[Master]"), QStringLiteral("headSplit")), 0.0);
            config.writeToDisk();
        }
        return;
    }

    qInfo() << "DJ controller sound card detected, routing Main to channels 1-2 "
               "and Headphones to channels 3-4 of"
            << pController->getDisplayName();
    config.clearOutputs();
    config.addOutput(pController->getDeviceId(),
            AudioOutput(AudioPathType::Main, 0, mixxx::audio::ChannelCount::stereo(), 0));
    config.addOutput(pController->getDeviceId(),
            AudioOutput(AudioPathType::Headphones, 2, mixxx::audio::ChannelCount::stereo(), 0));
    // Play at the controller's own rate to avoid resampling
    const auto sampleRate = pController->getDefaultSampleRate();
    if (sampleRate.isValid()) {
        config.setSampleRate(sampleRate);
    }
    // The cable splitter preset is not used with a controller
    ControlObject::set(ConfigKey(QStringLiteral("[Master]"), QStringLiteral("headSplit")), 0.0);
    config.writeToDisk();
}

void SoundManagerAndroid::prepareSetup() {
    SoundManagerConfig& config = m_pSoundManager->m_config;
    if (config.getOutputs().isEmpty()) {
        qWarning() << "SoundManager on Android: No outputs configured in "
                      "SoundManagerConfig. Loading defaults...";
        config.loadDefaults(m_pSoundManager,
                SoundManagerConfig::API | SoundManagerConfig::DEVICES |
                        SoundManagerConfig::OTHER);
        config.writeToDisk();
    }
    autoRouteToController();
    autoRouteBluetoothOrFallback();
#ifdef __ANDROID_USB_AUDIO__
    // A USB sound card driven directly by Mixxx only plays at the rates it
    // supports (e.g. 44.1 kHz for the DDJ-400), there is no resampling
    // Only the sound card that drives the engine (the one with the main
    // output, or else the first one): the others resample, and with two of
    // them, each one used to set its own rate in turn
    SoundDevicePointer pClockDevice;
    for (const auto& pDevice : m_pSoundManager->m_pEnumerator->queryDevices()) {
        if (!dynamic_cast<const SoundDeviceAndroidUsb*>(pDevice.data()) ||
                !isConfiguredOutput(config, pDevice)) {
            continue;
        }
        const auto outputs = config.getOutputs().values(pDevice->getDeviceId());
        const bool hasMain = std::any_of(outputs.begin(), outputs.end(), [](const auto& output) {
            return output.getType() == AudioPathType::Main;
        });
        if (hasMain) {
            pClockDevice = pDevice;
            break;
        }
        if (!pClockDevice) {
            pClockDevice = pDevice;
        }
    }
    if (pClockDevice) {
        const auto* pUsbDevice = static_cast<const SoundDeviceAndroidUsb*>(pClockDevice.data());
        const int sampleRate = static_cast<int>(config.getSampleRate().value());
        if (!pUsbDevice->usbDevice()->outputFormat().supportsRate(sampleRate) ||
                !pUsbDevice->usbDevice()->sampleRates().contains(sampleRate)) {
            qInfo() << pClockDevice->getDisplayName() << "doesn't support" << sampleRate
                    << "Hz, using" << pClockDevice->getDefaultSampleRate();
            config.setSampleRate(pClockDevice->getDefaultSampleRate());
        }
        SoundDeviceAndroidUsb::recordDiagnosticError(
                pClockDevice->getDisplayName(),
                QStringLiteral("prepareSetup OK (%1 Hz, inCfg=%2, outCfg=%3) -> abriendo...")
                        .arg(static_cast<int>(config.getSampleRate().value()))
                        .arg(config.getInputs().size())
                        .arg(config.getOutputs().size()));
    } else {
        int usbFound = 0;
        QString firstUsbName;
        bool idMatched = false;
        for (const auto& pDevice : m_pSoundManager->m_pEnumerator->queryDevices()) {
            if (const auto* pUsb = dynamic_cast<const SoundDeviceAndroidUsb*>(pDevice.data())) {
                ++usbFound;
                if (firstUsbName.isEmpty()) {
                    firstUsbName = pUsb->getDisplayName();
                }
                if (config.getInputs().contains(pUsb->getDeviceId()) ||
                        config.getOutputs().contains(pUsb->getDeviceId())) {
                    idMatched = true;
                }
            }
        }
        const int directMode = m_pSoundManager->m_pConfig->getValue(kUsbDirectModeKey, 0);
        if (usbFound == 0) {
            SoundDeviceAndroidUsb::recordDiagnosticError(
                    QStringLiteral("USB Directo (0 encontrados)"),
                    QStringLiteral("scan() sin dispositivos USB directos (DirectMode=%1, reg=%2, inCfg=%3, outCfg=%4)")
                            .arg(directMode)
                            .arg(mixxx::androidusb::AndroidUsbAudioDevice::devices().size())
                            .arg(config.getInputs().size())
                            .arg(config.getOutputs().size()));
        } else if (!idMatched) {
            SoundDeviceAndroidUsb::recordDiagnosticError(
                    firstUsbName,
                    QStringLiteral("DeviceId no coincide con config (inCfg=%1, outCfg=%2)")
                            .arg(config.getInputs().size())
                            .arg(config.getOutputs().size()));
        }
    }
#endif
}

bool SoundManagerAndroid::skipFailedDevice(
        const SoundDevicePointer& pDevice, SoundDevicePointer* pMainClockRef) {
    // Never end up without any sound: skip the device and let
    // openFallbackOutput() open another one
    qWarning() << "Unable to open" << pDevice->getDisplayName() << ":" << pDevice->getError();
#ifdef __ANDROID_USB_AUDIO__
    SoundDeviceAndroidUsb::recordDiagnosticError(
            pDevice->getDisplayName(),
            QStringLiteral("Error al abrir: %1").arg(pDevice->getError()));
#endif
    if (*pMainClockRef == pDevice) {
        pMainClockRef->clear();
    }
    return true;
}

void SoundManagerAndroid::finishSetup(const std::vector<SoundDevicePointer>& devices,
        SoundDevicePointer* pMainClockRef,
        int* pOutputDevicesOpened,
        QSet<SoundDeviceId>* pDevicesNotFound) {
#ifdef __ANDROID_USB_AUDIO__
    const SoundManagerConfig& cfgCheck = m_pSoundManager->m_config;
    for (const auto& pDevice : devices) {
        if (const auto* pUsb = dynamic_cast<const SoundDeviceAndroidUsb*>(pDevice.data())) {
            if (!pUsb->isOpen()) {
                const bool inCfg = cfgCheck.getInputs().contains(pUsb->getDeviceId());
                const bool outCfg = cfgCheck.getOutputs().contains(pUsb->getDeviceId());
                const QString notFoundTag = (pDevicesNotFound && pDevicesNotFound->contains(pUsb->getDeviceId()))
                        ? QStringLiteral("notFound")
                        : QStringLiteral("ok");
                SoundDeviceAndroidUsb::recordDiagnosticError(
                        pUsb->getDisplayName(),
                        QStringLiteral("No se abrió en setupDevices (inCfg=%1, outCfg=%2, list=%3, err=%4)")
                                .arg(inCfg)
                                .arg(outCfg)
                                .arg(notFoundTag)
                                .arg(pUsb->getError()));
            }
            break;
        }
    }
#endif
    openFallbackOutput(devices, pMainClockRef, pOutputDevicesOpened, pDevicesNotFound);

    // Android attenuates USB sound cards with the media volume. DJ
    // controllers have their own level knobs, so play at full scale.
    const SoundManagerConfig& config = m_pSoundManager->m_config;
    for (const auto& pDevice : devices) {
        if (isConfiguredOutput(config, pDevice) &&
                pDevice->getDisplayName().endsWith(QStringLiteral(": USB"))) {
            QNativeInterface::QAndroidApplication::runOnAndroidMainThread([]() {
                QJniObject context = QNativeInterface::QAndroidApplication::context();
                QJniObject::callStaticMethod<jboolean>("org/mixxx/AudioHelper",
                        "maximizeMediaVolumeForUsb",
                        "(Landroid/content/Context;)Z",
                        context.object<jobject>());
            });
            break;
        }
    }
}

void SoundManagerAndroid::openFallbackOutput(const std::vector<SoundDevicePointer>& devices,
        SoundDevicePointer* pMainClockRef,
        int* pOutputDevicesOpened,
        QSet<SoundDeviceId>* pDevicesNotFound) {
    const SoundManagerConfig& config = m_pSoundManager->m_config;
    if (*pMainClockRef && (*pMainClockRef)->isOpen()) {
        // Something drives the engine (Main, a deck, or the splitter
        // Headphones output). Checking only "some configured output is
        // open" was not enough: in hybrid mode the Headphones card can
        // open while Main fails, leaving no clock reference, an engine
        // that never runs and total silence.
        return;
    }

    qWarning() << "SoundManager on Android: No clock reference output opened! "
                  "Forcing first available output device...";
    SoundDevicePointer bluetoothDevice;
    SoundDevicePointer wiredDevice;
    SoundDevicePointer speakerDevice;
    SoundDevicePointer otherOboeDevice;
    SoundDevicePointer otherDevice;
    for (const auto& pDevice : devices) {
        if (!pDevice || pDevice->isOpen() || isConfiguredOutput(config, pDevice) ||
                pDevice->getNumOutputChannels() <= 0 ||
                pDevice->getDeviceId().name == kNetworkDeviceInternalName) {
            continue;
        }
        const QString name = pDevice->getDisplayName();
        if (name.contains(QStringLiteral("earpiece"), Qt::CaseInsensitive)) {
            continue;
        }
        if (pDevice->getHostAPI().contains(QStringLiteral("Oboe"), Qt::CaseInsensitive)) {
            if (!bluetoothDevice &&
                    (name.endsWith(QStringLiteral(": Bluetooth")) ||
                            name.contains(QStringLiteral("Bluetooth"), Qt::CaseInsensitive))) {
                bluetoothDevice = pDevice;
            } else if (!wiredDevice && name.contains(QStringLiteral("Wired"), Qt::CaseInsensitive)) {
                wiredDevice = pDevice;
            } else if (!speakerDevice &&
                    (name.contains(QStringLiteral("Speaker"), Qt::CaseInsensitive) ||
                            name.contains(QStringLiteral("Altavoz"), Qt::CaseInsensitive))) {
                speakerDevice = pDevice;
            } else if (!otherOboeDevice) {
                otherOboeDevice = pDevice;
            }
        } else if (!otherDevice) {
            otherDevice = pDevice;
        }
    }

    QList<SoundDevicePointer> candidates;
    for (const auto& pCandidate :
            {bluetoothDevice, wiredDevice, speakerDevice, otherOboeDevice, otherDevice}) {
        if (pCandidate && !candidates.contains(pCandidate)) {
            candidates.append(pCandidate);
        }
    }
    if (candidates.isEmpty()) {
        return;
    }

    for (const auto& targetDevice : candidates) {
        const auto channelCount = targetDevice->getNumOutputChannels() >= 2
                ? mixxx::audio::ChannelCount::stereo()
                : mixxx::audio::ChannelCount::mono();
        AudioOutput forcedOut(AudioPathType::Main, 0, channelCount, 0);
        auto pSource = m_pSoundManager->m_registeredSources.value(forcedOut);
        const CSAMPLE* pBuffer = pSource ? pSource->buffer(forcedOut).data() : nullptr;
        if (!pBuffer) {
            continue;
        }
        targetDevice->clearOutputs();
        AudioOutputBuffer aob(forcedOut, pBuffer);
        targetDevice->addOutput(aob);
        const auto preferredRate = targetDevice->getDefaultSampleRate().isValid()
                ? targetDevice->getDefaultSampleRate()
                : config.getSampleRate();
        targetDevice->setSampleRate(preferredRate);
        targetDevice->setConfigFramesPerBuffer(config.getFramesPerBuffer());
        SoundDeviceStatus openStatus = targetDevice->open(true, config.getSyncBuffers());
        if (openStatus != SoundDeviceStatus::Ok && preferredRate != config.getSampleRate()) {
            targetDevice->setSampleRate(config.getSampleRate());
            openStatus = targetDevice->open(true, config.getSyncBuffers());
        }
        if (openStatus == SoundDeviceStatus::Ok) {
            *pMainClockRef = targetDevice;
            ++*pOutputDevicesOpened;
            pDevicesNotFound->remove(targetDevice->getDeviceId());
            // Not saved to the configuration on purpose: the configured device
            // (e.g. a DJ controller that isn't plugged in yet) must be used
            // again next time.
            qInfo() << "Successfully opened fallback Android audio device:"
                    << targetDevice->getDisplayName();
            return;
        }
        targetDevice->clearOutputs();
    }
}

bool SoundManagerAndroid::autoRouteBluetoothOrFallback() {
    SoundManagerConfig& config = m_pSoundManager->m_config;
    const auto devices = m_pSoundManager->m_pEnumerator->queryDevices();

    bool configuredPresent = false;
    bool configuredIsSpeaker = false;
    for (const auto& pDevice : devices) {
        if (!pDevice || pDevice->getNumOutputChannels() <= 0 ||
                !isConfiguredOutput(config, pDevice)) {
            continue;
        }
        const QString name = pDevice->getDisplayName();
        if (name.endsWith(QStringLiteral(": USB")) ||
                name.contains(QStringLiteral("Direct USB"), Qt::CaseInsensitive)
#ifdef __ANDROID_USB_AUDIO__
                || dynamic_cast<const SoundDeviceAndroidUsb*>(pDevice.data()) != nullptr
#endif
        ) {
            return false;
        }
        configuredPresent = true;
        if (name.contains(QStringLiteral("Speaker"), Qt::CaseInsensitive) ||
                name.contains(QStringLiteral("Altavoz"), Qt::CaseInsensitive)) {
            configuredIsSpeaker = true;
        }
    }

    SoundDevicePointer pSystemDefault;
    SoundDevicePointer pBluetooth;
    SoundDevicePointer pWired;
    SoundDevicePointer pSpeaker;
    for (const auto& pDevice : devices) {
        if (!pDevice || pDevice->getNumOutputChannels() <= 0 ||
                pDevice->getDeviceId().name == kNetworkDeviceInternalName ||
                !pDevice->getHostAPI().contains(QStringLiteral("Oboe"), Qt::CaseInsensitive)) {
            continue;
        }
        const QString name = pDevice->getDisplayName();
        if (name.contains(QStringLiteral("earpiece"), Qt::CaseInsensitive)) {
            continue;
        }
        if (!pSystemDefault &&
                name.contains(QStringLiteral("Sistema Android: Predeterminado"), Qt::CaseInsensitive)) {
            pSystemDefault = pDevice;
        } else if (!pBluetooth && name.contains(QStringLiteral("Bluetooth"), Qt::CaseInsensitive)) {
            pBluetooth = pDevice;
        } else if (!pWired && name.contains(QStringLiteral("Wired"), Qt::CaseInsensitive)) {
            pWired = pDevice;
        } else if (!pSpeaker &&
                (name.contains(QStringLiteral("Speaker"), Qt::CaseInsensitive) ||
                        name.contains(QStringLiteral("Altavoz"), Qt::CaseInsensitive))) {
            pSpeaker = pDevice;
        }
    }

    SoundDevicePointer pTarget;
    // Prefer Android's native system default output (deviceId = 0) when no USB DJ interface
    // is configured, so AAudio routes seamlessly between Bluetooth A2DP, wired, and speaker.
    if (pSystemDefault && (!configuredPresent || configuredIsSpeaker)) {
        pTarget = pSystemDefault;
    } else if (pBluetooth && (!configuredPresent || configuredIsSpeaker)) {
        pTarget = pBluetooth;
    } else if (!configuredPresent) {
        pTarget = pSystemDefault ? pSystemDefault : (pWired ? pWired : pSpeaker);
    }

    if (!pTarget || isConfiguredOutput(config, pTarget)) {
        return false;
    }

    qInfo() << "Auto-routing Android Main output to" << pTarget->getDisplayName();
    config.clearOutputs();
    const auto channelCount = pTarget->getNumOutputChannels() >= 2
            ? mixxx::audio::ChannelCount::stereo()
            : mixxx::audio::ChannelCount::mono();
    config.addOutput(pTarget->getDeviceId(),
            AudioOutput(AudioPathType::Main, 0, channelCount, 0));
    const auto sampleRate = pTarget->getDefaultSampleRate();
    if (sampleRate.isValid()) {
        config.setSampleRate(sampleRate);
    }
    config.writeToDisk();
    return true;
}
