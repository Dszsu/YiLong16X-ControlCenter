import QtQuick
import md3.Core

Item {
    id: editor
    property var steps: []
    property int cpuMaxRpm: 5000
    property int gpuMaxRpm: 5400
    property int liveCpuTemp: 0
    property int liveGpuTemp: 0
    property int editTarget: 0 // 0 = CPU, 1 = GPU, 2 = Sync both
    property int activeStep: -1
    property int hoveredStep: -1

    signal stepsModified(var updatedSteps)

    implicitHeight: 224

    readonly property color cpuColor: StyleManager.isDarkTheme ? "#FF7849" : "#EA580C"
    readonly property color gpuColor: StyleManager.isDarkTheme ? "#22C55E" : "#059669"

    readonly property real padL: 48
    readonly property real padR: 22
    readonly property real padT: 22
    readonly property real padB: 32

    function maxRpmForTarget(target) {
        return target === 1 ? Math.max(1000, gpuMaxRpm) : Math.max(1000, cpuMaxRpm)
    }

    function rawToPercent(raw, maxRpm) {
        if (maxRpm <= 0) return 0
        return Math.max(0, Math.min(100, Math.round(raw * 10000 / maxRpm)))
    }

    function percentToRaw(pct, maxRpm) {
        if (maxRpm <= 0) return 0
        return Math.max(0, Math.min(Math.floor(maxRpm / 100), Math.round(pct * maxRpm / 10000)))
    }

    function stepTemp(i) {
        if (!steps || i >= steps.length) return (i + 1) * 10
        var s = steps[i]
        var t = (editTarget === 1) ? s.gpu_up : s.cpu_up
        if (t >= 200 || t === 0) return Math.min(100, (i + 1) * 10)
        return Math.max(10, Math.min(100, t))
    }

    function xForTemp(t) {
        var w = Math.max(1, width - padL - padR)
        return padL + (Math.max(0, Math.min(100, t)) / 100.0) * w
    }

    function yForPercent(pct) {
        var h = Math.max(1, height - padT - padB)
        return padT + (1.0 - Math.max(0, Math.min(100, pct)) / 100.0) * h
    }

    function percentForY(py) {
        var h = Math.max(1, height - padT - padB)
        var pct = (1.0 - (py - padT) / h) * 100.0
        return Math.max(0, Math.min(100, Math.round(pct)))
    }

    onStepsChanged: canvas.requestPaint()
    onEditTargetChanged: canvas.requestPaint()
    onLiveCpuTempChanged: canvas.requestPaint()
    onLiveGpuTempChanged: canvas.requestPaint()
    onActiveStepChanged: canvas.requestPaint()
    onHoveredStepChanged: canvas.requestPaint()
    Connections {
        target: StyleManager
        function onCurrentSchemeChanged() { canvas.requestPaint() }
    }

    Canvas {
        id: canvas
        anchors.fill: parent
        antialiasing: true

        onPaint: {
            var ctx = getContext("2d")
            ctx.reset()
            var w = width - editor.padL - editor.padR
            var h = height - editor.padT - editor.padB
            if (w <= 10 || h <= 10) return

            ctx.font = "11px 'Microsoft YaHei UI'"
            ctx.lineWidth = 1
            for (var p = 0; p <= 100; p += 20) {
                var y = editor.yForPercent(p)
                ctx.strokeStyle = Theme.color.outlineVariant
                ctx.beginPath()
                ctx.moveTo(editor.padL, y)
                ctx.lineTo(editor.padL + w, y)
                ctx.stroke()

                ctx.fillStyle = Theme.color.onSurfaceVariantColor
                ctx.textAlign = "right"
                ctx.fillText(p + "%", editor.padL - 8, y + 4)
            }

            for (var t = 0; t <= 100; t += 20) {
                var x = editor.xForTemp(t)
                ctx.strokeStyle = Theme.color.outlineVariant
                ctx.beginPath()
                ctx.moveTo(x, editor.padT)
                ctx.lineTo(x, editor.padT + h)
                ctx.stroke()

                ctx.fillStyle = Theme.color.onSurfaceVariantColor
                ctx.textAlign = "center"
                ctx.fillText(t + "°C", x, editor.padT + h + 20)
            }

            var liveTemp = editor.editTarget === 1 ? editor.liveGpuTemp : editor.liveCpuTemp
            if (liveTemp > 0) {
                var lx = editor.xForTemp(liveTemp)
                ctx.save()
                ctx.setLineDash([4, 4])
                ctx.strokeStyle = editor.editTarget === 1 ? editor.gpuColor : editor.cpuColor
                ctx.lineWidth = 1.8
                ctx.beginPath()
                ctx.moveTo(lx, editor.padT)
                ctx.lineTo(lx, editor.padT + h)
                ctx.stroke()
                ctx.restore()
            }

            if (!editor.steps || editor.steps.length < 10) return

            function drawCurve(isGpu, isPrimary) {
                var maxRpm = isGpu ? editor.gpuMaxRpm : editor.cpuMaxRpm
                var strokeCol = Qt.color(isGpu ? editor.gpuColor : editor.cpuColor)
                var pts = []
                for (var i = 0; i < 10; ++i) {
                    var s = editor.steps[i]
                    var raw = isGpu ? s.gpu_speed : s.cpu_speed
                    var tempVal = isGpu ? s.gpu_up : s.cpu_up
                    if (tempVal >= 200 || tempVal === 0) tempVal = Math.min(100, (i + 1) * 10)
                    var pct = editor.rawToPercent(raw, maxRpm)
                    pts.push({ x: editor.xForTemp(tempVal), y: editor.yForPercent(pct) })
                }

                if (isPrimary) {
                    var grad = ctx.createLinearGradient(0, editor.padT, 0, editor.padT + h)
                    grad.addColorStop(0, Qt.rgba(strokeCol.r, strokeCol.g, strokeCol.b, 0.30))
                    grad.addColorStop(1, Qt.rgba(strokeCol.r, strokeCol.g, strokeCol.b, 0.02))
                    ctx.beginPath()
                    ctx.moveTo(pts[0].x, editor.padT + h)
                    for (var a = 0; a < pts.length; ++a) ctx.lineTo(pts[a].x, pts[a].y)
                    ctx.lineTo(pts[pts.length - 1].x, editor.padT + h)
                    ctx.closePath()
                    ctx.fillStyle = grad
                    ctx.fill()
                }

                ctx.beginPath()
                for (var j = 0; j < pts.length; ++j) {
                    if (j === 0) ctx.moveTo(pts[j].x, pts[j].y)
                    else ctx.lineTo(pts[j].x, pts[j].y)
                }
                ctx.lineWidth = isPrimary ? 2.8 : 1.5
                ctx.strokeStyle = isPrimary ? strokeCol : Qt.rgba(strokeCol.r, strokeCol.g, strokeCol.b, 0.45)
                ctx.stroke()

                if (isPrimary) {
                    for (var k = 0; k < pts.length; ++k) {
                        var isFocused = (k === editor.activeStep || k === editor.hoveredStep)
                        if (isFocused) {
                            ctx.beginPath()
                            ctx.arc(pts[k].x, pts[k].y, 13, 0, Math.PI * 2)
                            ctx.fillStyle = Qt.rgba(strokeCol.r, strokeCol.g, strokeCol.b, 0.22)
                            ctx.fill()
                        }
                        var radius = isFocused ? 8 : (k === 0 ? 4.5 : 6)
                        ctx.beginPath()
                        ctx.arc(pts[k].x, pts[k].y, radius, 0, Math.PI * 2)
                        ctx.fillStyle = k === 0 ? Theme.color.outline : strokeCol
                        ctx.fill()
                        ctx.lineWidth = 2.2
                        ctx.strokeStyle = Theme.color.surfaceContainerLow
                        ctx.stroke()
                    }
                }
            }

            if (editor.editTarget === 1) {
                drawCurve(false, false)
                drawCurve(true, true)
            } else {
                drawCurve(true, false)
                drawCurve(false, true)
            }
        }
    }

    Rectangle {
        id: tooltip
        readonly property bool shown: (editor.activeStep >= 0 || editor.hoveredStep >= 0) && editor.steps && editor.steps.length === 10
        visible: opacity > 0.01
        opacity: shown ? 1.0 : 0.0
        scale: shown ? 1.0 : 0.88
        Behavior on opacity { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutBack } }
        Behavior on x { NumberAnimation { duration: 75; easing.type: Easing.OutQuad } }
        Behavior on y { NumberAnimation { duration: 75; easing.type: Easing.OutQuad } }
        radius: 12
        color: Theme.color.inverseSurface
        implicitHeight: 30
        implicitWidth: tipText.implicitWidth + 18
        z: 10

        readonly property int idx: editor.activeStep >= 0 ? editor.activeStep : Math.max(0, editor.hoveredStep)
        readonly property var stepObj: (editor.steps && editor.steps.length === 10) ? editor.steps[idx] : null
        readonly property int rawSpeed: stepObj ? (editor.editTarget === 1 ? stepObj.gpu_speed : stepObj.cpu_speed) : 0
        readonly property int maxRpm: editor.maxRpmForTarget(editor.editTarget === 1 ? 1 : 0)
        readonly property int pct: editor.rawToPercent(rawSpeed, maxRpm)
        readonly property int tempVal: editor.stepTemp(idx)

        x: Math.max(editor.padL, Math.min(editor.width - width - 8, editor.xForTemp(tempVal) - width / 2))
        y: Math.max(4, editor.yForPercent(pct) - 40)

        Text {
            id: tipText
            anchors.centerIn: parent
            color: Theme.color.inverseOnSurface
            font.pixelSize: 12
            font.weight: Font.DemiBold
            text: "档位 " + tooltip.idx + " · " + tooltip.tempVal + "°C · "
                  + tooltip.pct + "% (" + (tooltip.rawSpeed * 100) + " RPM)"
        }
    }

    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: (editor.hoveredStep >= 1 || editor.activeStep >= 1) ? Qt.SizeVerCursor : Qt.ArrowCursor

        function findNearestStep(mx, my) {
            if (!editor.steps || editor.steps.length < 10) return -1
            var isGpu = (editor.editTarget === 1)
            var maxRpm = editor.maxRpmForTarget(editor.editTarget)
            var best = -1
            var bestDist = 26
            for (var i = 0; i < 10; ++i) {
                var s = editor.steps[i]
                var raw = isGpu ? s.gpu_speed : s.cpu_speed
                var px = editor.xForTemp(editor.stepTemp(i))
                var py = editor.yForPercent(editor.rawToPercent(raw, maxRpm))
                var d = Math.hypot(mx - px, my - py)
                if (d < bestDist) {
                    bestDist = d
                    best = i
                }
            }
            return best
        }

        function dragStepToY(idx, my) {
            if (idx < 1 || !editor.steps || editor.steps.length < 10) return
            var pct = editor.percentForY(my)
            var copy = []
            for (var i = 0; i < 10; ++i) {
                var o = editor.steps[i]
                copy.push({
                    cpu_speed: o.cpu_speed,
                    gpu_speed: o.gpu_speed,
                    cpu_down: o.cpu_down,
                    cpu_up: o.cpu_up,
                    gpu_down: o.gpu_down,
                    gpu_up: o.gpu_up
                })
            }

            if (editor.editTarget === 0 || editor.editTarget === 2) {
                var rawCpu = editor.percentToRaw(pct, editor.cpuMaxRpm)
                copy[idx].cpu_speed = rawCpu
                for (var a = 1; a < idx; ++a) if (copy[a].cpu_speed > rawCpu) copy[a].cpu_speed = rawCpu
                for (var b = idx + 1; b < 10; ++b) if (copy[b].cpu_speed < rawCpu) copy[b].cpu_speed = rawCpu
            }
            if (editor.editTarget === 1 || editor.editTarget === 2) {
                var rawGpu = editor.percentToRaw(pct, editor.gpuMaxRpm)
                copy[idx].gpu_speed = rawGpu
                for (var c = 1; c < idx; ++c) if (copy[c].gpu_speed > rawGpu) copy[c].gpu_speed = rawGpu
                for (var d = idx + 1; d < 10; ++d) if (copy[d].gpu_speed < rawGpu) copy[d].gpu_speed = rawGpu
            }

            editor.steps = copy
            editor.stepsModified(copy)
            canvas.requestPaint()
        }

        onPressed: function(mouse) {
            var hit = findNearestStep(mouse.x, mouse.y)
            if (hit >= 1) {
                editor.activeStep = hit
                dragStepToY(hit, mouse.y)
            }
        }

        onPositionChanged: function(mouse) {
            if (pressed && editor.activeStep >= 1) {
                dragStepToY(editor.activeStep, mouse.y)
            } else {
                editor.hoveredStep = findNearestStep(mouse.x, mouse.y)
            }
        }

        onReleased: editor.activeStep = -1
        onExited: if (!pressed) editor.hoveredStep = -1
    }
}
