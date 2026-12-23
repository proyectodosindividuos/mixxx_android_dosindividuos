import QtQuick 2.12

// Authentic Reloop RP-8000 MK2 7-segment italic LCD pitch readout.
// Pure Canvas rendering: zero external font files, zero Unicode characters.
Rectangle {
    id: root

    property real value: 0.0
    property color activeColor: "#F1F5F9"
    property color ghostColor: "#14FFFFFF"
    property int decimals: 2
    property string overlayText: ""
    property color overlayColor: "#F5B427"

    function flashText(txt, ms) {
        root.overlayText = txt;
        flashTimer.interval = (ms && ms > 0) ? ms : 1200;
        flashTimer.restart();
    }

    Timer {
        id: flashTimer
        interval: 1200
        repeat: false
        onTriggered: root.overlayText = ""
    }

    radius: 3
    color: "#0A0C10"
    border.width: 1
    border.color: overlayText !== "" ? overlayColor : "#2A2F38"
    clip: true

    onValueChanged: lcdCanvas.requestPaint()
    onActiveColorChanged: lcdCanvas.requestPaint()
    onWidthChanged: lcdCanvas.requestPaint()
    onHeightChanged: lcdCanvas.requestPaint()

    Text {
        anchors.centerIn: parent
        visible: root.overlayText !== ""
        text: root.overlayText
        color: root.overlayColor
        font.bold: true
        font.pixelSize: Math.max(10, Math.round(root.height * 0.50))
        z: 2
    }

    Canvas {
        id: lcdCanvas
        anchors.fill: parent
        anchors.margins: 2
        visible: root.overlayText === ""

        readonly property var segMap: ({
            "0": [1, 1, 1, 1, 1, 1, 0],
            "1": [0, 1, 1, 0, 0, 0, 0],
            "2": [1, 1, 0, 1, 1, 0, 1],
            "3": [1, 1, 1, 1, 0, 0, 1],
            "4": [0, 1, 1, 0, 0, 1, 1],
            "5": [1, 0, 1, 1, 0, 1, 1],
            "6": [1, 0, 1, 1, 1, 1, 1],
            "7": [1, 1, 1, 0, 0, 0, 0],
            "8": [1, 1, 1, 1, 1, 1, 1],
            "9": [1, 1, 1, 1, 0, 1, 1],
            " ": [0, 0, 0, 0, 0, 0, 0]
        })

        function drawSeg(ctx, pts, color) {
            ctx.beginPath();
            ctx.moveTo(pts[0][0], pts[0][1]);
            for (let i = 1; i < pts.length; i++) {
                ctx.lineTo(pts[i][0], pts[i][1]);
            }
            ctx.closePath();
            ctx.fillStyle = color;
            ctx.fill();
        }

        function drawDigit(ctx, ch, x) {
            const s = segMap[ch] || segMap[" "];
            const on = root.activeColor.toString();
            const off = root.ghostColor.toString();
            const polys = [
                [[x + 4, 4], [x + 20, 4], [x + 17, 8], [x + 7, 8]],
                [[x + 21, 5], [x + 24, 8], [x + 22, 18], [x + 19, 16], [x + 18, 9]],
                [[x + 21, 21], [x + 23, 31], [x + 19, 35], [x + 17, 31], [x + 18, 23]],
                [[x + 3, 36], [x + 18, 36], [x + 15, 32], [x + 6, 32]],
                [[x + 1, 21], [x + 5, 23], [x + 4, 31], [x + 1, 35], [x + 0, 31]],
                [[x + 3, 5], [x + 7, 9], [x + 6, 16], [x + 2, 18], [x + 1, 8]],
                [[x + 4, 18], [x + 19, 18], [x + 21, 20], [x + 19, 22], [x + 4, 22], [x + 2, 20]]
            ];
            for (let i = 0; i < 7; i++) {
                drawSeg(ctx, polys[i], s[i] ? on : off);
            }
        }

        onPaint: {
            const ctx = getContext("2d");
            ctx.clearRect(0, 0, width, height);
            if (width <= 0 || height <= 0) return;

            const isNeg = root.value < -0.005;
            const absVal = Math.min(99.99, Math.abs(root.value));
            const fixed = absVal.toFixed(root.decimals);
            const parts = fixed.split(".");
            const intStr = parts[0];
            const tens = intStr.length > 1 ? intStr[intStr.length - 2] : " ";
            const ones = intStr[intStr.length - 1];
            const d0 = parts[1] && parts[1].length > 0 ? parts[1][0] : "0";
            const d1 = parts[1] && parts[1].length > 1 ? parts[1][1] : "0";

            const logicalW = 132;
            const logicalH = 40;
            const sx = width / logicalW;
            const sy = height / logicalH;
            const scale = Math.min(sx, sy);
            const ox = (width - logicalW * scale) * 0.5;
            const oy = (height - logicalH * scale) * 0.5;

            ctx.save();
            ctx.translate(ox, oy);
            ctx.scale(scale, scale);
            ctx.transform(1, 0, -0.13, 1, 6, 0);

            // Minus bar
            ctx.fillStyle = isNeg ? root.activeColor.toString() : root.ghostColor.toString();
            ctx.fillRect(0, 18, 9, 4);

            // Tens digit (blank unless >= 10%)
            drawDigit(ctx, tens, 12);
            // Ones digit
            drawDigit(ctx, ones, 40);

            // Decimal dot
            ctx.beginPath();
            ctx.arc(68, 33.5, 2.5, 0, Math.PI * 2);
            ctx.fillStyle = root.activeColor.toString();
            ctx.fill();

            // Decimal digits
            drawDigit(ctx, d0, 74);
            drawDigit(ctx, d1, 102);
            ctx.restore();
        }
    }
}
