import sys
import json
import os

from PySide6.QtWidgets import QApplication
from PySide6.QtGui import QIcon
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtCore import QObject, QTimer, Property, Signal
import PySide6.QtCharts  # noqa: F401  — must be imported before the QML engine loads

from pulsepro import system, __version__, __app_name__


def _resource_dir():
    """Locate bundled resources for both normal installs and frozen binaries."""
    if getattr(sys, "frozen", False) and hasattr(sys, "_MEIPASS"):
        return os.path.join(sys._MEIPASS, "pulsepro", "resources")
    return os.path.join(os.path.dirname(os.path.abspath(__file__)), "resources")


class SystemBridge(QObject):

    # ── signals ──────────────────────────────────────────────────────────
    cpuChanged          = Signal()
    cpuCoresChanged     = Signal()
    cpuTempChanged      = Signal()
    cpuInfoChanged      = Signal()
    loadAvgChanged      = Signal()
    sensorsChanged      = Signal()

    ramChanged          = Signal()
    ramDetailChanged    = Signal()
    swapDetailChanged   = Signal()

    diskChanged         = Signal()
    diskDetailChanged   = Signal()
    diskIoChanged       = Signal()

    netRateChanged      = Signal()
    netTotalsChanged    = Signal()
    netIfaceChanged     = Signal()

    processesChanged    = Signal()
    procCountChanged    = Signal()
    procStatusChanged   = Signal()

    uptimeChanged       = Signal()
    batteryChanged      = Signal()
    sysInfoChanged      = Signal()

    def __init__(self):
        super().__init__()

        # Cached values
        self._cpu           = 0.0
        self._cpu_cores     = "[]"
        self._cpu_temp      = -1.0
        self._cpu_info      = "{}"
        self._load_avg      = "{}"
        self._sensors       = "[]"

        self._ram           = 0.0
        self._ram_detail    = "{}"
        self._swap_detail   = "{}"

        self._disk          = 0.0
        self._disk_detail   = "[]"
        self._disk_io       = "{}"

        self._net_rate      = "{}"
        self._net_totals    = "{}"
        self._net_iface     = "[]"

        self._processes     = "[]"
        self._proc_count    = 0
        self._proc_status   = "{}"

        self._uptime        = "0m"
        self._battery       = "null"
        self._sys_info      = "{}"
        self._app_version   = __version__

        # Populate static info once
        self._sys_info = json.dumps(system.sys_info())
        self._cpu_info = json.dumps(system.cpu_info())

        # Create timers but do NOT start them yet
        self._fast_timer = QTimer()
        self._fast_timer.timeout.connect(self._update_fast)

        self._slow_timer = QTimer()
        self._slow_timer.timeout.connect(self._update_slow)

    def start(self):
        """Call this after the QML engine has loaded."""
        self._update_fast()
        self._update_slow()
        self._fast_timer.start(1000)
        self._slow_timer.start(5000)

    # ── update helpers ────────────────────────────────────────────────────

    def _update_fast(self):
        self._cpu = system.cpu()
        self.cpuChanged.emit()

        self._cpu_cores = json.dumps(system.cpu_per_core())
        self.cpuCoresChanged.emit()

        t = system.cpu_temp()
        if t != self._cpu_temp:
            self._cpu_temp = t
            self.cpuTempChanged.emit()

        self._load_avg = json.dumps(system.load_avg())
        self.loadAvgChanged.emit()

        self._ram = system.ram()
        self.ramChanged.emit()

        self._ram_detail = json.dumps(system.ram_detail())
        self.ramDetailChanged.emit()

        self._swap_detail = json.dumps(system.swap_detail())
        self.swapDetailChanged.emit()

        self._disk = system.disk()
        self.diskChanged.emit()

        self._disk_io = json.dumps(system.disk_io_rate())
        self.diskIoChanged.emit()

        self._net_rate = json.dumps(system.net_rate())
        self.netRateChanged.emit()

        self._net_totals = json.dumps(system.net_totals())
        self.netTotalsChanged.emit()

    def _update_slow(self):
        self._disk_detail = json.dumps(system.disk_detail())
        self.diskDetailChanged.emit()

        self._net_iface = json.dumps(system.net_interfaces())
        self.netIfaceChanged.emit()

        self._processes = json.dumps(system.processes_top(12))
        self.processesChanged.emit()

        self._proc_count = system.process_count()
        self.procCountChanged.emit()

        self._proc_status = json.dumps(system.process_status_counts())
        self.procStatusChanged.emit()

        self._sensors = json.dumps(system.sensors_temps())
        self.sensorsChanged.emit()

        self._uptime = system.uptime_str()
        self.uptimeChanged.emit()

        batt = system.battery()
        self._battery = json.dumps(batt) if batt else "null"
        self.batteryChanged.emit()

        self._cpu_info = json.dumps(system.cpu_info())
        self.cpuInfoChanged.emit()

    # ── properties ────────────────────────────────────────────────────────

    @Property(float, notify=cpuChanged)
    def cpu(self):
        return self._cpu

    @Property(str, notify=cpuCoresChanged)
    def cpuCores(self):
        return self._cpu_cores

    @Property(float, notify=cpuTempChanged)
    def cpuTemp(self):
        return self._cpu_temp

    @Property(str, notify=cpuInfoChanged)
    def cpuInfo(self):
        return self._cpu_info

    @Property(str, notify=loadAvgChanged)
    def loadAvg(self):
        return self._load_avg

    @Property(str, notify=sensorsChanged)
    def sensors(self):
        return self._sensors

    @Property(float, notify=ramChanged)
    def ram(self):
        return self._ram

    @Property(str, notify=ramDetailChanged)
    def ramDetail(self):
        return self._ram_detail

    @Property(str, notify=swapDetailChanged)
    def swapDetail(self):
        return self._swap_detail

    @Property(float, notify=diskChanged)
    def disk(self):
        return self._disk

    @Property(str, notify=diskDetailChanged)
    def diskDetail(self):
        return self._disk_detail

    @Property(str, notify=diskIoChanged)
    def diskIo(self):
        return self._disk_io

    @Property(str, notify=netRateChanged)
    def netRate(self):
        return self._net_rate

    @Property(str, notify=netTotalsChanged)
    def netTotals(self):
        return self._net_totals

    @Property(str, notify=netIfaceChanged)
    def netIface(self):
        return self._net_iface

    @Property(str, notify=processesChanged)
    def processes(self):
        return self._processes

    @Property(int, notify=procCountChanged)
    def procCount(self):
        return self._proc_count

    @Property(str, notify=procStatusChanged)
    def procStatus(self):
        return self._proc_status

    @Property(str, notify=uptimeChanged)
    def uptime(self):
        return self._uptime

    @Property(str, notify=batteryChanged)
    def battery(self):
        return self._battery

    @Property(str, notify=sysInfoChanged)
    def sysInfo(self):
        return self._sys_info

    @Property(str, constant=True)
    def appName(self):
        return __app_name__

    @Property(str, constant=True)
    def appVersion(self):
        return self._app_version


def main():
    app = QApplication(sys.argv)
    app.setApplicationName(__app_name__)
    app.setApplicationDisplayName(__app_name__)

    icon_path = os.path.join(_resource_dir(), "icon.svg")
    if os.path.exists(icon_path):
        app.setWindowIcon(QIcon(icon_path))

    engine = QQmlApplicationEngine()

    bridge = SystemBridge()
    engine.rootContext().setContextProperty("backend", bridge)

    engine.load(os.path.join(_resource_dir(), "Main.qml"))

    if not engine.rootObjects():
        return 1

    # Start polling AFTER QML is fully loaded
    bridge.start()

    return app.exec()


if __name__ == "__main__":
    sys.exit(main())
