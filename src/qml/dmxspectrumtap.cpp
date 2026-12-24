#include "qml/dmxspectrumtap.h"

#include <algorithm>
#include <cmath>
#include <vector>

// Must match QueenMaryDsp's PRIVATE compile definition in CMakeLists.txt
#ifndef kiss_fft_scalar
#define kiss_fft_scalar double
#endif
#include "../../lib/qm-dsp/ext/kissfft/tools/kiss_fftr.h"
static_assert(sizeof(kiss_fft_scalar) == sizeof(double),
        "kiss_fft_scalar must be double to match QueenMaryDsp ABI");

namespace mixxx {
namespace qml {

namespace {
constexpr float kMinFreqHz = 20.0f;
constexpr float kMaxFreqHz = 20000.0f;
constexpr float kTwoPi = 6.283185307179586f;
} // namespace

std::array<float, DmxSpectrumTap::kRingSize> DmxSpectrumTap::s_ring{};
std::atomic<uint32_t> DmxSpectrumTap::s_writePos{0};
std::atomic<int> DmxSpectrumTap::s_sampleRate{44100};

void DmxSpectrumTap::pushStereo(const float* pInterleaved, int frames, int sampleRate) {
    if (!pInterleaved || frames <= 0) {
        return;
    }
    if (sampleRate > 8000) {
        s_sampleRate.store(sampleRate, std::memory_order_relaxed);
    }
    uint32_t wp = s_writePos.load(std::memory_order_relaxed);
    for (int i = 0; i < frames; ++i) {
        const float mono = 0.5f * (pInterleaved[i * 2] + pInterleaved[i * 2 + 1]);
        s_ring[wp & (kRingSize - 1)] = mono;
        ++wp;
    }
    s_writePos.store(wp, std::memory_order_release);
}

bool DmxSpectrumTap::readLatest(float* pOut, int count, int* pOutSampleRate) {
    if (!pOut || count <= 0 || count > kRingSize) {
        return false;
    }
    const uint32_t wp = s_writePos.load(std::memory_order_acquire);
    if (pOutSampleRate) {
        *pOutSampleRate = s_sampleRate.load(std::memory_order_relaxed);
    }
    const uint32_t start = wp - static_cast<uint32_t>(count);
    for (int i = 0; i < count; ++i) {
        pOut[i] = s_ring[(start + static_cast<uint32_t>(i)) & (kRingSize - 1)];
    }
    return true;
}

float DmxSpectrumAnalyzer::barCenterHz(int barIndex) {
    const float t = static_cast<float>(barIndex) /
            static_cast<float>(DmxSpectrumTap::kNumBars - 1);
    return kMinFreqHz * std::pow(kMaxFreqHz / kMinFreqHz, t);
}

DmxSpectrumAnalyzer::DmxSpectrumAnalyzer() {
    m_pFftCfg = kiss_fftr_alloc(DmxSpectrumTap::kFftSize, 0, nullptr, nullptr);
    for (int i = 0; i < DmxSpectrumTap::kFftSize; ++i) {
        m_window[i] = 0.5f * (1.0f - std::cos(kTwoPi * static_cast<float>(i) /
                                              static_cast<float>(DmxSpectrumTap::kFftSize - 1)));
    }
}

DmxSpectrumAnalyzer::~DmxSpectrumAnalyzer() {
    if (m_pFftCfg) {
        kiss_fftr_free(m_pFftCfg);
        m_pFftCfg = nullptr;
    }
}

bool DmxSpectrumAnalyzer::update(float globalFall) {
    if (!m_pFftCfg) {
        return false;
    }
    int sr = 44100;
    DmxSpectrumTap::readLatest(m_timeBuf.data(), DmxSpectrumTap::kFftSize, &sr);
    if (sr > 8000) {
        m_lastSampleRate = sr;
    }

    float energySum = 0.0f;
    for (int i = 0; i < DmxSpectrumTap::kFftSize; ++i) {
        const float s = m_timeBuf[i];
        energySum += s * s;
        m_fftIn[i] = static_cast<double>(s * m_window[i]);
    }

    constexpr int kBins = DmxSpectrumTap::kFftSize / 2 + 1;
    auto* pFreqOut = reinterpret_cast<kiss_fft_cpx*>(m_fftOut.data());
    kiss_fftr(static_cast<kiss_fftr_cfg>(m_pFftCfg), m_fftIn.data(), pFreqOut);

    const double norm = 2.0 / static_cast<double>(DmxSpectrumTap::kFftSize);
    for (int i = 0; i < kBins; ++i) {
        const double re = pFreqOut[i].r;
        const double im = pFreqOut[i].i;
        m_mag[i] = static_cast<float>(std::sqrt(re * re + im * im) * norm);
    }

    const float binHz = static_cast<float>(m_lastSampleRate) /
            static_cast<float>(DmxSpectrumTap::kFftSize);
    const float decay = std::clamp(globalFall, 0.05f, 0.96f);

    for (int b = 0; b < DmxSpectrumTap::kNumBars; ++b) {
        const float t0 = static_cast<float>(b) / static_cast<float>(DmxSpectrumTap::kNumBars);
        const float t1 = static_cast<float>(b + 1) / static_cast<float>(DmxSpectrumTap::kNumBars);
        const float f0 = kMinFreqHz * std::pow(kMaxFreqHz / kMinFreqHz, t0);
        const float f1 = kMinFreqHz * std::pow(kMaxFreqHz / kMinFreqHz, t1);
        int i0 = std::clamp(static_cast<int>(std::floor(f0 / binHz)), 1, kBins - 1);
        int i1 = std::clamp(static_cast<int>(std::ceil(f1 / binHz)), i0, kBins - 1);

        float peak = 0.0f;
        for (int k = i0; k <= i1; ++k) {
            peak = std::max(peak, m_mag[k]);
        }
        // Perceptual tilt & dB compression for clean visual bars
        const float db = 20.0f * std::log10(peak + 1e-5f);
        const float tilted = db + 6.0f * t0; // slight high-end lift for readability
        const float val = std::clamp((tilted + 52.0f) / 46.0f, 0.0f, 1.0f);
        if (val >= m_bars[b]) {
            m_bars[b] = val;
        } else {
            m_bars[b] = m_bars[b] * decay + val * (1.0f - decay);
        }
    }

    return energySum > 1e-7f;
}

float DmxSpectrumAnalyzer::computeBandEnergy(
        int bandIndex,
        float minHz,
        float maxHz,
        float gain,
        float threshold,
        float fall) {
    if (bandIndex < 0 || bandIndex >= 3) {
        return 0.0f;
    }
    const float lo = std::clamp(std::min(minHz, maxHz), kMinFreqHz, kMaxFreqHz);
    const float hi = std::clamp(std::max(minHz, maxHz), lo + 10.0f, kMaxFreqHz);
    const float binHz = static_cast<float>(m_lastSampleRate) /
            static_cast<float>(DmxSpectrumTap::kFftSize);
    constexpr int kBins = DmxSpectrumTap::kFftSize / 2 + 1;
    const int i0 = std::clamp(static_cast<int>(std::floor(lo / binHz)), 1, kBins - 1);
    const int i1 = std::clamp(static_cast<int>(std::ceil(hi / binHz)), i0, kBins - 1);

    float sum = 0.0f;
    float peak = 0.0f;
    int count = 0;
    for (int k = i0; k <= i1; ++k) {
        sum += m_mag[k];
        peak = std::max(peak, m_mag[k]);
        ++count;
    }
    const float avg = count > 0 ? (sum / static_cast<float>(count)) : 0.0f;
    const float raw = 0.55f * peak + 0.45f * avg;
    const float db = 20.0f * std::log10(raw + 1e-5f);
    float level = std::clamp((db + 50.0f) / 44.0f, 0.0f, 1.0f);
    level = std::clamp(level * std::max(0.1f, gain), 0.0f, 1.0f);

    const float th = std::clamp(threshold, 0.0f, 0.95f);
    if (level <= th) {
        level = 0.0f;
    } else {
        level = (level - th) / (1.0f - th);
    }

    const float decay = std::clamp(fall, 0.05f, 0.96f);
    if (level >= m_bandSmoothed[bandIndex]) {
        m_bandSmoothed[bandIndex] = level;
    } else {
        m_bandSmoothed[bandIndex] = m_bandSmoothed[bandIndex] * decay + level * (1.0f - decay);
    }
    return m_bandSmoothed[bandIndex];
}

} // namespace qml
} // namespace mixxx
