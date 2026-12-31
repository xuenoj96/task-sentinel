<p align="center"><img src="icons/icon128.png" alt="Task Sentinel icon: a round-eyed blue owl keeping watch, with a tiny meter on its chest" width="112"></p>

<h1 align="center">Task Sentinel</h1>

<p align="center">See every app that's really running, right from your KDE taskbar.<br>Free, open source, and everything stays on your own machine.</p>

<p align="center">
  <a href="QUICKSTART.md"><b>Quick start</b></a> ·
  <a href="#install">Install</a> ·
  <a href="#how-to-use-it">How to use it</a> ·
  <a href="#what-the-numbers-mean">The numbers</a> ·
  <a href="#if-something-goes-wrong">Help</a>
</p>

> **New here?** The **[Quick start](QUICKSTART.md)** gets you going in 4 steps, with no tech words.

Works on **Linux** with **KDE Plasma 6**.

```text
 task sentinel                      up 3 h 12 min

 ┌─ system ──────────────────────── load 0.66 ─┐
 │ cpu  ▮▯▯▯▯▯▯▯▯▯▯▯▯▯▯▯▯▯▯▯    4%       48°C  │
 │ gpu  ▮▯▯▯▯▯▯▯▯▯▯▯▯▯▯▯▯▯▯▯    2%       46°C  │
 │ ram  ▮▮▮▮▮▮▮▮▮▮▮▯▯▯▯▯▯▯▯▯   54%     8.2 GB  │
 │ vram ▮▮▮▯▯▯▯▯▯▯▯▯▯▯▯▯▯▯▯▯   16%     2.6 GB  │
 └─────────────────────────────────────────────┘
 ┌─ network ────────── wlan0  5 GHz  -50 dBm ─┐
 │ down ▮▮▮▮▮▮▮▮▮▮▮▮▮▮▯▯▮▯▯▯▯▯▯▯      2.4 MB/s │
 │ up   ▮▮▮▮▮▮▮▮▮▮▯▯▯▯▯▯▯▯▯▯▯▯▯▯      320 kB/s │
 │      1k  10k 100k 1M  10M 100M              │
 │ top  Firefox                       2.6 MB/s │
 └─────────────────────────────────────────────┘
 ┌─ windows ─────────────────────────────── 3 ─┐
 │                           cpu    mem   vram │
 │ Firefox                  1.2%   1.9G   190M │
 │ Konsole                    0%    77M    97M │
 │ Dolphin                    0%   112M    64M │
 └─────────────────────────────────────────────┘
 ┌─ background ──────────────────────────── 1 ─┐
 │ Steam                    0.3%   640M   120M │
 └─────────────────────────────────────────────┘
```

---

## Why Task Sentinel?

- **Finds the apps that never really closed.** You close the window, but the app keeps running. Task Sentinel shows it, and lets you quit it.
- **Only shows what matters.** Real apps, by name. System helpers and tiny leftovers stay out of the list.
- **Nerdy, but easy to read.** One line per app, with CPU, memory and VRAM in neat columns.
- **Light.** It only checks your apps while the panel is open.
- **No ads, no tracking.** Nothing is sent anywhere. App launch options are never shown, because they can contain passwords.
- **Open source.** Read every line and run the tests yourself.

## What it can do

- Switch to, minimize, restore or close any open window
- Show apps running in the background, and bring one back or quit it
- Offer **Force quit** when an app refuses to close
- Show live CPU, GPU, RAM and VRAM, with CPU and GPU temperatures
- Show live download and upload speed, and **which app is using it**
- Show CPU, memory and VRAM **for each app**
- Open a details page with small graphs, uptime, swap, threads and systemd units
- Break an app into its parts, like `renderer ×13` and `gpu-process`
- Match your Plasma colours, in JetBrains Mono if you have it or your own fixed-width font if not

> **Please quit with care.** *Force quit* stops an app at once, and anything you haven't saved is lost.

---

## Install

You need **KDE Plasma 6**, **Python 3.9 or newer**, and **systemd**. Most Plasma distros already have all three.

1. **Get Task Sentinel:**
   ```bash
   git clone https://github.com/xuenoj96/task-sentinel.git
   cd task-sentinel
   ```
2. **Install the widget:**
   ```bash
   kpackagetool6 -t Plasma/Applet -i package
   ```
3. **Add it to your taskbar:** right-click the taskbar, choose **Add Widgets**, search for **Task Sentinel**, and drag it where you want it.

### Update

```bash
git pull
kpackagetool6 -t Plasma/Applet -u package
systemctl --user restart plasma-plasmashell.service
```

The last line restarts your taskbar so it loads the new version.

### Remove

```bash
kpackagetool6 -t Plasma/Applet -r org.tasksentinel.widget
```

---

## How to use it

1. Click the **owl icon** in your taskbar. Hover over it to see how many windows are open.
2. Click an app to switch to it.
3. Hover over an app to see its buttons.

### More options

- **Details:** click **info** for the nerdy page about that app.
- **Quit a background app:** hover over it, click **quit**, then **really quit?**. If it's still there after a few seconds, you get **force quit**.
- **Minimize all:** at the top of the `windows` box.
- **Window title:** keep the mouse on a row for a moment.

### What the numbers mean

| Number | What it is |
| --- | --- |
| **cpu** | Share of your whole processor. On a 24-thread CPU, one busy thread is about 4% |
| **mem** | The app's own memory, in RAM plus swapped to disk. The details page splits the two |
| **vram** | Graphics memory the app is holding |
| **gpu** | How busy the graphics card is |
| **°C** | CPU and GPU temperature. It turns red at 90°C, and is left out if there is no sensor |
| **↓ down, ↑ up** | Traffic through your real network cards. VPN traffic isn't counted twice. Every four cells on the meter are ten times faster, so small and big traffic both show. The faint cell is the peak of the last 30 seconds |
| **top** | The app moving the most data. Linux only counts this per app for TCP, so some video and calls (UDP) show as *other traffic* |

GPU and VRAM numbers come from the Linux kernel. They're tested on **AMD** cards only, and the totals are hidden if your card doesn't report them the same way.

---

## Development & Tests

```bash
python3 tests/test_background.py
```

The tests use a fake `/proc`, plus processes they start themselves. They never touch your own apps.

---

## If something goes wrong

| Problem | Fix |
| --- | --- |
| Can't find it in Add Widgets | Run the install command again, then `systemctl --user restart plasma-plasmashell.service` |
| Still looks the same after an update | Restart the taskbar with the same command |
| No `gpu` or `vram` at the top | Your graphics card doesn't report them in a way Task Sentinel can read yet |
| No app name next to `top` | Install `ss`, usually in the `iproute` or `iproute2` package |
| No Wi-Fi signal | Install `iw` |
| An app is missing from `background` | It uses less than 5 MB, or it isn't in your app menu |
| "Can't read app details, retrying" | It usually fixes itself. If not, check that `python3 --version` says 3.9 or newer |

---

## What's in the folder

```text
package/metadata.json                 name, version and widget ID
package/contents/ui/                  the panel, rows, details page and graphs
package/contents/ui/AppsSource.qml    windows, samples and history behind the views
package/contents/code/background.py   finds apps, measures them, opens and quits them
package/contents/icons/               the owl on the taskbar
icons/                                the owl on this page
tests/                                automated Python tests
```

---

## License

Copyright (C) 2026 xuenoj96

Task Sentinel is free software under the [GNU General Public License v3.0](LICENSE). You can use, change and share it. If you share a changed version, you must share its source code under the same license. It comes with no warranty.
