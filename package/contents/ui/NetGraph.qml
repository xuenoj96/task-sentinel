import QtQuick
import org.kde.kirigami as Kirigami

// Download above the middle line, upload below it, newest on the right.
Canvas {
    id: graph

    property var down: []
    property var up: []
    property int slots: 60
    readonly property real peak: Math.max(0, ...down, ...up)
    readonly property color line: Kirigami.Theme.highlightColor
    readonly property color faint: Kirigami.Theme.textColor

    onDownChanged: requestPaint()
    onLineChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()

    onPaint: {
        const ctx = getContext("2d");
        ctx.reset();
        const middle = Math.round(height / 2);
        ctx.fillStyle = String(faint);
        ctx.globalAlpha = 0.25;
        ctx.fillRect(0, middle, width, 1);

        // Fill the width from the start, then zoom out until all slots are used.
        const count = down.length;
        if (count < 2) return;
        const step = width / (Math.min(slots, Math.max(count, 2)) - 1);
        // Compressed scale: a big download does not flatten everything else.
        const top = Math.max(20000, peak);
        const draw = (values, direction, strength) => {
            const x = i => width - (count - 1 - i) * step;
            const y = n => middle + direction * Math.pow(n / top, 0.35) * (middle - 2);
            ctx.beginPath();
            values.forEach((n, i) => i ? ctx.lineTo(x(i), y(n)) : ctx.moveTo(x(i), y(n)));
            ctx.globalAlpha = strength;
            ctx.strokeStyle = String(line);
            ctx.lineWidth = 1.5;
            ctx.stroke();
            ctx.lineTo(width, middle);
            ctx.lineTo(x(0), middle);
            ctx.closePath();
            ctx.globalAlpha = strength * 0.35;
            ctx.fillStyle = String(line);
            ctx.fill();
        };
        draw(down, -1, 1);
        draw(up, 1, 0.6);
    }
}
