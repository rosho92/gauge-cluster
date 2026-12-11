# Gauge Cluster

A macOS menu bar system monitor: one combined dashboard for CPU, GPU, RAM,
disk, sensors, network and battery, where every module expands in place to its
full detail view (history, breakdowns, top processes).

Requires macOS 14+ (Sonoma). Native Swift + SwiftUI, no dependencies,
no private frameworks, no helper daemons, no root.

## Build & run

```sh
swift run                     # dev run (menu bar item appears, no Dock icon)
scripts/bundle.sh             # build/GaugeCluster.app (universal, ad-hoc signed)
```

Or `open Package.swift` in Xcode.

## Layout

```
Sources/GaugeCluster/
  App/        entry point (MenuBarExtra + Settings scene)
  Core/       Snapshot model, Sampler (timer + history), RingBuffer
  Sensors/    one reader per subsystem (Mach, sysctl, IOKit, SMC, libproc)
  UI/         menu bar label, combined dashboard, reusable components
```

| Module   | Source |
|----------|--------|
| CPU      | `host_processor_info` per-core ticks, `hw.perflevel*` E/P split, `getloadavg`, `kern.boottime` |
| RAM      | `host_statistics64` (Activity Monitor definitions), `vm.swapusage`, `kern.memorystatus_vm_pressure_level` |
| GPU      | IOAccelerator `PerformanceStatistics` |
| Disk     | volume resource values, IOBlockStorageDriver statistics |
| Network  | `getifaddrs` AF_LINK counters + IPv4 addresses |
| Battery  | IOPowerSources + AppleSmartBattery (watts, cycles, health) |
| Sensors  | AppleSMC: enumerates **every** T/V/I/P key instead of a hard-coded model table; fans; system power |
| Processes| `proc_pid_rusage`: CPU, memory footprint, disk I/O per process |

## What makes it better than Stats (plan)

1. **One panel, full depth.** Combined dashboard by default; each module expands
   in place to the detail the old per-module popovers had. Expansion state persists.
2. **Sensor auto-discovery.** Reads whatever the SMC exposes, so new chips work
   on day one; a label table only adds friendly names.
3. **Light footprint.** Sampling runs off the main thread, the SMC sweep runs every
   5th tick, and the interval relaxes on battery.
4. **Dense menu bar cluster.** Two-row CPU/MEM/GPU/TEMP/NET label rendered as one
   template image.

## Roadmap

- [ ] CPU/GPU frequency, ANE usage and per-rail power via IOReport
- [ ] Per-process GPU time and network traffic
- [ ] Network latency/jitter, opt-in public IP, connectivity history
- [ ] SSD SMART health (wear, power-on hours)
- [ ] Persisted 24 h history with zoomable charts
- [ ] Threshold alerts (e.g. "CPU > 90% for 2 min", "swap growing") with notifications
- [ ] Per-module menu bar item customization and reorderable dashboard
- [ ] Per-chip friendly sensor names (M1–M4, Intel)
