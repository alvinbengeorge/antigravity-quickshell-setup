import QtQuick

// Reusable Pixel / Material 3 Expressive geometric shape (zero-cost cached Canvas).
// Supports: "cookie12", "cookie8", "clover", "squircle", "pill"
Canvas {
    id: root

    property string shapeType: "cookie8"
    property color fillColor: "#334155"
    property color strokeColor: "transparent"
    property real strokeWidth: 0
    property real rotationDeg: 0

    renderTarget: Canvas.FramebufferObject
    rotation: rotationDeg

    onShapeTypeChanged: requestPaint()
    onFillColorChanged: requestPaint()
    onStrokeColorChanged: requestPaint()
    onStrokeWidthChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
    onVisibleChanged: if (visible) requestPaint()
    Component.onCompleted: requestPaint()

    onPaint: {
        const ctx = getContext("2d");
        const w = width;
        const h = height;
        if (w <= 1 || h <= 1) return;
        ctx.clearRect(0, 0, w, h);

        const cx = w / 2;
        const cy = h / 2;
        const pad = strokeWidth > 0 ? strokeWidth : 0;
        const rx = Math.max(1, (w / 2) - pad);
        const ry = Math.max(1, (h / 2) - pad);
        const steps = 120;

        ctx.beginPath();
        if (shapeType === "squircle") {
            // Superellipse (n = 3.6) — iconic Pixel squircle
            const n = 3.6;
            for (let i = 0; i <= steps; i++) {
                const a = (i / steps) * Math.PI * 2;
                const ca = Math.cos(a);
                const sa = Math.sin(a);
                const x = cx + Math.sign(ca) * Math.pow(Math.abs(ca), 2 / n) * rx;
                const y = cy + Math.sign(sa) * Math.pow(Math.abs(sa), 2 / n) * ry;
                if (i === 0) ctx.moveTo(x, y);
                else ctx.lineTo(x, y);
            }
        } else {
            // Polar scalloped curves for Pixel Cookie / Clover
            let lobes = 8;
            let amp = 0.13;
            if (shapeType === "cookie12") {
                lobes = 12;
                amp = 0.095;
            } else if (shapeType === "clover") {
                lobes = 4;
                amp = 0.19;
            } else if (shapeType === "cookie6") {
                lobes = 6;
                amp = 0.14;
            }
            const scale = 1.0 / (1.0 + amp);
            for (let i = 0; i <= steps; i++) {
                const a = (i / steps) * Math.PI * 2;
                const rMod = (1.0 + amp * Math.cos(lobes * a)) * scale;
                const x = cx + Math.cos(a) * rx * rMod;
                const y = cy + Math.sin(a) * ry * rMod;
                if (i === 0) ctx.moveTo(x, y);
                else ctx.lineTo(x, y);
            }
        }
        ctx.closePath();

        ctx.fillStyle = fillColor.toString();
        ctx.fill();

        if (strokeWidth > 0 && strokeColor.a > 0) {
            ctx.strokeStyle = strokeColor.toString();
            ctx.lineWidth = strokeWidth;
            ctx.stroke();
        }
    }
}
