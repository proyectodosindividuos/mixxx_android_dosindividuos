#pragma once

#include <array>
#include <atomic>
#include <cstdint>

namespace mixxx {
namespace qml {

/// Lock-free mono ring buffer tapped from EngineMixer's main output buffer.
/// Safe to call pushStereo() from the realtime audio thread (zero locks, zero alloc).
class DmxSpectrumTap {
  public:
    static constexpr int kRingSize = 4096;
    static constexpr int kFftSize = 1024;
    static constexpr int kNumBars = 64;

    static void pushStereo(const float* pInterleaved, int frames, int sampleRate);
    static bool readLatest(float* pOut, int count, int* pOutSampleRate);

  private:
    static std::array<float, kRingSize> s_ring;
    static std::atomic<uint32_t> s_writePos;
    static std::atomic<int> s_sampleRate;
};

/// UI-thread real-time FFT analyzer producing 64 log-spaced bars (20 Hz - 20 kHz)
/// and per-band energy values for LOW / MID / HIGH DMX EQ Color control.
class DmxSpectrumAnalyzer {
  public:
    DmxSpectrumAnalyzer();
    ~DmxSpectrumAnalyzer();

    DmxSpectrumAnalyzer(const DmxSpectrumAnalyzer&) = delete;
    DmxSpectrumAnalyzer& operator=(const DmxSpectrumAnalyzer&) = delete;

    /// Pulls latest audio from DmxSpectrumTap and updates raw FFT magnitudes.
    /// Returns true if audio is active (non-silent).
    bool update(float globalFall = 0.55f);

    const std::array<float, DmxSpectrumTap::kNumBars>& bars() const { return m_bars; }

    /// Computes normalized 0..1 energy strictly inside [minHz, maxHz],
    /// scaled by gain, gated by threshold, and smoothed by fall.
    float computeBandEnergy(
            int bandIndex,
            float minHz,
            float maxHz,
            float gain,
            float threshold,
            float fall);

    static float barCenterHz(int barIndex);

  private:
    void* m_pFftCfg = nullptr;
    std::array<float, DmxSpectrumTap::kFftSize> m_window{};
    std::array<float, DmxSpectrumTap::kFftSize> m_timeBuf{};
    std::array<double, DmxSpectrumTap::kFftSize> m_fftIn{};
    std::array<double, (DmxSpectrumTap::kFftSize / 2 + 1) * 2> m_fftOut{};
    std::array<float, DmxSpectrumTap::kFftSize / 2 + 1> m_mag{};
    std::array<float, DmxSpectrumTap::kNumBars> m_bars{};
    std::array<float, 3> m_bandSmoothed{};
    int m_lastSampleRate = 44100;
};

} // namespace qml
} // namespace mixxx
