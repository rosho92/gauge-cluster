<p align="center">
  <img src="docs/header.svg" alt="Gauge Cluster: every vital sign of your Mac, one click away." width="100%">
</p>

<p align="center">
  A free system monitor that lives in your Mac's menu bar.<br>
  Open source, nothing to sign up for, and your data never leaves your Mac.
</p>

<p align="center">
  <a href="#install"><img src="docs/get.svg" alt="Get Gauge Cluster" height="48"></a>
</p>

<p align="center">
  macOS 14 or later · Apple silicon and Intel · <a href="#install">How to install</a>
</p>

## One panel, every gauge

Click the tiny gauge in your menu bar and everything is on one panel: CPU, GPU, memory, disk, sensors, network and battery. Each card shows the essentials at a glance. Click its title to open the full detail in place, with no extra windows.

<table>
<tr>
<td width="50%" valign="top">

## CPU, GPU and memory over time

Live graphs for CPU, GPU and memory, over the last **5 minutes** or the last **hour**. A dashed redline marks when things get hot. Below them, each core lights up like a shift light, with efficiency and performance cores in their own colors.

</td>
<td width="50%" valign="top">

## Who's using it

Every module has its own **top processes** list: the busiest apps by CPU, by memory, and by disk reads and writes, with their app icons.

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

Gauge Cluster runs entirely on your Mac and never sends your data anywhere. It has no account, ads, tracking or update checks, and its code makes no internet connections at all. It doesn't need administrator rights or a helper running in the background.

You don't have to take that on trust: all the code is [here to read](Sources/GaugeCluster).

## Install

There's no download yet, so for now you build it yourself. It takes about a minute, and you don't need full Xcode.

1. Install Apple's Command Line Tools if you don't have them: `xcode-select --install`
2. Build the app:

   ```bash
   git clone https://github.com/rosho92/gauge-cluster.git
   cd gauge-cluster
   scripts/bundle.sh
   open build/GaugeCluster.app
   ```

3. Drag **build/GaugeCluster.app** into your **Applications** folder to keep it.
4. To start it automatically, open the panel, click the gear, and turn on **Launch at login**.

**Can't find it?** Gauge Cluster has no Dock icon. Look for the small gauge and CPU percentage in the menu bar. On a MacBook with a notch, a crowded menu bar can hide it.

**Prefer more numbers in the menu bar?** In Settings, switch the menu bar style from **Compact** to **Detailed** for CPU, memory and GPU side by side, plus optional temperature and network speeds.

> [!NOTE]
> If `swift build` fails with a SwiftUI macro error on a new macOS beta SDK, use `scripts/bundle.sh`, which picks an SDK that works with the Command Line Tools.

## What's next

- CPU and GPU frequency, Neural Engine use, and power per component
- GPU and network use per app
- Network latency and an opt-in public IP
- SSD health
- Alerts, like "CPU above 90% for 2 minutes"

## License

Gauge Cluster is free and open source under the [MIT License](LICENSE).
