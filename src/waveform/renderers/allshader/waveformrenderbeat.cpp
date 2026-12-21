#include "waveform/renderers/allshader/waveformrenderbeat.h"

#include <QDomNode>
#include <QVector4D>
#include <cmath>
#include <vector>

#include "engine/engine.h"
#include "moc_waveformrenderbeat.cpp"
#include "rendergraph/geometry.h"
#include "rendergraph/material/rgbamaterial.h"
#include "rendergraph/vertexupdaters/rgbavertexupdater.h"
#include "skin/legacy/skincontext.h"
#include "track/beatgridanchors.h"
#include "track/track.h"
#include "waveform/renderers/waveformwidgetrenderer.h"
#include "waveform/waveform.h"
#include "waveform/waveformwidgetfactory.h"
#include "widget/wskincolor.h"

using namespace rendergraph;

namespace allshader {

WaveformRenderBeat::WaveformRenderBeat(WaveformWidgetRenderer* waveformWidget,
        ::WaveformRendererAbstract::PositionSource type)
        : ::WaveformRendererAbstract(waveformWidget),
          m_isSlipRenderer(type == ::WaveformRendererAbstract::Slip) {
    initForRectangles<RGBAMaterial>(0);
    setUsePreprocess(true);
}

void WaveformRenderBeat::setup(const QDomNode& node, const SkinContext& skinContext) {
    m_color = QColor(skinContext.selectString(node, QStringLiteral("BeatColor")));
    m_color = WSkinColor::getCorrectColor(m_color).toRgb();
}

void WaveformRenderBeat::draw(QPainter* painter, QPaintEvent* event) {
    Q_UNUSED(painter);
    Q_UNUSED(event);
    DEBUG_ASSERT(false);
}

void WaveformRenderBeat::preprocess() {
    if (!preprocessInner()) {
        geometry().allocate(0);
        markDirtyGeometry();
    }
}

bool WaveformRenderBeat::preprocessInner() {
    const TrackPointer trackInfo = m_waveformRenderer->getTrackInfo();

    if (!trackInfo || (m_isSlipRenderer && !m_waveformRenderer->isSlipActive())) {
        return false;
    }

    const bool isStemTrack = trackInfo && trackInfo->hasStem() &&
            trackInfo->getWaveform() && trackInfo->getWaveform()->hasStem();
    const bool splitStemTracks = isStemTrack && WaveformWidgetFactory::isCreated() &&
            WaveformWidgetFactory::instance()->isStemSplitTracks();

    auto positionType = m_isSlipRenderer ? ::WaveformRendererAbstract::Slip
                                         : ::WaveformRendererAbstract::Play;

    mixxx::BeatsPointer trackBeats = trackInfo->getBeats();
    if (!trackBeats) {
        // Clear GPU vertices immediately so deleting all beats wipes the screen cleanly
        geometry().allocate(0);
        return true;
    }

#ifndef __SCENEGRAPH__
    int alpha = m_waveformRenderer->getBeatGridAlpha();
    if (alpha == 0) {
        return false;
    }
    m_color.setAlphaF(alpha / 100.0f);
#endif

    if (!m_color.alpha()) {
        return false;
    }

    const float devicePixelRatio = m_waveformRenderer->getDevicePixelRatio();
    const double trackSamples = m_waveformRenderer->getTrackSamples();
    if (trackSamples <= 0.0) {
        return false;
    }

    const double firstDisplayedPosition =
            m_waveformRenderer->getFirstDisplayedPosition(positionType);
    const double lastDisplayedPosition =
            m_waveformRenderer->getLastDisplayedPosition(positionType);

    const auto startPosition = mixxx::audio::FramePos::fromEngineSamplePos(
            firstDisplayedPosition * trackSamples);
    const auto endPosition = mixxx::audio::FramePos::fromEngineSamplePos(
            lastDisplayedPosition * trackSamples);

    if (!startPosition.isValid() || !endPosition.isValid()) {
        return false;
    }

    const float rendererBreadth = m_waveformRenderer->getBreadth();
    const float H = m_isSlipRenderer ? rendererBreadth / 2.f : rendererBreadth;
    const float tickH = H * 0.14f;

    // Collect visible beats plus one beat before and after to detect tempo anchors
    struct BeatDraw {
        double samplePos;
        bool isDownbeat;
        bool isAnchor;
    };

    const QString trackLoc = trackInfo->getLocation();
    const double sr = trackInfo->getSampleRate().value();
    const double manualBar1 = mixxx::beatgrid::AnchorStore::instance().bar1(trackLoc);
    const double manualTolSamples = std::max(512.0, sr * 0.03 * 2.0); // ±30 ms in stereo engine samples

    const mixxx::audio::FramePos refBeat = (manualBar1 >= 0.0)
            ? mixxx::audio::FramePos(manualBar1)
            : trackBeats->firstBeat();
    std::vector<double> visibleSamples;
    std::vector<BeatDraw> drawList;
    double prevSample = -1.0;
    double prevDiff = -1.0;
    int beatCounter = 0;

    // Align bar counter relative to manual bar 1 (from INICIO) or firstBeat
    if (refBeat.isValid()) {
        const auto countStart = refBeat <= startPosition ? refBeat : startPosition;
        const auto countEnd = refBeat <= startPosition ? startPosition : refBeat;
        int dist = 0;
        for (auto it = trackBeats->iteratorFrom(countStart);
                it != trackBeats->cend() && *it < countEnd;
                ++it) {
            dist++;
        }
        beatCounter = refBeat <= startPosition ? dist : -dist;
    }

    // Seed prevSample / prevDiff from up to 2 beats before startPosition so red
    // tempo-change anchors stay 100% stable across the left edge.
    auto startIt = trackBeats->iteratorFrom(startPosition);
    if (startIt != trackBeats->cbegin()) {
        auto back1 = startIt;
        --back1;
        prevSample = back1->toEngineSamplePos();
        if (back1 != trackBeats->cbegin()) {
            auto back2 = back1;
            --back2;
            prevDiff = prevSample - back2->toEngineSamplePos();
        }
    }

    // Visual rule:
    // - Blue (2 px full): natural beat 1 of each bar
    // - Red  (2 px full): manual anchor (INICIO/COMPAS) OR sustained tempo change
    //                     (> 6% across next 3 beats vs prev 3 beats — never single-beat glitches).
    // - White ticks (1 px top+bottom): beats 2, 3, 4
    constexpr double kSustainedTempoChangeRatio = 0.06;
    std::vector<double> allSamples;
    std::vector<double> allFrames;
    for (auto it = startIt; it != trackBeats->cend() && *it <= endPosition; ++it) {
        allSamples.push_back(it->toEngineSamplePos());
        allFrames.push_back(it->value());
    }
    // Peek up to 3 beats ahead of endPosition for stable sustained-tempo check
    std::vector<double> lookAheadSamples = allSamples;
    int ahead = 0;
    for (auto it = trackBeats->iteratorFrom(endPosition);
            it != trackBeats->cend() && ahead < 4;
            ++it) {
        const double s = it->toEngineSamplePos();
        if (lookAheadSamples.empty() || s > lookAheadSamples.back() + 100.0) {
            lookAheadSamples.push_back(s);
            ahead++;
        }
    }

    double lastAutoRedSample = -1e18;
    for (size_t idx = 0; idx < allSamples.size(); ++idx) {
        const double curSample = allSamples[idx];
        const double curFrame = allFrames[idx];
        bool isAnchor = mixxx::beatgrid::AnchorStore::instance().isAnchorNear(
                trackLoc, curFrame, manualTolSamples / 2.0);
        if (!isAnchor && prevDiff > 0.0 && idx + 3 < lookAheadSamples.size()) {
            const double avgNext = (lookAheadSamples[idx + 3] - lookAheadSamples[idx]) / 3.0;
            const double avgPrev = prevDiff;
            if (avgNext > 1.0 && std::abs(avgNext - avgPrev) / avgPrev > kSustainedTempoChangeRatio &&
                    (curSample - lastAutoRedSample) > avgPrev * 3.2) {
                isAnchor = true;
                lastAutoRedSample = curSample;
            }
        }
        if (prevSample >= 0.0) {
            const double diff = curSample - prevSample;
            if (diff > 100.0) {
                prevDiff = prevDiff > 0.0 ? (prevDiff * 0.65 + diff * 0.35) : diff;
            }
        }
        if (isAnchor) {
            beatCounter = 0;
        }
        const int beatInBar = ((beatCounter % 4) + 4) % 4;
        const bool isDownbeat = (beatInBar == 0);
        drawList.push_back({curSample, isDownbeat, isAnchor});
        prevSample = curSample;
        beatCounter++;
    }

    if (drawList.empty()) {
        geometry().allocate(0);
        return true;
    }

    // Count exact rectangles: full line = 1 rect, tick beat = 2 rects (top + bottom)
    int numRects = 0;
    for (const auto& bd : drawList) {
        if (m_isSlipRenderer && splitStemTracks) {
            numRects += mixxx::kMaxSupportedStems;
        } else {
            numRects += (bd.isDownbeat || bd.isAnchor) ? 1 : 2;
        }
    }

    const int numVerticesPerLine = 6;
    geometry().allocate(numRects * numVerticesPerLine);
    RGBAVertexUpdater vertexUpdater{geometry().vertexDataAs<Geometry::RGBAColoredPoint2D>()};

    const float boxBreadth = splitStemTracks
            ? rendererBreadth / static_cast<float>(mixxx::kMaxSupportedStems)
            : rendererBreadth;

    // Electric blue (2 px) for beat 1, bright red (2 px) for anchors/tempo changes,
    // crisp translucent white ticks (1 px) for beats 2, 3, 4.
    const QVector4D blueDownbeat{0.23f, 0.51f, 0.96f, 0.95f};
    const QVector4D redAnchor{0.94f, 0.27f, 0.27f, 1.0f};
    const QVector4D tickWhite{1.0f, 1.0f, 1.0f, 0.55f};

    for (const auto& bd : drawList) {
        double xBeatPoint =
                m_waveformRenderer->transformSamplePositionInRendererWorld(
                        bd.samplePos, positionType);
        xBeatPoint = qRound(xBeatPoint * devicePixelRatio) / devicePixelRatio;

        const bool isStrong = bd.isDownbeat || bd.isAnchor;
        const float x1 = static_cast<float>(xBeatPoint);
        const float x2 = x1 + (isStrong ? 2.0f : 1.0f);
        const QVector4D col = bd.isAnchor ? redAnchor : (bd.isDownbeat ? blueDownbeat : tickWhite);

        if (m_isSlipRenderer && splitStemTracks) {
            for (int stemIdx = 0; stemIdx < mixxx::kMaxSupportedStems; ++stemIdx) {
                const float posy1 = stemIdx * boxBreadth;
                const float posy2 = posy1 + boxBreadth / 2.f;
                vertexUpdater.addRectangleHGradient({x1, posy1}, {x2, posy2}, col, col);
            }
        } else if (isStrong) {
            vertexUpdater.addRectangleHGradient({x1, 0.f}, {x2, H}, col, col);
        } else {
            vertexUpdater.addRectangleHGradient({x1, 0.f}, {x2, tickH}, col, col);
            vertexUpdater.addRectangleHGradient({x1, H - tickH}, {x2, H}, col, col);
        }
    }

    markDirtyGeometry();
    markDirtyMaterial();
    return true;
}

} // namespace allshader
