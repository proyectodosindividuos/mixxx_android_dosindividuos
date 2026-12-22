#include "qml/qmltransientsyncstrip.h"

#include <QPainter>
#include <algorithm>
#include <cmath>

#include "moc_qmltransientsyncstrip.cpp"
#include "track/track.h"
#include "waveform/waveform.h"

namespace mixxx {
namespace qml {

QmlTransientSyncStrip::QmlTransientSyncStrip(QQuickItem* parent)
        : QQuickPaintedItem(parent) {
    setOpaquePainting(true);
    reconnectControls();

    m_refreshTimer.setInterval(33); // ~30 fps lightweight transient view
    connect(&m_refreshTimer, &QTimer::timeout, this, [this]() {
        if (isVisible() && width() > 0 && height() > 0 &&
                (m_track1 || m_track2)) {
            update();
        }
    });
    m_refreshTimer.start();
}

void QmlTransientSyncStrip::reconnectControls() {
    m_pPlayPos1 = std::make_unique<ControlProxy>(m_group1, QStringLiteral("playposition"), this);
    m_pDuration1 = std::make_unique<ControlProxy>(m_group1, QStringLiteral("duration"), this);
    m_pPlayPos2 = std::make_unique<ControlProxy>(m_group2, QStringLiteral("playposition"), this);
    m_pDuration2 = std::make_unique<ControlProxy>(m_group2, QStringLiteral("duration"), this);
}

void QmlTransientSyncStrip::setGroup1(const QString& group) {
    if (m_group1 == group) {
        return;
    }
    m_group1 = group;
    reconnectControls();
    emit group1Changed();
    update();
}

void QmlTransientSyncStrip::setGroup2(const QString& group) {
    if (m_group2 == group) {
        return;
    }
    m_group2 = group;
    reconnectControls();
    emit group2Changed();
    update();
}

void QmlTransientSyncStrip::setTrack1(QmlTrackProxy* track) {
    if (m_track1 == track) {
        return;
    }
    m_track1 = track;
    emit track1Changed();
    update();
}

void QmlTransientSyncStrip::setTrack2(QmlTrackProxy* track) {
    if (m_track2 == track) {
        return;
    }
    m_track2 = track;
    emit track2Changed();
    update();
}

void QmlTransientSyncStrip::setWindowSeconds(double seconds) {
    const double clamped = std::clamp(seconds, 2.0, 60.0);
    if (std::abs(m_windowSeconds - clamped) < 0.01) {
        return;
    }
    m_windowSeconds = clamped;
    emit windowSecondsChanged();
    update();
}

void QmlTransientSyncStrip::setPlayMarkerPosition(double pos) {
    const double clamped = std::clamp(pos, 0.05, 0.95);
    if (std::abs(m_playMarkerPosition - clamped) < 0.001) {
        return;
    }
    m_playMarkerPosition = clamped;
    emit playMarkerPositionChanged();
    update();
}

void QmlTransientSyncStrip::drawTrackTransients(QPainter* painter,
        QmlTrackProxy* pTrackProxy,
        ControlProxy* pPlayPos,
        ControlProxy* pDuration,
        bool drawUpward,
        double midY,
        double maxSpikeH,
        double w) {
    if (!pTrackProxy || !pPlayPos || !pDuration || w <= 4.0) {
        return;
    }
    TrackPointer pTrack = pTrackProxy->internal();
    if (!pTrack) {
        return;
    }
    ConstWaveformPointer pWaveform = pTrack->getWaveform();
    if (!pWaveform) {
        pWaveform = pTrack->getWaveformSummary();
    }
    if (!pWaveform) {
        return;
    }
    const int dataSize = pWaveform->getDataSize();
    const int completion = std::clamp(pWaveform->getCompletion(), 0, dataSize) & ~1;
    const double durationSec = pDuration->get();
    if (completion < 4 || durationSec <= 0.1) {
        return;
    }

    const double playPosNorm = pPlayPos->get();
    const double curSec = playPosNorm * durationSec;
    const double startSec = curSec - m_windowSeconds * m_playMarkerPosition;
    const double secPerPx = m_windowSeconds / w;
    const int pairs = completion / 2;

    double prevEnergy = 0.0;
    const int stepPx = 2;
    for (int x = 0; x < static_cast<int>(w); x += stepPx) {
        const double t0 = startSec + x * secPerPx;
        const double t1 = t0 + stepPx * secPerPx;
        if (t1 < 0.0 || t0 > durationSec) {
            prevEnergy = 0.0;
            continue;
        }
        const int i0 = std::clamp(static_cast<int>((t0 / durationSec) * pairs), 0, pairs - 1);
        const int i1 = std::clamp(static_cast<int>((t1 / durationSec) * pairs), i0, pairs - 1);

        unsigned char maxAll = 0;
        unsigned char maxLow = 0;
        unsigned char maxMid = 0;
        unsigned char maxHigh = 0;
        for (int i = i0; i <= i1; ++i) {
            const int idxL = i * 2;
            const int idxR = idxL + 1;
            maxAll = std::max({maxAll, pWaveform->getAll(idxL), pWaveform->getAll(idxR)});
            maxLow = std::max({maxLow, pWaveform->getLow(idxL), pWaveform->getLow(idxR)});
            maxMid = std::max({maxMid, pWaveform->getMid(idxL), pWaveform->getMid(idxR)});
            maxHigh = std::max({maxHigh, pWaveform->getHigh(idxL), pWaveform->getHigh(idxR)});
        }

        const double energy = static_cast<double>(maxAll) / 255.0;
        const double onset = energy - prevEnergy;
        prevEnergy = energy * 0.35 + prevEnergy * 0.65;

        // Emphasize sharp audio transients (kicks, snares, percussion attacks)
        // while staying visible on loud/compressed tracks.
        if (energy < 0.06 || onset < 0.025) {
            continue;
        }
        const double strength = std::clamp((onset * 4.2) + (energy * 0.35), 0.22, 1.0);
        const double spikeH = strength * maxSpikeH;

        const double colorScale = 1.35;
        const int r = std::clamp(static_cast<int>(maxLow * colorScale), 35, 255);
        const int g = std::clamp(static_cast<int>(maxMid * colorScale), 35, 255);
        const int b = std::clamp(static_cast<int>(maxHigh * 1.45), 35, 255);
        const QColor spikeColor(r, g, b, static_cast<int>(175 + strength * 80));

        painter->setPen(QPen(spikeColor, 1.6));
        if (drawUpward) {
            painter->drawLine(QPointF(x, midY), QPointF(x, midY - spikeH));
        } else {
            painter->drawLine(QPointF(x, midY), QPointF(x, midY + spikeH));
        }
    }
}

void QmlTransientSyncStrip::paint(QPainter* painter) {
    const double w = width();
    const double h = height();
    if (w <= 2.0 || h <= 2.0) {
        return;
    }

    painter->fillRect(QRectF(0, 0, w, h), QColor(QStringLiteral("#06080D")));
    const double midY = h * 0.5;
    const double maxSpikeH = midY - 1.5;

    // Subtle horizontal center divider between Deck 1 (up) and Deck 2 (down)
    painter->setPen(QPen(QColor(QStringLiteral("#202632")), 1.0));
    painter->drawLine(QPointF(0, midY), QPointF(w, midY));

    drawTrackTransients(painter, m_track1, m_pPlayPos1.get(), m_pDuration1.get(), true, midY, maxSpikeH, w);
    drawTrackTransients(painter, m_track2, m_pPlayPos2.get(), m_pDuration2.get(), false, midY, maxSpikeH, w);

    // Crisp vertical white playhead aligned with waveform play marker
    const double markerX = w * m_playMarkerPosition;
    painter->setPen(QPen(QColor(255, 255, 255, 235), 1.5));
    painter->drawLine(QPointF(markerX, 0), QPointF(markerX, h));
}

} // namespace qml
} // namespace mixxx
