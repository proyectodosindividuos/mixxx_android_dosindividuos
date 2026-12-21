#pragma once

#include <QHash>
#include <QMutex>
#include <QMutexLocker>
#include <QString>
#include <QVector>
#include <algorithm>
#include <cmath>

namespace mixxx {
namespace beatgrid {

struct TrackAnchorData {
    double bar1Frame = -1.0;
    QVector<double> anchors; // sorted anchor frames (in track sample frames)
};

class AnchorStore {
  public:
    static AnchorStore& instance() {
        static AnchorStore s_instance;
        return s_instance;
    }

    void setBar1(const QString& trackLocation, double frame) {
        if (trackLocation.isEmpty()) {
            return;
        }
        QMutexLocker lock(&m_mutex);
        auto& data = m_byTrack[trackLocation];
        data.bar1Frame = frame;
    }

    double bar1(const QString& trackLocation) const {
        if (trackLocation.isEmpty()) {
            return -1.0;
        }
        QMutexLocker lock(&m_mutex);
        const auto it = m_byTrack.constFind(trackLocation);
        return it == m_byTrack.cend() ? -1.0 : it->bar1Frame;
    }

    void addAnchor(const QString& trackLocation, double frame, double tolFrames) {
        if (trackLocation.isEmpty()) {
            return;
        }
        QMutexLocker lock(&m_mutex);
        auto& list = m_byTrack[trackLocation].anchors;
        for (double& f : list) {
            if (std::abs(f - frame) <= tolFrames) {
                f = frame;
                std::sort(list.begin(), list.end());
                return;
            }
        }
        list.append(frame);
        std::sort(list.begin(), list.end());
    }

    bool removeAnchorNear(const QString& trackLocation, double frame, double tolFrames) {
        if (trackLocation.isEmpty()) {
            return false;
        }
        QMutexLocker lock(&m_mutex);
        auto it = m_byTrack.find(trackLocation);
        if (it == m_byTrack.end()) {
            return false;
        }
        auto& list = it->anchors;
        int bestIdx = -1;
        double bestDist = tolFrames + 1.0;
        for (int i = 0; i < list.size(); ++i) {
            const double d = std::abs(list[i] - frame);
            if (d <= tolFrames && d < bestDist) {
                bestDist = d;
                bestIdx = i;
            }
        }
        if (bestIdx >= 0) {
            const double removed = list[bestIdx];
            list.removeAt(bestIdx);
            if (std::abs(it->bar1Frame - removed) <= tolFrames) {
                it->bar1Frame = list.isEmpty() ? -1.0 : list.first();
            }
            return true;
        }
        return false;
    }

    void clear(const QString& trackLocation) {
        if (trackLocation.isEmpty()) {
            return;
        }
        QMutexLocker lock(&m_mutex);
        m_byTrack.remove(trackLocation);
    }

    bool isAnchorNear(const QString& trackLocation, double frame, double tolFrames) const {
        if (trackLocation.isEmpty()) {
            return false;
        }
        QMutexLocker lock(&m_mutex);
        const auto it = m_byTrack.constFind(trackLocation);
        if (it == m_byTrack.cend()) {
            return false;
        }
        if (it->bar1Frame >= 0.0 && std::abs(it->bar1Frame - frame) <= tolFrames) {
            return true;
        }
        for (double f : it->anchors) {
            if (std::abs(f - frame) <= tolFrames) {
                return true;
            }
        }
        return false;
    }

  private:
    mutable QMutex m_mutex;
    QHash<QString, TrackAnchorData> m_byTrack;
};

} // namespace beatgrid
} // namespace mixxx
