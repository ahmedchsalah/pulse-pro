import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtCharts

ApplicationWindow {
    id: root
    visible: true
    width: 1440
    height: 920
    minimumWidth: 1100
    minimumHeight: 700
    title: backend.appName + " • System Monitor"
    color: "#080d18"

    readonly property string monoFont: "monospace"

    // ── live history buffers (60 samples) ───────────────────────────────
    property var cpuHistory:     []
    property var ramHistory:     []
    property var netSentHistory: []
    property var netRecvHistory: []
    property var diskIoRHistory: []
    property var diskIoWHistory: []

    // ── parsed JSON state ────────────────────────────────────────────────
    property var ramD:        ({})
    property var swapD:       ({})
    property var diskIoD:     ({})
    property var netRateD:    ({})
    property var netTotalsD:  ({})
    property var cpuInfoD:    ({})
    property var loadAvgD:    ({})
    property var sensorsD:    ([])
    property var diskDetailD: ([])
    property var processesD:  ([])
    property var procStatusD: ({})
    property var netIfaceD:   ([])
    property var batteryD:    null
    property var sysInfoD:    ({})

    // ── header stat strip (re-evaluated when its dependencies change) ─────
    property var headerStats: [
        { label: "HOST",    val: (sysInfoD.hostname || "—") },
        { label: "KERNEL",  val: (sysInfoD.kernel   || "—") },
        { label: "UPTIME",  val: backend.uptime },
        { label: "STORAGE", val: backend.disk.toFixed(0) + "%" },
        { label: "PROCS",   val: backend.procCount + "" },
    ]

    // ── live wall-clock ──────────────────────────────────────────────────
    property string clockStr: ""
    Timer {
        interval: 1000; running: true; repeat: true; triggeredOnStart: true
        onTriggered: root.clockStr = Qt.formatDateTime(new Date(), "ddd dd MMM  hh:mm:ss")
    }

    Component.onCompleted: {
        cpuInfoD    = JSON.parse(backend.cpuInfo)
        sysInfoD    = JSON.parse(backend.sysInfo)
        ramD        = JSON.parse(backend.ramDetail)
        swapD       = JSON.parse(backend.swapDetail)
        diskIoD     = JSON.parse(backend.diskIo)
        netRateD    = JSON.parse(backend.netRate)
        netTotalsD  = JSON.parse(backend.netTotals)
        loadAvgD    = JSON.parse(backend.loadAvg)
        sensorsD    = JSON.parse(backend.sensors)
        diskDetailD = JSON.parse(backend.diskDetail)
        processesD  = JSON.parse(backend.processes)
        procStatusD = JSON.parse(backend.procStatus)
        netIfaceD   = JSON.parse(backend.netIface)
        var b = backend.battery
        batteryD = (b !== "null") ? JSON.parse(b) : null
    }

    Connections {
        target: backend

        function onCpuChanged() {
            root.cpuHistory.push(backend.cpu)
            if (root.cpuHistory.length > 60) root.cpuHistory.shift()
            cpuLine.clear()
            for (var i = 0; i < root.cpuHistory.length; i++)
                cpuLine.append(i, root.cpuHistory[i])
        }
        function onRamChanged() {
            root.ramHistory.push(backend.ram)
            if (root.ramHistory.length > 60) root.ramHistory.shift()
            ramLine.clear()
            for (var i = 0; i < root.ramHistory.length; i++)
                ramLine.append(i, root.ramHistory[i])
        }
        function onRamDetailChanged()   { root.ramD  = JSON.parse(backend.ramDetail) }
        function onSwapDetailChanged()  { root.swapD = JSON.parse(backend.swapDetail) }
        function onLoadAvgChanged()     { root.loadAvgD  = JSON.parse(backend.loadAvg) }
        function onSensorsChanged()     { root.sensorsD  = JSON.parse(backend.sensors) }
        function onCpuInfoChanged()     { root.cpuInfoD  = JSON.parse(backend.cpuInfo) }
        function onDiskDetailChanged()  { root.diskDetailD = JSON.parse(backend.diskDetail) }
        function onProcessesChanged()   { root.processesD  = JSON.parse(backend.processes) }
        function onProcStatusChanged()  { root.procStatusD = JSON.parse(backend.procStatus) }
        function onNetIfaceChanged()    { root.netIfaceD   = JSON.parse(backend.netIface) }
        function onNetTotalsChanged()   { root.netTotalsD  = JSON.parse(backend.netTotals) }
        function onBatteryChanged() {
            var b = backend.battery
            root.batteryD = (b !== "null") ? JSON.parse(b) : null
        }
        function onDiskIoChanged() {
            root.diskIoD = JSON.parse(backend.diskIo)
            root.diskIoRHistory.push(root.diskIoD.read_mb_s)
            root.diskIoWHistory.push(root.diskIoD.write_mb_s)
            if (root.diskIoRHistory.length > 60) root.diskIoRHistory.shift()
            if (root.diskIoWHistory.length > 60) root.diskIoWHistory.shift()
            diskReadLine.clear(); diskWriteLine.clear()
            var maxV = 1
            for (var i = 0; i < root.diskIoRHistory.length; i++) {
                diskReadLine.append(i, root.diskIoRHistory[i])
                diskWriteLine.append(i, root.diskIoWHistory[i])
                if (root.diskIoRHistory[i] > maxV) maxV = root.diskIoRHistory[i]
                if (root.diskIoWHistory[i] > maxV) maxV = root.diskIoWHistory[i]
            }
            diskIoYAxis.max = maxV * 1.3
        }
        function onNetRateChanged() {
            root.netRateD = JSON.parse(backend.netRate)
            root.netSentHistory.push(root.netRateD.sent_kb_s)
            root.netRecvHistory.push(root.netRateD.recv_kb_s)
            if (root.netSentHistory.length > 60) root.netSentHistory.shift()
            if (root.netRecvHistory.length > 60) root.netRecvHistory.shift()
            netSentLine.clear(); netRecvLine.clear()
            var maxV = 1
            for (var i = 0; i < root.netSentHistory.length; i++) {
                netSentLine.append(i, root.netSentHistory[i])
                netRecvLine.append(i, root.netRecvHistory[i])
                if (root.netSentHistory[i] > maxV) maxV = root.netSentHistory[i]
                if (root.netRecvHistory[i] > maxV) maxV = root.netRecvHistory[i]
            }
            netYAxis.max = maxV * 1.3
        }
    }

    function pctColor(v) {
        if (v >= 85) return "#f87171"
        if (v >= 60) return "#fbbf24"
        return "#34d399"
    }
    function fmtKB(kb) {
        if (kb < 1024) return kb.toFixed(1) + " KB/s"
        return (kb / 1024).toFixed(2) + " MB/s"
    }
    function fmtSecs(s) {
        if (s === undefined || s === null || s < 0) return ""
        var h = Math.floor(s / 3600)
        var m = Math.floor((s % 3600) / 60)
        return h + "h " + m + "m"
    }
    function tempColor(t) {
        if (t >= 80) return "#f87171"
        if (t >= 60) return "#fbbf24"
        return "#34d399"
    }

    // ════════════════════════════════════════════════════════════════════
    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        // ── HEADER ──────────────────────────────────────────────────────
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 54
            color: "#0d1525"

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 20
                anchors.rightMargin: 20
                spacing: 0

                Row {
                    spacing: 10
                    Rectangle {
                        width: 10; height: 10; radius: 5; color: "#38bdf8"
                        anchors.verticalCenter: parent.verticalCenter
                        SequentialAnimation on opacity {
                            loops: Animation.Infinite
                            NumberAnimation { to: 0.3; duration: 900 }
                            NumberAnimation { to: 1.0; duration: 900 }
                        }
                    }
                    Text {
                        text: backend.appName.toUpperCase()
                        color: "#f0f6ff"; font.pixelSize: 17; font.bold: true; font.letterSpacing: 2
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    Text {
                        text: "• System Monitor"
                        color: "#475569"; font.pixelSize: 13
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                Item { Layout.fillWidth: true }

                Row {
                    spacing: 18
                    Repeater {
                        model: root.headerStats
                        delegate: Row {
                            spacing: 18
                            Column {
                                spacing: 2
                                Text { text: modelData.label; color: "#475569"; font.pixelSize: 9; font.letterSpacing: 1 }
                                Text { text: modelData.val.substring(0,24); color: "#94a3b8"; font.pixelSize: 12; font.family: monoFont }
                            }
                            Rectangle {
                                width: 1; height: 28; color: "#1a2740"
                                visible: index < root.headerStats.length - 1
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }
                    }
                    // Battery pill (conditional)
                    Column {
                        spacing: 2
                        visible: root.batteryD !== null
                        Text { text: "BATT"; color: "#475569"; font.pixelSize: 9; font.letterSpacing: 1 }
                        Text {
                            text: root.batteryD
                                  ? (root.batteryD.percent + "%"
                                     + (root.batteryD.plugged ? " ⚡"
                                        : (root.batteryD.secsleft > 0 ? "  " + fmtSecs(root.batteryD.secsleft) : "")))
                                  : ""
                            color: root.batteryD ? pctColor(root.batteryD.percent) : "#94a3b8"
                            font.pixelSize: 12; font.family: monoFont
                        }
                    }
                }
            }
            Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: "#1a2740" }
        }

        // ── SCROLL AREA ──────────────────────────────────────────────────
        ScrollView {
            id: scroll
            Layout.fillWidth: true
            Layout.fillHeight: true
            contentWidth: availableWidth
            clip: true
            ScrollBar.vertical.policy: ScrollBar.AsNeeded
            ScrollBar.horizontal.policy: ScrollBar.AlwaysOff

            ColumnLayout {
                width: scroll.availableWidth
                spacing: 14

                Item { Layout.preferredHeight: 4 }

                // ── ROW 1: CPU chart + RAM chart ─────────────────────────
                RowLayout {
                    Layout.fillWidth: true
                    Layout.leftMargin: 16; Layout.rightMargin: 16
                    Layout.preferredHeight: 240
                    spacing: 14

                    // CPU
                    Rectangle {
                        Layout.fillWidth: true; Layout.preferredWidth: 2
                        Layout.fillHeight: true
                        radius: 12; color: "#0d1525"
                        border.color: "#1a2740"; border.width: 1

                        ColumnLayout {
                            anchors.fill: parent; anchors.margins: 14; spacing: 8

                            RowLayout {
                                Layout.fillWidth: true
                                Text { text: "CPU"; color: "#38bdf8"; font.pixelSize: 11; font.bold: true; font.letterSpacing: 1 }
                                Item { Layout.fillWidth: true }
                                Row {
                                    spacing: 20
                                    Column {
                                        spacing: 1
                                        Text { text: "FREQ"; color: "#475569"; font.pixelSize: 9 }
                                        Text {
                                            text: (cpuInfoD.freq_mhz || 0) + " / " + (cpuInfoD.freq_max_mhz || 0) + " MHz"
                                            color: "#94a3b8"; font.pixelSize: 11; font.family: monoFont
                                        }
                                    }
                                    Column {
                                        spacing: 1
                                        Text { text: "CORES"; color: "#475569"; font.pixelSize: 9 }
                                        Text { text: (cpuInfoD.cores_physical||"?") + "p/" + (cpuInfoD.cores_logical||"?") + "t"; color: "#94a3b8"; font.pixelSize: 11; font.family: monoFont }
                                    }
                                    Column {
                                        spacing: 1
                                        Text { text: "TEMP"; color: "#475569"; font.pixelSize: 9 }
                                        Text {
                                            text: backend.cpuTemp >= 0 ? backend.cpuTemp + "°C" : "N/A"
                                            color: backend.cpuTemp >= 80 ? "#f87171" : backend.cpuTemp >= 60 ? "#fbbf24" : "#94a3b8"
                                            font.pixelSize: 11; font.family: monoFont
                                        }
                                    }
                                    Text {
                                        text: backend.cpu.toFixed(1) + "%"
                                        color: pctColor(backend.cpu)
                                        font.pixelSize: 24; font.bold: true; font.family: monoFont
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                }
                            }

                            ChartView {
                                Layout.fillWidth: true; Layout.fillHeight: true
                                backgroundColor: "transparent"; antialiasing: true
                                legend.visible: false
                                margins.top: 0; margins.bottom: 0; margins.left: 0; margins.right: 0

                                ValueAxis { id: cpuXAxis; min: 0; max: 59; visible: false; gridVisible: false }
                                ValueAxis {
                                    id: cpuYAxis; min: 0; max: 100
                                    labelsColor: "#475569"; gridLineColor: "#1a2740"
                                    labelsFont.pixelSize: 9; tickCount: 6; labelFormat: "%d%%"
                                }
                                LineSeries {
                                    id: cpuLine
                                    axisX: cpuXAxis; axisY: cpuYAxis
                                    color: "#38bdf8"; width: 2
                                }
                            }
                        }
                    }

                    // RAM
                    Rectangle {
                        Layout.fillWidth: true; Layout.preferredWidth: 1
                        Layout.fillHeight: true
                        radius: 12; color: "#0d1525"
                        border.color: "#1a2740"; border.width: 1

                        ColumnLayout {
                            anchors.fill: parent; anchors.margins: 14; spacing: 8

                            RowLayout {
                                Layout.fillWidth: true
                                Text { text: "MEMORY"; color: "#34d399"; font.pixelSize: 11; font.bold: true; font.letterSpacing: 1 }
                                Item { Layout.fillWidth: true }
                                Text {
                                    text: backend.ram.toFixed(1) + "%"
                                    color: pctColor(backend.ram)
                                    font.pixelSize: 24; font.bold: true; font.family: monoFont
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true; spacing: 4
                                Text {
                                    text: "RAM  " + (ramD.used_gb||0).toFixed(1) + " / " + (ramD.total_gb||0).toFixed(1) + " GB"
                                    color: "#94a3b8"; font.pixelSize: 11
                                }
                                Rectangle {
                                    Layout.fillWidth: true; height: 8; radius: 4; color: "#1a2740"
                                    Rectangle {
                                        width: parent.width * (backend.ram / 100)
                                        height: 8; radius: 4; color: pctColor(backend.ram)
                                    }
                                }
                                Row {
                                    spacing: 16
                                    Text { text: "cached " + (ramD.cached_gb||0).toFixed(1)+"GB";  color: "#475569"; font.pixelSize: 10 }
                                    Text { text: "buffers " + (ramD.buffers_gb||0).toFixed(1)+"GB"; color: "#475569"; font.pixelSize: 10 }
                                    Text { text: "free " + (ramD.available_gb||0).toFixed(1)+"GB";  color: "#475569"; font.pixelSize: 10 }
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true; spacing: 4
                                Text {
                                    text: "SWAP  " + (swapD.used_gb||0).toFixed(1) + " / " + (swapD.total_gb||0).toFixed(1) + " GB"
                                    color: "#94a3b8"; font.pixelSize: 11
                                }
                                Rectangle {
                                    Layout.fillWidth: true; height: 8; radius: 4; color: "#1a2740"
                                    Rectangle {
                                        width: (swapD.total_gb && swapD.total_gb > 0)
                                               ? parent.width * ((swapD.percent||0) / 100) : 0
                                        height: 8; radius: 4; color: "#fbbf24"
                                    }
                                }
                            }

                            ChartView {
                                Layout.fillWidth: true; Layout.fillHeight: true
                                backgroundColor: "transparent"; antialiasing: true
                                legend.visible: false
                                margins.top: 0; margins.bottom: 0; margins.left: 0; margins.right: 0

                                ValueAxis { id: ramXAxis; min: 0; max: 59; visible: false }
                                ValueAxis {
                                    id: ramYAxis; min: 0; max: 100
                                    labelsColor: "#475569"; gridLineColor: "#1a2740"
                                    labelsFont.pixelSize: 9; tickCount: 4; labelFormat: "%d%%"
                                }
                                LineSeries {
                                    id: ramLine
                                    axisX: ramXAxis; axisY: ramYAxis
                                    color: "#34d399"; width: 2
                                }
                            }
                        }
                    }
                }

                // ── ROW 2: Per-core bars + Load avg ──────────────────────
                RowLayout {
                    Layout.fillWidth: true
                    Layout.leftMargin: 16; Layout.rightMargin: 16
                    Layout.preferredHeight: 112
                    spacing: 14

                    Rectangle {
                        Layout.fillWidth: true; Layout.preferredWidth: 3
                        Layout.fillHeight: true
                        radius: 12; color: "#0d1525"
                        border.color: "#1a2740"; border.width: 1

                        ColumnLayout {
                            anchors.fill: parent; anchors.margins: 12; spacing: 6
                            Text { text: "PER-CORE"; color: "#38bdf8"; font.pixelSize: 10; font.bold: true; font.letterSpacing: 1 }
                            RowLayout {
                                Layout.fillWidth: true; Layout.fillHeight: true; spacing: 4
                                Repeater {
                                    model: {
                                        try { return JSON.parse(backend.cpuCores) } catch(e) { return [] }
                                    }
                                    delegate: ColumnLayout {
                                        Layout.fillWidth: true; Layout.fillHeight: true; spacing: 2
                                        Rectangle {
                                            Layout.fillWidth: true; Layout.fillHeight: true
                                            radius: 3; color: "#111d30"
                                            Rectangle {
                                                width: parent.width
                                                anchors.bottom: parent.bottom
                                                height: Math.max(2, parent.height * (modelData / 100))
                                                radius: 3
                                                color: modelData >= 85 ? "#f87171" : modelData >= 60 ? "#fbbf24" : "#38bdf8"
                                            }
                                        }
                                        Text {
                                            Layout.alignment: Qt.AlignHCenter
                                            text: modelData + "%"; color: "#475569"
                                            font.pixelSize: 8; font.family: monoFont
                                        }
                                    }
                                }
                            }
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true; Layout.preferredWidth: 1
                        Layout.fillHeight: true
                        radius: 12; color: "#0d1525"
                        border.color: "#1a2740"; border.width: 1

                        ColumnLayout {
                            anchors.fill: parent; anchors.margins: 12; spacing: 6
                            Text { text: "LOAD AVERAGE"; color: "#38bdf8"; font.pixelSize: 10; font.bold: true; font.letterSpacing: 1 }
                            Item {
                                Layout.fillWidth: true; Layout.fillHeight: true
                                Row {
                                    anchors.centerIn: parent
                                    spacing: 34
                                    Repeater {
                                        model: [
                                            { label: "1 min",  key: "1m"  },
                                            { label: "5 min",  key: "5m"  },
                                            { label: "15 min", key: "15m" },
                                        ]
                                        delegate: Column {
                                            spacing: 4
                                            Text {
                                                anchors.horizontalCenter: parent.horizontalCenter
                                                text: loadAvgD[modelData.key] !== undefined ? loadAvgD[modelData.key].toFixed(2) : "—"
                                                color: "#f0f6ff"; font.pixelSize: 20; font.bold: true; font.family: monoFont
                                            }
                                            Text {
                                                anchors.horizontalCenter: parent.horizontalCenter
                                                text: modelData.label; color: "#475569"; font.pixelSize: 10
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // ── ROW 2b: Temperature sensors (only if present) ─────────
                Rectangle {
                    Layout.fillWidth: true
                    Layout.leftMargin: 16; Layout.rightMargin: 16
                    Layout.preferredHeight: 64
                    visible: sensorsD.length > 0
                    radius: 12; color: "#0d1525"
                    border.color: "#1a2740"; border.width: 1
                    RowLayout {
                        anchors.fill: parent; anchors.margins: 12; spacing: 14
                        Text { text: "SENSORS"; color: "#f472b6"; font.pixelSize: 10; font.bold: true; font.letterSpacing: 1 }
                        Flow {
                            Layout.fillWidth: true; Layout.fillHeight: true; spacing: 18
                            Repeater {
                                model: sensorsD
                                delegate: Column {
                                    spacing: 1
                                    Text { text: modelData.label.substring(0,18); color: "#475569"; font.pixelSize: 9 }
                                    Text {
                                        text: modelData.current.toFixed(1) + "°C"
                                        color: tempColor(modelData.current)
                                        font.pixelSize: 15; font.bold: true; font.family: monoFont
                                    }
                                }
                            }
                        }
                    }
                }

                // ── ROW 3: Network + Disk I/O charts ─────────────────────
                RowLayout {
                    Layout.fillWidth: true
                    Layout.leftMargin: 16; Layout.rightMargin: 16
                    Layout.preferredHeight: 210
                    spacing: 14

                    Rectangle {
                        Layout.fillWidth: true; Layout.fillHeight: true
                        radius: 12; color: "#0d1525"
                        border.color: "#1a2740"; border.width: 1
                        ColumnLayout {
                            anchors.fill: parent; anchors.margins: 14; spacing: 8
                            RowLayout {
                                Layout.fillWidth: true
                                Text { text: "NETWORK"; color: "#a78bfa"; font.pixelSize: 11; font.bold: true; font.letterSpacing: 1 }
                                Text {
                                    text: "Σ ↑" + (netTotalsD.sent_gb||0).toFixed(1) + " ↓" + (netTotalsD.recv_gb||0).toFixed(1) + " GB"
                                    color: "#475569"; font.pixelSize: 10; font.family: monoFont
                                }
                                Item { Layout.fillWidth: true }
                                Row {
                                    spacing: 16
                                    Row {
                                        spacing: 6
                                        Rectangle { width: 14; height: 3; radius: 1; color: "#38bdf8"; anchors.verticalCenter: parent.verticalCenter }
                                        Text { text: "↑ " + fmtKB(netRateD.sent_kb_s||0); color: "#94a3b8"; font.pixelSize: 12; font.family: monoFont }
                                    }
                                    Row {
                                        spacing: 6
                                        Rectangle { width: 14; height: 3; radius: 1; color: "#a78bfa"; anchors.verticalCenter: parent.verticalCenter }
                                        Text { text: "↓ " + fmtKB(netRateD.recv_kb_s||0); color: "#94a3b8"; font.pixelSize: 12; font.family: monoFont }
                                    }
                                }
                            }
                            ChartView {
                                Layout.fillWidth: true; Layout.fillHeight: true
                                backgroundColor: "transparent"; antialiasing: true
                                legend.visible: false
                                margins.top: 0; margins.bottom: 0; margins.left: 0; margins.right: 0
                                ValueAxis { id: netXAxis; min: 0; max: 59; visible: false }
                                ValueAxis {
                                    id: netYAxis; min: 0; max: 10
                                    labelsColor: "#475569"; gridLineColor: "#1a2740"
                                    labelsFont.pixelSize: 9; labelFormat: "%.0f KB/s"
                                }
                                LineSeries { id: netSentLine; axisX: netXAxis; axisY: netYAxis; color: "#38bdf8"; width: 2 }
                                LineSeries { id: netRecvLine; axisX: netXAxis; axisY: netYAxis; color: "#a78bfa"; width: 2 }
                            }
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true; Layout.fillHeight: true
                        radius: 12; color: "#0d1525"
                        border.color: "#1a2740"; border.width: 1
                        ColumnLayout {
                            anchors.fill: parent; anchors.margins: 14; spacing: 8
                            RowLayout {
                                Layout.fillWidth: true
                                Text { text: "DISK I/O"; color: "#fbbf24"; font.pixelSize: 11; font.bold: true; font.letterSpacing: 1 }
                                Item { Layout.fillWidth: true }
                                Row {
                                    spacing: 16
                                    Row {
                                        spacing: 6
                                        Rectangle { width: 14; height: 3; radius: 1; color: "#fbbf24"; anchors.verticalCenter: parent.verticalCenter }
                                        Text { text: "R " + (diskIoD.read_mb_s||0).toFixed(2) + " MB/s"; color: "#94a3b8"; font.pixelSize: 12; font.family: monoFont }
                                    }
                                    Row {
                                        spacing: 6
                                        Rectangle { width: 14; height: 3; radius: 1; color: "#f87171"; anchors.verticalCenter: parent.verticalCenter }
                                        Text { text: "W " + (diskIoD.write_mb_s||0).toFixed(2) + " MB/s"; color: "#94a3b8"; font.pixelSize: 12; font.family: monoFont }
                                    }
                                }
                            }
                            ChartView {
                                Layout.fillWidth: true; Layout.fillHeight: true
                                backgroundColor: "transparent"; antialiasing: true
                                legend.visible: false
                                margins.top: 0; margins.bottom: 0; margins.left: 0; margins.right: 0
                                ValueAxis { id: diskIoXAxis; min: 0; max: 59; visible: false }
                                ValueAxis {
                                    id: diskIoYAxis; min: 0; max: 10
                                    labelsColor: "#475569"; gridLineColor: "#1a2740"
                                    labelsFont.pixelSize: 9; labelFormat: "%.1f"
                                }
                                LineSeries { id: diskReadLine;  axisX: diskIoXAxis; axisY: diskIoYAxis; color: "#fbbf24"; width: 2 }
                                LineSeries { id: diskWriteLine; axisX: diskIoXAxis; axisY: diskIoYAxis; color: "#f87171"; width: 2 }
                            }
                        }
                    }
                }

                // ── ROW 4: Disk partitions + Net interfaces ───────────────
                RowLayout {
                    Layout.fillWidth: true
                    Layout.leftMargin: 16; Layout.rightMargin: 16
                    spacing: 14
                    Layout.preferredHeight: Math.max(diskCard.implicitHeight, ifaceCard.implicitHeight)

                    Rectangle {
                        id: diskCard
                        Layout.fillWidth: true; Layout.preferredWidth: 3
                        Layout.fillHeight: true
                        implicitHeight: diskCol.implicitHeight + 28
                        radius: 12; color: "#0d1525"
                        border.color: "#1a2740"; border.width: 1
                        ColumnLayout {
                            id: diskCol
                            anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
                            anchors.margins: 14; spacing: 8
                            Text { text: "DISK PARTITIONS"; color: "#fbbf24"; font.pixelSize: 11; font.bold: true; font.letterSpacing: 1 }
                            Repeater {
                                model: diskDetailD
                                delegate: ColumnLayout {
                                    Layout.fillWidth: true; spacing: 4
                                    RowLayout {
                                        Layout.fillWidth: true
                                        Text { text: modelData.mountpoint; color: "#f0f6ff"; font.pixelSize: 12; font.family: monoFont }
                                        Text { text: modelData.fstype; color: "#475569"; font.pixelSize: 10 }
                                        Item { Layout.fillWidth: true }
                                        Text {
                                            text: modelData.free_gb.toFixed(1) + " GB free"
                                            color: "#475569"; font.pixelSize: 10; font.family: monoFont
                                        }
                                        Text {
                                            text: modelData.used_gb.toFixed(1) + " / " + modelData.total_gb.toFixed(1) + " GB"
                                            color: "#94a3b8"; font.pixelSize: 11; font.family: monoFont
                                        }
                                        Text {
                                            text: modelData.percent.toFixed(0) + "%"
                                            color: pctColor(modelData.percent)
                                            font.pixelSize: 13; font.bold: true; font.family: monoFont
                                        }
                                    }
                                    Rectangle {
                                        Layout.fillWidth: true; height: 7; radius: 3; color: "#111d30"
                                        Rectangle {
                                            width: parent.width * (modelData.percent / 100)
                                            height: 7; radius: 3; color: pctColor(modelData.percent)
                                        }
                                    }
                                }
                            }
                        }
                    }

                    Rectangle {
                        id: ifaceCard
                        Layout.fillWidth: true; Layout.preferredWidth: 2
                        Layout.fillHeight: true
                        implicitHeight: ifaceCol.implicitHeight + 28
                        radius: 12; color: "#0d1525"
                        border.color: "#1a2740"; border.width: 1
                        ColumnLayout {
                            id: ifaceCol
                            anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
                            anchors.margins: 14; spacing: 8
                            Text { text: "NETWORK INTERFACES"; color: "#a78bfa"; font.pixelSize: 11; font.bold: true; font.letterSpacing: 1 }
                            Repeater {
                                model: netIfaceD.filter(function(n){ return n.is_up })
                                delegate: RowLayout {
                                    Layout.fillWidth: true; spacing: 10
                                    Rectangle { width: 8; height: 8; radius: 4; color: "#34d399"; Layout.alignment: Qt.AlignVCenter }
                                    Column {
                                        spacing: 2
                                        Text { text: modelData.name; color: "#f0f6ff"; font.pixelSize: 13; font.bold: true }
                                        Text { text: modelData.ip || "no IP"; color: "#94a3b8"; font.pixelSize: 11; font.family: monoFont }
                                    }
                                    Item { Layout.fillWidth: true }
                                    Text {
                                        text: modelData.speed_mb > 0 ? modelData.speed_mb + " Mb/s" : "—"
                                        color: "#475569"; font.pixelSize: 11; font.family: monoFont
                                    }
                                }
                            }
                        }
                    }
                }

                // ── ROW 5: Process table ──────────────────────────────────
                Rectangle {
                    Layout.fillWidth: true
                    Layout.leftMargin: 16; Layout.rightMargin: 16
                    Layout.preferredHeight: 56 + processesD.length * 32
                    radius: 12; color: "#0d1525"
                    border.color: "#1a2740"; border.width: 1
                    ColumnLayout {
                        anchors.fill: parent; anchors.margins: 14; spacing: 0
                        RowLayout {
                            Layout.fillWidth: true; Layout.preferredHeight: 28
                            Text { text: "TOP PROCESSES"; color: "#f87171"; font.pixelSize: 11; font.bold: true; font.letterSpacing: 1 }
                            Text {
                                text: "  running " + (procStatusD.running||0) + " • sleeping " + (procStatusD.sleeping||0)
                                color: "#475569"; font.pixelSize: 10; font.family: monoFont
                            }
                            Item { Layout.fillWidth: true }
                            Row {
                                spacing: 0
                                Text { text: "PID";    width: 70;  color: "#475569"; font.pixelSize: 10; horizontalAlignment: Text.AlignRight }
                                Text { text: "  NAME"; width: 180; color: "#475569"; font.pixelSize: 10 }
                                Text { text: "CPU%";   width: 80;  color: "#475569"; font.pixelSize: 10; horizontalAlignment: Text.AlignRight }
                                Text { text: "MEM%";   width: 80;  color: "#475569"; font.pixelSize: 10; horizontalAlignment: Text.AlignRight }
                                Text { text: "STATUS"; width: 90;  color: "#475569"; font.pixelSize: 10; horizontalAlignment: Text.AlignRight }
                            }
                        }
                        Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: "#1a2740" }
                        Repeater {
                            model: processesD
                            delegate: ColumnLayout {
                                Layout.fillWidth: true; spacing: 0
                                RowLayout {
                                    Layout.fillWidth: true; Layout.preferredHeight: 32
                                    Text { text: (index+1)+"."; Layout.preferredWidth: 24; color: "#475569"; font.pixelSize: 11; font.family: monoFont }
                                    Item { Layout.fillWidth: true }
                                    Row {
                                        spacing: 0
                                        Text { text: (modelData.pid||"—")+""; width: 70; color: "#475569"; font.pixelSize: 11; font.family: monoFont; horizontalAlignment: Text.AlignRight }
                                        Text { text: "  " + (modelData.name||"—").substring(0,22); width: 180; color: "#f0f6ff"; font.pixelSize: 12; font.family: monoFont }
                                        Text {
                                            text: (modelData.cpu_percent||0).toFixed(1)+"%"
                                            width: 80; color: pctColor(modelData.cpu_percent||0)
                                            font.pixelSize: 12; font.bold: true; font.family: monoFont; horizontalAlignment: Text.AlignRight
                                        }
                                        Text {
                                            text: (modelData.memory_percent||0).toFixed(1)+"%"
                                            width: 80; color: "#94a3b8"; font.pixelSize: 12; font.family: monoFont; horizontalAlignment: Text.AlignRight
                                        }
                                        Text {
                                            text: modelData.status||"—"; width: 90
                                            color: modelData.status === "running" ? "#34d399" : "#475569"
                                            font.pixelSize: 11; font.family: monoFont; horizontalAlignment: Text.AlignRight
                                        }
                                    }
                                }
                                Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: "#111d30" }
                            }
                        }
                    }
                }

                Item { Layout.preferredHeight: 16 }
            }
        }

        // ── FOOTER ──────────────────────────────────────────────────────
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 30
            color: "#0d1525"
            Rectangle { anchors.top: parent.top; width: parent.width; height: 1; color: "#1a2740" }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 20
                anchors.rightMargin: 20
                spacing: 18

                Text {
                    text: backend.appName + " v" + backend.appVersion
                    color: "#64748b"; font.pixelSize: 11; font.bold: true; font.family: monoFont
                }
                Rectangle { width: 1; height: 14; color: "#1a2740"; Layout.alignment: Qt.AlignVCenter }
                Text {
                    text: (sysInfoD.os || "—") + "  •  " + (sysInfoD.arch || "—")
                    color: "#475569"; font.pixelSize: 11; font.family: monoFont
                }
                Item { Layout.fillWidth: true }
                Text {
                    text: root.clockStr
                    color: "#94a3b8"; font.pixelSize: 11; font.family: monoFont
                }
            }
        }
    }
}
