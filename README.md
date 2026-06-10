# Pulse Pro

A real-time **graphical** system monitor for the desktop. Live charts for CPU,
memory, network and disk I/O, per-core load, temperature sensors, disk
partitions, network interfaces and a top-processes table — in a clean dark
dashboard.

![Pulse Pro](docs/screenshot.png)

## Features

- **CPU** — usage history chart, per-core bars, frequency, temperature, load average
- **Memory** — RAM & swap usage with cached/buffers/free breakdown and history chart
- **Network** — live up/down rate chart, totals since boot, per-interface IPs & link speed
- **Disk** — read/write I/O chart plus a real-partitions table (virtual/snap mounts filtered out)
- **Sensors** — all available temperature sensors
- **Processes** — top processes by CPU with a running/sleeping breakdown
- **At-a-glance header** — host, kernel, uptime, storage, process count and battery

## Install

### From source (developers)

```bash
pip install .
pulse-pro
```

### Standalone build (no Python required for end users)

A self-contained executable can be produced with PyInstaller:

```bash
pip install pyinstaller
./packaging/build.sh        # output in dist/pulse-pro
```

The resulting binary in `dist/` runs on its own — users don't need Python or
any packages installed.

## Run from a checkout

```bash
python -m pulsepro
```

## License

MIT — see [LICENSE](LICENSE).
