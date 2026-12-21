#pragma once

#include <QObject>
#include <QVector>
#include <vector>

#include "analyzer/plugins/analyzerplugin.h"

namespace mixxx {

/// Beat & downbeat tracker powered by Beat This! (beat_this_small0.onnx + logmel.onnx)
/// running on ONNX Runtime. Detects true musical Tiempo 1 (downbeats) even on old,
/// live, or variable-tempo recordings (salsa, funk, disco, classic rock).
/// Falls back to AnalyzerQueenMaryBeats automatically if ONNX models are unavailable.
class AnalyzerBeatThis : public AnalyzerBeatsPlugin {
  public:
    static constexpr const char* kPluginId = "beat-this-small:0";

    static AnalyzerPluginInfo pluginInfo() {
        return AnalyzerPluginInfo(
                kPluginId,
                QObject::tr("IA BeatThis Small (Tiempo 1 + BPM variable)"),
                QObject::tr("Beat This! ONNX neural beat and downbeat tracker"),
                true);
    }

    AnalyzerBeatThis();
    ~AnalyzerBeatThis() override = default;

    AnalyzerPluginInfo info() const override {
        return pluginInfo();
    }

    bool initialize(mixxx::audio::SampleRate sampleRate) override;
    bool processSamples(const CSAMPLE* pIn, SINT iLen) override;
    bool finalize() override;

    bool supportsBeatTracking() const override {
        return true;
    }

    QVector<mixxx::audio::FramePos> getBeats() const override {
        return m_resultBeats;
    }

    /// True if neural downbeat phase alignment succeeded on the last run.
    bool usedDownbeatModel() const {
        return m_usedNeuralModel;
    }

    /// Returns the detected downbeat (Tiempo 1) positions in original sample rate frames.
    QVector<mixxx::audio::FramePos> getDownbeats() const {
        return m_resultDownbeats;
    }

  private:
    bool runOnnxInference();
    void runQueenMaryFallback();

    mixxx::audio::SampleRate m_sampleRate;
    double m_resamplePos;
    std::vector<float> m_monoAudio22k;
    QVector<mixxx::audio::FramePos> m_resultBeats;
    QVector<mixxx::audio::FramePos> m_resultDownbeats;
    bool m_usedNeuralModel;
};

} // namespace mixxx
