import QtQuick
import org.kde.kirigami as Kirigami

// Small filled line graph; the newest value is on the right.
Canvas {
    id: graph

    property var values: []
    property real maximum: 0       // 0 scales to the highest value shown
    property real minimumScale: 1  // keeps idle noise from filling the graph
    property int slots: 45
    property color line: Kirigami.Theme.highlightColor

    onValuesChanged: requestPaint()
    onLineChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()

    onPaint: {
        const ctx = getContext("2d");
        ctx.reset();
        const v = values || [];
        if (v.length < 2 || width < 4 || height < 4) return;
        const top = maximum > 0 ? maximum : Math.max(minimumScale, ...v) * 1.15;
        const x = i => width - (v.length - 1 - i) * width / (slots - 1);
        const y = n => height - 1 - Math.max(0, Math.min(1, n / top)) * (height - 3);
        ctx.beginPath();
        v.forEach((n, i) => i ? ctx.lineTo(x(i), y(n)) : ctx.moveTo(x(i), y(n)));
        ctx.strokeStyle = String(line);
        ctx.lineWidth = 1.5;
        ctx.stroke();
        ctx.lineTo(width, height);
        ctx.lineTo(x(0), height);
        ctx.closePath();
        ctx.globalAlpha = 0.18;
        ctx.fillStyle = String(line);
        ctx.fill();
    }
}
