#pragma once

#include <QPointer>
#include <QQmlEngine>
#include <QQuickPaintedItem>
#include <QString>
#include <QTimer>
#include <memory>

#include "control/controlproxy.h"
#include "qml/qmltrackproxy.h"

namespace mixxx {
namespace qml {

class QmlTransientSyncStrip : public QQuickPaintedItem {
    Q_OBJECT
    Q_PROPERTY(QString group1 READ group1 WRITE setGroup1 NOTIFY group1Changed)
    Q_PROPERTY(QString group2 READ group2 WRITE setGroup2 NOTIFY group2Changed)
    Q_PROPERTY(mixxx::qml::QmlTrackProxy* track1 READ track1 WRITE setTrack1 NOTIFY track1Changed)
    Q_PROPERTY(mixxx::qml::QmlTrackProxy* track2 READ track2 WRITE setTrack2 NOTIFY track2Changed)
    Q_PROPERTY(double windowSeconds READ windowSeconds WRITE setWindowSeconds NOTIFY windowSecondsChanged)
    Q_PROPERTY(double playMarkerPosition READ playMarkerPosition WRITE setPlayMarkerPosition NOTIFY playMarkerPositionChanged)
    QML_NAMED_ELEMENT(TransientSyncStrip)

  public:
    explicit QmlTransientSyncStrip(QQuickItem* parent = nullptr);
    ~QmlTransientSyncStrip() override = default;

    void paint(QPainter* painter) override;

    QString group1() const {
        return m_group1;
    }
    void setGroup1(const QString& group);

    QString group2() const {
        return m_group2;
    }
    void setGroup2(const QString& group);

    QmlTrackProxy* track1() const {
        return m_track1;
    }
    void setTrack1(QmlTrackProxy* track);

    QmlTrackProxy* track2() const {
        return m_track2;
    }
    void setTrack2(QmlTrackProxy* track);

    double windowSeconds() const {
        return m_windowSeconds;
    }
    void setWindowSeconds(double seconds);

    double playMarkerPosition() const {
        return m_playMarkerPosition;
    }
    void setPlayMarkerPosition(double pos);

  signals:
    void group1Changed();
    void group2Changed();
    void track1Changed();
    void track2Changed();
    void windowSecondsChanged();
    void playMarkerPositionChanged();

  private:
    void reconnectControls();
    void drawTrackTransients(QPainter* painter,
            QmlTrackProxy* pTrackProxy,
            ControlProxy* pPlayPos,
            ControlProxy* pDuration,
            bool drawUpward,
            double midY,
            double maxSpikeH,
            double w);

    QString m_group1 = QStringLiteral("[Channel1]");
    QString m_group2 = QStringLiteral("[Channel2]");
    QPointer<QmlTrackProxy> m_track1;
    QPointer<QmlTrackProxy> m_track2;
    double m_windowSeconds = 12.0; // Fixed scale independent of waveform zoom
    double m_playMarkerPosition = 0.5;

    std::unique_ptr<ControlProxy> m_pPlayPos1;
    std::unique_ptr<ControlProxy> m_pDuration1;
    std::unique_ptr<ControlProxy> m_pPlayPos2;
    std::unique_ptr<ControlProxy> m_pDuration2;
    QTimer m_refreshTimer;
};

} // namespace qml
} // namespace mixxx
