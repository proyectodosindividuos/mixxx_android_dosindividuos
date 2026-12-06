import QtQuick
import QtQuick.Layouts
import Mixxx 1.0 as Mixxx

Rectangle {
    id: root

    signal closeRequested

    color: "#050608"
    clip: true

    readonly property color beamColor: Mixxx.Dmx.blackout ? "#000000" : Mixxx.Dmx.liveColor
    readonly property real dimAlpha: Mixxx.Dmx.blackout ? 0.0 : Math.max(0.15, Mixxx.Dmx.liveDimmer)

    // Background reactive grid
    Canvas {
        id: stageCanvas
        anchors.fill: parent
        property real panNorm: Mixxx.Dmx.livePan / 255.0
        property real tilt1Norm: Mixxx.Dmx.liveTilt1 / 255.0
        property real tilt2Norm: Mixxx.Dmx.liveTilt2 / 255.0
        property bool beatPulse: Mixxx.Dmx.liveBeatPulse
        property real vu: Mixxx.Dmx.liveVu

        onPanNormChanged: requestPaint()
        onTilt1NormChanged: requestPaint()
        onTilt2NormChanged: requestPaint()
        onBeatPulseChanged: requestPaint()
        onVuChanged: requestPaint()

        onPaint: {
            const ctx = getContext("2d");
            ctx.clearRect(0, 0, width, height);

            // Subtle stage horizon grid
            ctx.strokeStyle = Mixxx.Dmx.liveBeatPulse ? "rgba(0, 229, 255, 0.28)" : "rgba(45, 49, 61, 0.35)";
            ctx.lineWidth = 1;
            const step = 48;
            for (let x = 0; x < width; x += step) {
                ctx.beginPath();
                ctx.moveTo(x, 0);
                ctx.lineTo(x, height);
                ctx.stroke();
            }
            for (let y = 0; y < height; y += step) {
                ctx.beginPath();
                ctx.moveTo(0, y);
                ctx.lineTo(width, y);
                ctx.stroke();
            }

            // Volumetric Head 1 & Head 2 beams
            if (!Mixxx.Dmx.blackout) {
                const drawBeam = (ox, tx, ty) => {
                    const grad = ctx.createLinearGradient(ox, 0, tx, ty);
                    grad.addColorStop(0, Qt.rgba(root.beamColor.r, root.beamColor.g, root.beamColor.b, 0.75 * root.dimAlpha));
                    grad.addColorStop(1, "rgba(0,0,0,0)");
                    ctx.fillStyle = grad;
                    ctx.beginPath();
                    ctx.moveTo(ox - 12, 0);
                    ctx.lineTo(ox + 12, 0);
                    ctx.lineTo(tx + 95, ty);
                    ctx.lineTo(tx - 95, ty);
                    ctx.closePath();
                    ctx.fill();
                };
                drawBeam(width * 0.25, width * panNorm, height * (0.5 + 0.5 * tilt1Norm));
                drawBeam(width * 0.75, width * (1.0 - panNorm), height * (0.5 + 0.5 * tilt2Norm));
            }

            // Lasers (CH 12 Red, CH 13 Green)
            if (!Mixxx.Dmx.blackout && Mixxx.Dmx.liveLaserRed) {
                ctx.strokeStyle = "#FF3D57";
                ctx.lineWidth = 2.5;
                for (let i = -2; i <= 2; ++i) {
                    ctx.beginPath();
                    ctx.moveTo(width * 0.3, height * 0.08);
                    ctx.lineTo(width * (0.5 + i * 0.22 + (panNorm - 0.5) * 0.3), height);
                    ctx.stroke();
                }
            }
            if (!Mixxx.Dmx.blackout && Mixxx.Dmx.liveLaserGreen) {
                ctx.strokeStyle = "#00FF88";
                ctx.lineWidth = 2.5;
                for (let i = -2; i <= 2; ++i) {
                    ctx.beginPath();
                    ctx.moveTo(width * 0.7, height * 0.08);
                    ctx.lineTo(width * (0.5 + i * 0.22 - (panNorm - 0.5) * 0.3), height);
                    ctx.stroke();
                }
            }
        }
    }

    // Central reactive audio orb + branding watermark
    Rectangle {
        anchors.centerIn: parent
        width: (110 + Mixxx.Dmx.liveVu * 90) * (Mixxx.Dmx.liveBeatPulse ? 1.15 : 1.0)
        height: width
        radius: width / 2
        color: "transparent"
        border.color: Mixxx.Dmx.livePlatinum ? "#D8DDE6" : root.beamColor
        border.width: Mixxx.Dmx.liveBeatPulse ? 4 : 2
        opacity: Mixxx.Dmx.blackout ? 0.15 : 0.85

        Behavior on width { NumberAnimation { duration: 40 } }

        Image {
            anchors.centerIn: parent
            width: parent.width * 0.52
            height: width
            source: "qrc:/images/branding/dosindividuos_icon.svg"
            fillMode: Image.PreserveAspectFit
            opacity: 0.9
        }
    }

    // Clean Stage Mode: tap anywhere to exit VJ projection
    MouseArea {
        anchors.fill: parent
        onClicked: root.closeRequested()
    }
}
