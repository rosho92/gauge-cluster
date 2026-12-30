<p align="center">
  <img src="docs/header.svg" alt="Gauge Cluster: every vital sign of your Mac, one click away." width="100%">
</p>

<p align="center">
  A free system monitor that lives in your Mac's menu bar.<br>
  Open source, nothing to sign up for, and your data never leaves your Mac.
</p>

<p align="center">
  <a href="https://github.com/rosho92/gauge-cluster/releases/latest"><img src="docs/download.svg" alt="Download Gauge Cluster" height="48"></a>
</p>

<p align="center">
  macOS 14 or later · Apple silicon and Intel · <a href="#install">How to install</a>
</p>

## One panel, every gauge

Click the tiny gauge in your menu bar and everything is on one panel: CPU, GPU, memory, disk, sensors, network and battery.

It's laid out like a car's instrument cluster:

- **CPU on the left, GPU on the right.** Both dials read 0 to 100% of full load, and the red zone starts at 85%.
- **Performance and efficiency cores** each get their own colored arc on the CPU dial, with their percentages written underneath. On Intel Macs, you see user and system load instead.
- **The center screen** shows the thermal state, memory, CPU temperature, battery, and live download and upload speeds.
- **Warning lamps** light up for things like throttling, memory pressure, a nearly full disk or a low battery.
- **Tabs below the dials** open the full detail for each part of your Mac, with no extra windows.

Prefer a plain list? In Settings, switch the layout to **Classic cards**. Click a card's title to open its full detail in place.

<table>
<tr>
<td width="50%" valign="top">

## CPU, GPU and memory over time

Live graphs for CPU, GPU and memory, over the last **5 minutes** or the last **hour**. A dashed redline marks when things get hot. The CPU view also has a bar for every core, with efficiency and performance cores in their own colors.

</td>
<td width="50%" valign="top">

## Who's using it

CPU, memory and disk each have a **top processes** list: the busiest apps by CPU, by memory, and by disk reads and writes, with their app icons.

</td>
</tr>
<tr>
<td width="50%" valign="top">

## Every sensor your Mac has

Gauge Cluster asks your Mac's System Management Controller for every temperature, voltage, current and power reading it has. It doesn't rely on a list of known models, so new Macs work on day one. Fan speeds and total system power are included.

</td>
<td width="50%" valign="top">

## Light on your Mac

Readings are taken in the background so the menu bar never stutters. The full sensor sweep runs every few seconds, not every tick, and sampling slows down on battery.

</td>
</tr>
</table>

**Also inside:** memory pressure, swap and app/wired/compressed breakdown, load averages and uptime, disk read/write rates and totals, network throughput and local IP, battery health, cycles and live wattage.

## Your data stays on your Mac

Gauge Cluster runs entirely on your Mac and never sends your data anywhere. It has no account, ads or tracking. The only internet connection it makes is an update check: at launch and once a day, it asks GitHub for the latest version number, and it downloads an update only when you click **Update**. You can turn the check off in Settings. It doesn't need administrator rights or a helper running in the background.

You don't have to take that on trust: all the code is [here to read](Sources/GaugeCluster).

## Install

You need macOS 14 (Sonoma) or later, on Apple silicon or Intel. You don't need Terminal.

1. Download **GaugeCluster.zip** from the [latest release](https://github.com/rosho92/gauge-cluster/releases/latest) and double-click it to unpack it.
2. Drag **GaugeCluster** into your **Applications** folder.
3. Open GaugeCluster. macOS will block it the first time, because Gauge Cluster is free and isn't notarized by Apple. Close that message.
4. Go to **System Settings > Privacy & Security**, scroll down to **Security**, and click **Open Anyway** next to the message about GaugeCluster. Confirm, and enter your password if asked. The button is only there for about an hour after you try to open the app, so if it's missing, open GaugeCluster again first.
5. To start it automatically, open the panel, click the gear, and turn on **Launch at login**.

Only override this warning for apps you trust. If you'd rather not, you can read the code here and [build it yourself](#build-from-source).

**Updates:** when a new version is out, an **Update** button appears at the bottom of the panel. Click it and Gauge Cluster downloads the new version from GitHub, replaces itself and reopens. If it can't, the button takes you to the download instead.

**Can't find it?** Gauge Cluster has no Dock icon. Look for the small gauge and CPU percentage in the menu bar. On a MacBook with a notch, a crowded menu bar can hide it.

**Prefer more numbers in the menu bar?** In Settings, switch the menu bar style from **Compact** to **Detailed** for CPU, memory and GPU side by side, plus optional temperature and network speeds.

## Build from source

You need Apple's Command Line Tools (`xcode-select --install`). Full Xcode isn't required.

```bash
git clone https://github.com/rosho92/gauge-cluster.git
cd gauge-cluster
bash build.sh
open GaugeCluster.app
```

> [!NOTE]
> If plain `swift build` fails with a SwiftUI macro error on a new macOS beta SDK, use `build.sh`, which picks an SDK that works with the Command Line Tools.

## What's next

- CPU and GPU frequency, Neural Engine use, and power per component
- GPU and network use per app
- Network latency and an opt-in public IP
- SSD health
- Alerts, like "CPU above 90% for 2 minutes"

## License

Gauge Cluster is free and open source under the [MIT License](LICENSE).
