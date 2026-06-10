"""System metrics collection — thin, cached wrappers over psutil."""

import psutil
import platform
import time
import os

_prev_net = None
_prev_net_time = None
_prev_disk_io = None
_prev_disk_io_time = None

# Cache the per-core snapshot so cpu() and cpu_per_core() don't double-sample
_last_cpu_snapshot = None
_last_cpu_snapshot_time = None


def _refresh_cpu_snapshot():
    """Call psutil.cpu_percent once per tick and cache it."""
    global _last_cpu_snapshot, _last_cpu_snapshot_time
    now = time.time()
    # Re-sample at most once per 0.5 s to avoid double-sampling in the same tick
    if _last_cpu_snapshot_time is None or (now - _last_cpu_snapshot_time) >= 0.5:
        _last_cpu_snapshot = psutil.cpu_percent(interval=None, percpu=True)
        _last_cpu_snapshot_time = now
    return _last_cpu_snapshot


def cpu():
    cores = _refresh_cpu_snapshot()
    return round(sum(cores) / len(cores), 1) if cores else 0.0


def cpu_per_core():
    return [round(x, 1) for x in _refresh_cpu_snapshot()]


def cpu_freq():
    freq = psutil.cpu_freq()
    if freq:
        return {
            "current": round(freq.current, 0),
            "min": round(freq.min, 0),
            "max": round(freq.max, 0),
        }
    return {"current": 0, "min": 0, "max": 0}


def cpu_temp():
    try:
        temps = psutil.sensors_temperatures()
        if not temps:
            return -1
        for key in ("coretemp", "k10temp", "cpu_thermal"):
            if key in temps and temps[key]:
                return round(temps[key][0].current, 1)
        # Fallback: first available sensor
        for entries in temps.values():
            if entries:
                return round(entries[0].current, 1)
    except Exception:
        pass
    return -1


def sensors_temps():
    """All temperature sensors, flattened to a small list for display."""
    out = []
    try:
        temps = psutil.sensors_temperatures()
        for chip, entries in (temps or {}).items():
            for e in entries:
                out.append({
                    "label": (e.label or chip),
                    "current": round(e.current, 1) if e.current is not None else 0.0,
                    "high": round(e.high, 1) if e.high else 0.0,
                })
    except Exception:
        pass
    return out[:8]


def cpu_info():
    count_logical = psutil.cpu_count(logical=True)
    count_physical = psutil.cpu_count(logical=False)
    freq = cpu_freq()
    return {
        "cores_physical": count_physical or 0,
        "cores_logical": count_logical or 0,
        "freq_mhz": freq["current"],
        "freq_max_mhz": freq["max"],
    }


def load_avg():
    try:
        la = os.getloadavg()
        return {"1m": round(la[0], 2), "5m": round(la[1], 2), "15m": round(la[2], 2)}
    except (AttributeError, OSError):
        # Windows has no load average
        return {"1m": 0.0, "5m": 0.0, "15m": 0.0}


def ram():
    return round(psutil.virtual_memory().percent, 1)


def ram_detail():
    vm = psutil.virtual_memory()
    return {
        "total_gb":     round(vm.total     / 1e9, 2),
        "used_gb":      round(vm.used      / 1e9, 2),
        "available_gb": round(vm.available / 1e9, 2),
        "cached_gb":    round(getattr(vm, "cached",  0) / 1e9, 2),
        "buffers_gb":   round(getattr(vm, "buffers", 0) / 1e9, 2),
        "percent":      round(vm.percent, 1),
    }


def swap_detail():
    sw = psutil.swap_memory()
    return {
        "total_gb": round(sw.total / 1e9, 2),
        "used_gb":  round(sw.used  / 1e9, 2),
        "percent":  round(sw.percent, 1),
    }


def disk():
    return round(psutil.disk_usage(os.path.abspath(os.sep)).percent, 1)


# Pseudo / virtual filesystems that aren't real disks worth showing.
_VIRTUAL_FSTYPES = {
    "squashfs", "tmpfs", "devtmpfs", "overlay", "overlayfs", "aufs",
    "proc", "sysfs", "cgroup", "cgroup2", "pstore", "securityfs",
    "debugfs", "tracefs", "configfs", "fusectl", "mqueue", "hugetlbfs",
    "ramfs", "autofs", "binfmt_misc", "devpts", "efivarfs", "fuse.gvfsd-fuse",
    "fuse.portal", "nsfs",
}


def disk_detail():
    partitions = []
    for part in psutil.disk_partitions(all=False):
        # Skip snap/loop mounts and other virtual filesystems — they are
        # read-only pseudo-mounts permanently at 100% and only add noise.
        if part.fstype.lower() in _VIRTUAL_FSTYPES:
            continue
        if part.device.startswith("/dev/loop"):
            continue
        if part.mountpoint.startswith(("/snap", "/sys", "/proc", "/run", "/dev")):
            continue
        try:
            usage = psutil.disk_usage(part.mountpoint)
            partitions.append({
                "device":     part.device,
                "mountpoint": part.mountpoint,
                "fstype":     part.fstype,
                "total_gb":   round(usage.total / 1e9, 2),
                "used_gb":    round(usage.used  / 1e9, 2),
                "free_gb":    round(usage.free  / 1e9, 2),
                "percent":    round(usage.percent, 1),
            })
        except (PermissionError, OSError):
            pass
    return partitions


def disk_io_rate():
    global _prev_disk_io, _prev_disk_io_time
    now = time.time()
    current = psutil.disk_io_counters()
    if current is None:
        return {"read_mb_s": 0.0, "write_mb_s": 0.0}

    if _prev_disk_io is None or _prev_disk_io_time is None:
        _prev_disk_io = current
        _prev_disk_io_time = now
        return {"read_mb_s": 0.0, "write_mb_s": 0.0}

    dt = now - _prev_disk_io_time
    if dt <= 0:
        return {"read_mb_s": 0.0, "write_mb_s": 0.0}

    read_rate  = (current.read_bytes  - _prev_disk_io.read_bytes)  / dt / 1e6
    write_rate = (current.write_bytes - _prev_disk_io.write_bytes) / dt / 1e6

    _prev_disk_io      = current
    _prev_disk_io_time = now

    return {
        "read_mb_s":  round(max(0, read_rate),  2),
        "write_mb_s": round(max(0, write_rate), 2),
    }


def net_rate():
    global _prev_net, _prev_net_time
    now = time.time()
    current = psutil.net_io_counters()

    if _prev_net is None or _prev_net_time is None:
        _prev_net      = current
        _prev_net_time = now
        return {"sent_kb_s": 0.0, "recv_kb_s": 0.0}

    dt = now - _prev_net_time
    if dt <= 0:
        return {"sent_kb_s": 0.0, "recv_kb_s": 0.0}

    sent_rate = (current.bytes_sent - _prev_net.bytes_sent) / dt / 1024
    recv_rate = (current.bytes_recv - _prev_net.bytes_recv) / dt / 1024

    _prev_net      = current
    _prev_net_time = now

    return {
        "sent_kb_s": round(max(0, sent_rate), 1),
        "recv_kb_s": round(max(0, recv_rate), 1),
    }


def net_totals():
    """Cumulative bytes transferred since boot, in GB."""
    c = psutil.net_io_counters()
    if c is None:
        return {"sent_gb": 0.0, "recv_gb": 0.0}
    return {
        "sent_gb": round(c.bytes_sent / 1e9, 2),
        "recv_gb": round(c.bytes_recv / 1e9, 2),
    }


def net_interfaces():
    stats = psutil.net_if_stats()
    addrs = psutil.net_if_addrs()
    result = []
    for name, st in stats.items():
        ip = ""
        for addr in addrs.get(name, []):
            if addr.family.name == "AF_INET":
                ip = addr.address
                break
        result.append({
            "name":     name,
            "is_up":    st.isup,
            "speed_mb": st.speed,
            "ip":       ip,
        })
    return result


def processes_top(n=10):
    procs = []
    for p in psutil.process_iter(["pid", "name", "cpu_percent", "memory_percent", "status"]):
        try:
            procs.append(p.info)
        except (psutil.NoSuchProcess, psutil.AccessDenied):
            pass
    procs.sort(key=lambda x: x.get("cpu_percent") or 0, reverse=True)
    return procs[:n]


def process_count():
    return len(psutil.pids())


def process_status_counts():
    """Breakdown of processes by status (running / sleeping / etc.)."""
    counts = {}
    for p in psutil.process_iter(["status"]):
        try:
            s = p.info.get("status") or "unknown"
            counts[s] = counts.get(s, 0) + 1
        except (psutil.NoSuchProcess, psutil.AccessDenied):
            pass
    return counts


def uptime_seconds():
    return int(time.time() - psutil.boot_time())


def uptime_str():
    secs  = uptime_seconds()
    days  = secs // 86400
    hours = (secs % 86400) // 3600
    mins  = (secs % 3600)  // 60
    if days > 0:
        return f"{days}d {hours}h {mins}m"
    if hours > 0:
        return f"{hours}h {mins}m"
    return f"{mins}m"


def battery():
    try:
        b = psutil.sensors_battery()
        if b:
            return {
                "percent": round(b.percent, 1),
                "plugged": b.power_plugged,
                "secsleft": b.secsleft if b.secsleft != psutil.POWER_TIME_UNLIMITED else -1,
            }
    except Exception:
        pass
    return None


def sys_info():
    return {
        "hostname": platform.node(),
        "os":       f"{platform.system()} {platform.release()}",
        "arch":     platform.machine(),
        "kernel":   platform.uname().release,
    }
