#include "analyzer/plugins/analyzerbeatthis.h"

#include <QByteArray>
#include <QFile>
#include <QtDebug>
#include <algorithm>
#include <cmath>
#include <cstring>
#include <string>
#include <vector>

#include "analyzer/plugins/analyzerqueenmarybeats.h"

#if defined(__STEM_SEPARATION__) && defined(Q_OS_ANDROID)
#include "stems/onnxruntimeloader.h"
#define MIXXX_HAS_BEAT_THIS_ONNX 1
#endif

namespace mixxx {
namespace {

constexpr double kTargetSampleRate = 22050.0;
constexpr double kFramesPerSecond = 50.0; // beat_this mel spectrogram hop = 441 @ 22.05kHz
constexpr size_t kMelBins = 128;
constexpr size_t kChunkFrames = 1500;   // 30 s per inference chunk
constexpr size_t kOverlapFrames = 250;  // 5 s overlap on each side to avoid edge artifacts
constexpr size_t kMaxSamples22k = static_cast<size_t>(kTargetSampleRate * 60.0 * 15.0); // cap at 15 min

inline float sigmoid(float x) {
    if (x >= 0.0f) {
        const float z = std::exp(-x);
        return 1.0f / (1.0f + z);
    }
    const float z = std::exp(x);
    return z / (1.0f + z);
}

QByteArray readModelBytes(const QString& fileName) {
    const QStringList candidates = {
            QStringLiteral("assets:/models/beat_this/") + fileName,
            QStringLiteral(":/models/beat_this/") + fileName,
            QStringLiteral("res/models/beat_this/") + fileName,
    };
    for (const QString& path : candidates) {
        QFile f(path);
        if (f.open(QIODevice::ReadOnly)) {
            QByteArray data = f.readAll();
            if (!data.isEmpty()) {
                return data;
            }
        }
    }
    return {};
}

std::vector<int> pickPeaks(const std::vector<float>& probs,
        float threshold,
        int minDistanceFrames) {
    std::vector<int> peaks;
    const int n = static_cast<int>(probs.size());
    for (int i = 1; i + 1 < n; ++i) {
        const float p = probs[static_cast<size_t>(i)];
        if (p < threshold) {
            continue;
        }
        if (p < probs[static_cast<size_t>(i - 1)] || p < probs[static_cast<size_t>(i + 1)]) {
            continue;
        }
        if (!peaks.empty() && (i - peaks.back()) < minDistanceFrames) {
            if (p > probs[static_cast<size_t>(peaks.back())]) {
                peaks.back() = i;
            }
        } else {
            peaks.push_back(i);
        }
    }
    return peaks;
}

} // namespace

AnalyzerBeatThis::AnalyzerBeatThis()
        : m_resamplePos(0.0),
          m_usedNeuralModel(false) {
}

bool AnalyzerBeatThis::initialize(mixxx::audio::SampleRate sampleRate) {
    if (!sampleRate.isValid() || sampleRate.value() <= 0) {
        return false;
    }
    m_sampleRate = sampleRate;
    m_resamplePos = 0.0;
    m_monoAudio22k.clear();
    m_resultBeats.clear();
    m_resultDownbeats.clear();
    m_usedNeuralModel = false;
    // Reserve ~4 minutes of 22.05 kHz mono audio (~21 MB float) upfront
    m_monoAudio22k.reserve(static_cast<size_t>(kTargetSampleRate * 240.0));
    return true;
}

bool AnalyzerBeatThis::processSamples(const CSAMPLE* pIn, SINT iLen) {
    if (!pIn || iLen <= 0 || !m_sampleRate.isValid()) {
        return true;
    }
    if (m_monoAudio22k.size() >= kMaxSamples22k) {
        return true;
    }

    // Mixxx AnalyzerBeats passes interleaved stereo (2 channels) to plugins
    const SINT numFrames = iLen / 2;
    if (numFrames <= 0) {
        return true;
    }
    const double step = static_cast<double>(m_sampleRate.value()) / kTargetSampleRate;

    while (m_resamplePos < static_cast<double>(numFrames) &&
            m_monoAudio22k.size() < kMaxSamples22k) {
        const SINT idx0 = static_cast<SINT>(m_resamplePos);
        const SINT idx1 = std::min(idx0 + 1, numFrames - 1);
        const float frac = static_cast<float>(m_resamplePos - static_cast<double>(idx0));
        const float s0 = 0.5f * (pIn[idx0 * 2] + pIn[idx0 * 2 + 1]);
        const float s1 = 0.5f * (pIn[idx1 * 2] + pIn[idx1 * 2 + 1]);
        m_monoAudio22k.push_back(s0 + frac * (s1 - s0));
        m_resamplePos += step;
    }
    m_resamplePos -= static_cast<double>(numFrames);
    return true;
}

bool AnalyzerBeatThis::finalize() {
    m_resultBeats.clear();
    m_resultDownbeats.clear();
    m_usedNeuralModel = false;

    if (m_monoAudio22k.size() < static_cast<size_t>(kTargetSampleRate * 2.0)) {
        return false;
    }

    if (runOnnxInference() && m_resultBeats.size() >= 4) {
        m_usedNeuralModel = true;
        qDebug() << "AnalyzerBeatThis: detected" << m_resultBeats.size()
                 << "beats and" << m_resultDownbeats.size() << "downbeats (Tiempo 1).";
        return true;
    }

    qWarning() << "AnalyzerBeatThis: ONNX unavailable or insufficient beats; falling back to Queen Mary.";
    runQueenMaryFallback();
    return m_resultBeats.size() >= 4;
}

void AnalyzerBeatThis::runQueenMaryFallback() {
    AnalyzerQueenMaryBeats qm;
    if (!qm.initialize(mixxx::audio::SampleRate(static_cast<int>(kTargetSampleRate)))) {
        return;
    }
    // Feed mono buffer duplicated as stereo interleaved in 4096-frame blocks
    constexpr size_t kBlockFrames = 4096;
    std::vector<CSAMPLE> stereo(kBlockFrames * 2);
    size_t offset = 0;
    while (offset < m_monoAudio22k.size()) {
        const size_t n = std::min(kBlockFrames, m_monoAudio22k.size() - offset);
        for (size_t i = 0; i < n; ++i) {
            const CSAMPLE s = m_monoAudio22k[offset + i];
            stereo[i * 2] = s;
            stereo[i * 2 + 1] = s;
        }
        qm.processSamples(stereo.data(), static_cast<SINT>(n * 2));
        offset += n;
    }
    if (!qm.finalize()) {
        return;
    }
    const double scale = static_cast<double>(m_sampleRate.value()) / kTargetSampleRate;
    const auto qmBeats = qm.getBeats();
    m_resultBeats.reserve(qmBeats.size());
    for (const auto& pos : qmBeats) {
        if (pos.isValid()) {
            m_resultBeats.append(mixxx::audio::FramePos(pos.value() * scale));
        }
    }
}

bool AnalyzerBeatThis::runOnnxInference() {
#ifndef MIXXX_HAS_BEAT_THIS_ONNX
    return false;
#else
    const QString ortErr = mixxx::stems::initOnnxRuntime();
    if (!ortErr.isEmpty()) {
        qWarning() << "AnalyzerBeatThis: initOnnxRuntime failed:" << ortErr;
        return false;
    }

    const QByteArray logmelBytes = readModelBytes(QStringLiteral("logmel.onnx"));
    const QByteArray modelBytes = readModelBytes(QStringLiteral("beat_this_small0.onnx"));
    if (logmelBytes.isEmpty() || modelBytes.isEmpty()) {
        qWarning() << "AnalyzerBeatThis: missing ONNX model assets (logmel="
                   << logmelBytes.size() << "model=" << modelBytes.size() << ")";
        return false;
    }

    try {
        Ort::SessionOptions opts;
        opts.SetIntraOpNumThreads(2);
        opts.SetGraphOptimizationLevel(GraphOptimizationLevel::ORT_ENABLE_BASIC);
        Ort::MemoryInfo memInfo = Ort::MemoryInfo::CreateCpu(OrtArenaAllocator, OrtMemTypeDefault);
        Ort::AllocatorWithDefaultOptions allocator;

        // Stage 1: waveform [1, num_samples] -> logmel spectrogram [1, time_frames, 128]
        Ort::Session melSession(mixxx::stems::onnxRuntimeEnv(),
                logmelBytes.constData(),
                static_cast<size_t>(logmelBytes.size()),
                opts);

        auto melInName = melSession.GetInputNameAllocated(0, allocator);
        auto melOutName = melSession.GetOutputNameAllocated(0, allocator);
        const char* melInNames[] = {melInName.get()};
        const char* melOutNames[] = {melOutName.get()};

        const int64_t melShape[2] = {1, static_cast<int64_t>(m_monoAudio22k.size())};
        Ort::Value melInput = Ort::Value::CreateTensor<float>(
                memInfo,
                const_cast<float*>(m_monoAudio22k.data()),
                m_monoAudio22k.size(),
                melShape,
                2);

        auto melOutputs = melSession.Run(
                Ort::RunOptions{nullptr}, melInNames, &melInput, 1, melOutNames, 1);
        if (melOutputs.empty()) {
            return false;
        }
        const auto melInfo = melOutputs[0].GetTensorTypeAndShapeInfo();
        const auto melOutShape = melInfo.GetShape();
        size_t totalFrames = 0;
        if (melOutShape.size() == 2 && melOutShape[1] == static_cast<int64_t>(kMelBins)) {
            totalFrames = static_cast<size_t>(melOutShape[0]);
        } else if (melOutShape.size() == 3 && melOutShape[2] == static_cast<int64_t>(kMelBins)) {
            totalFrames = static_cast<size_t>(melOutShape[1]);
        } else {
            qWarning() << "AnalyzerBeatThis: unexpected logmel output shape size="
                       << melOutShape.size();
            return false;
        }
        const float* pMelData = melOutputs[0].GetTensorData<float>();
        if (totalFrames < 100 || !pMelData) {
            return false;
        }

        // Copy spectrogram out and release melSession to save RAM before Stage 2
        std::vector<float> spectrogram(pMelData, pMelData + (totalFrames * kMelBins));
        melOutputs.clear();

        // Stage 2: beat_this_small0.onnx in overlapping 30 s chunks
        Ort::Session beatSession(mixxx::stems::onnxRuntimeEnv(),
                modelBytes.constData(),
                static_cast<size_t>(modelBytes.size()),
                opts);

        auto beatInName = beatSession.GetInputNameAllocated(0, allocator);
        const size_t numOutputs = beatSession.GetOutputCount();
        if (numOutputs < 2) {
            return false;
        }
        auto outName0 = beatSession.GetOutputNameAllocated(0, allocator);
        auto outName1 = beatSession.GetOutputNameAllocated(1, allocator);
        const char* beatInNames[] = {beatInName.get()};
        const char* beatOutNames[] = {outName0.get(), outName1.get()};

        int beatOutIdx = 0;
        int downbeatOutIdx = 1;
        if (std::string(outName0.get()).find("downbeat") != std::string::npos) {
            downbeatOutIdx = 0;
            beatOutIdx = 1;
        }

        std::vector<float> beatProbs(totalFrames, 0.0f);
        std::vector<float> downbeatProbs(totalFrames, 0.0f);

        const size_t stride = kChunkFrames - (2 * kOverlapFrames);
        size_t start = 0;
        while (start < totalFrames) {
            const size_t end = std::min(start + kChunkFrames, totalFrames);
            const size_t len = end - start;
            const int64_t chunkShape[3] = {1, static_cast<int64_t>(len), static_cast<int64_t>(kMelBins)};
            Ort::Value chunkInput = Ort::Value::CreateTensor<float>(
                    memInfo,
                    spectrogram.data() + (start * kMelBins),
                    len * kMelBins,
                    chunkShape,
                    3);
            auto outputs = beatSession.Run(
                    Ort::RunOptions{nullptr}, beatInNames, &chunkInput, 1, beatOutNames, 2);
            const float* pBeatLogits = outputs[beatOutIdx].GetTensorData<float>();
            const float* pDownLogits = outputs[downbeatOutIdx].GetTensorData<float>();

            const size_t keepStart = (start == 0) ? 0 : kOverlapFrames;
            const size_t keepEnd = (end == totalFrames) ? len : (len - kOverlapFrames);
            for (size_t i = keepStart; i < keepEnd; ++i) {
                const size_t dst = start + i;
                beatProbs[dst] = sigmoid(pBeatLogits[i]);
                downbeatProbs[dst] = sigmoid(pDownLogits[i]);
            }
            if (end == totalFrames) {
                break;
            }
            start += stride;
        }

        // Peak-picking beats with sensitive threshold for live/vintage recordings (60s-90s)
        std::vector<int> beatFrames = pickPeaks(beatProbs, 0.22f, 9);
        if (beatFrames.size() < 8) {
            beatFrames = pickPeaks(beatProbs, 0.14f, 9);
        }
        const size_t rawBeatCount = beatFrames.size();
        const std::vector<int> downbeatFrames = pickPeaks(downbeatProbs, 0.28f, 35);

        if (beatFrames.size() < 4) {
            return false;
        }

        // Smart rhythmic gap-fill: compute median beat spacing and interpolate missed beats
        // when a gap is ~2x, ~3x, or ~4x the local median interval.
        std::vector<int> diffs;
        diffs.reserve(beatFrames.size());
        for (size_t i = 1; i < beatFrames.size(); ++i) {
            const int d = beatFrames[i] - beatFrames[i - 1];
            if (d >= 9 && d <= 100) {
                diffs.push_back(d);
            }
        }
        if (diffs.size() >= 6) {
            std::nth_element(diffs.begin(), diffs.begin() + diffs.size() / 2, diffs.end());
            const double medianDiff = static_cast<double>(diffs[diffs.size() / 2]);
            std::vector<int> filled;
            filled.reserve(beatFrames.size() + 32);
            filled.push_back(beatFrames[0]);
            for (size_t i = 1; i < beatFrames.size(); ++i) {
                const int prev = beatFrames[i - 1];
                const int cur = beatFrames[i];
                const double ratio = static_cast<double>(cur - prev) / medianDiff;
                if (ratio >= 1.75 && ratio <= 4.35) {
                    const int steps = static_cast<int>(std::round(ratio));
                    for (int s = 1; s < steps; ++s) {
                        filled.push_back(prev + static_cast<int>(std::round((cur - prev) * (static_cast<double>(s) / steps))));
                    }
                }
                filled.push_back(cur);
            }
            beatFrames.swap(filled);
        }

        // Align beat phase so the very first beat lands on the strongest 4/4 downbeat phase
        // (crucial for old/organic songs where Tiempo 1 is otherwise shifted to beat 2/3/4).
        int bestPhase = 0;
        double bestScore = -1.0;
        for (int phase = 0; phase < 4 && phase < static_cast<int>(beatFrames.size()); ++phase) {
            double score = 0.0;
            for (size_t i = static_cast<size_t>(phase); i < beatFrames.size(); i += 4) {
                score += downbeatProbs[static_cast<size_t>(beatFrames[i])];
            }
            if (score > bestScore) {
                bestScore = score;
                bestPhase = phase;
            }
        }
        // Only trim leading pickup beats if the best phase has clear neural confidence
        const size_t firstBeatIdx = (bestScore > 0.5) ? static_cast<size_t>(bestPhase) : 0;
        const double p0 = beatFrames.size() > 0 ? downbeatProbs[static_cast<size_t>(beatFrames[0])] : 0.0;
        const double p1 = beatFrames.size() > 1 ? downbeatProbs[static_cast<size_t>(beatFrames[1])] : 0.0;
        const double p2 = beatFrames.size() > 2 ? downbeatProbs[static_cast<size_t>(beatFrames[2])] : 0.0;
        const double p3 = beatFrames.size() > 3 ? downbeatProbs[static_cast<size_t>(beatFrames[3])] : 0.0;

        const double framesToSamples = static_cast<double>(m_sampleRate.value()) / kFramesPerSecond;
        // Compensate logmel center-frame offset so bars snap tightly to the leading kick transient.
        const double onsetLeadSamples = 0.65 * framesToSamples;
        m_resultBeats.reserve(static_cast<qsizetype>(beatFrames.size() - firstBeatIdx));
        for (size_t i = firstBeatIdx; i < beatFrames.size(); ++i) {
            const double pos = std::max(0.0, beatFrames[i] * framesToSamples - onsetLeadSamples);
            m_resultBeats.append(mixxx::audio::FramePos(pos));
        }

        m_resultDownbeats.reserve(static_cast<qsizetype>(downbeatFrames.size()));
        for (int df : downbeatFrames) {
            const double pos = std::max(0.0, df * framesToSamples - onsetLeadSamples);
            m_resultDownbeats.append(mixxx::audio::FramePos(pos));
        }
        qInfo() << "AnalyzerBeatThis: ONNX OK frames=" << totalFrames
                << "rawBeats=" << rawBeatCount
                << "beats=" << m_resultBeats.size()
                << "downbeats=" << m_resultDownbeats.size()
                << "bestPhase=" << bestPhase
                << "firstBeatIdx=" << firstBeatIdx
                << "p0..3=" << p0 << p1 << p2 << p3
                << "bestScore=" << bestScore;
        return true;
    } catch (const Ort::Exception& e) {
        qWarning() << "AnalyzerBeatThis: ONNX exception:" << e.what();
        return false;
    }
#endif
}

} // namespace mixxx
