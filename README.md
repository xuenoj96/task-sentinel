# Task Sentinel

A small, nerdy KDE Plasma widget that keeps watch over your apps, including the ones
that keep running after you close their window.

```
┌──────────────────────────────────────────────┐
│ cpu ▮▯▯▯▯▯▯▯▯▯  4%    ram  ▮▮▮▮▮▯▯▯▯▯ 54%    │
│ gpu ▮▯▯▯▯▯▯▯▯▯  2%    vram ▮▮▯▯▯▯▯▯▯▯ 16%    │
├──────────────────────────────────────────────┤
│ windows 3                   cpu   mem  vram  │
│   Firefox                  1.2%  1.9G  190M  │
│   Konsole                    0%   77M   97M  │
│   Dolphin                    0%  112M   64M  │
│ background 1                                 │
│   Steam                    0.3%  640M  120M  │
└──────────────────────────────────────────────┘
```

## What it does

- **Open windows:** click to switch. Hover to minimize, close, or see details.
- **Background apps:** real apps running with no window. Click to bring one back, or quit it.
  System helpers are left out.
- **System load:** CPU, GPU, RAM and VRAM. Click RAM or VRAM to switch between percent and GB.
- **Details page:** history graphs, uptime, swap, threads, systemd units, and what the app is
  made of (`renderer ×13`, `gpu-process`, ...).

It follows your Plasma colours and fixed-width font, and samples only while it is open.

## Install

Needs Plasma 6, Python 3.9 or newer, and systemd.

```bash
git clone https://github.com/xuenoj96/task-sentinel.git
cd task-sentinel
kpackagetool6 -t Plasma/Applet -i package
```

Then right-click the panel, choose *Add Widgets*, and search for **Task Sentinel**.

To update, pull, then run:

```bash
kpackagetool6 -t Plasma/Applet -u package
systemctl --user restart plasma-plasmashell.service
```

To remove it, run `kpackagetool6 -t Plasma/Applet -r org.tasksentinel.widget`.

## Good to know

- **Memory** in the list is private RAM plus swap, so an idle app that was swapped out still
  shows its real size. The details page splits the two.
- **CPU** is a share of the whole processor. One busy thread out of 24 reads as about 4%.
- **VRAM and GPU load** come from the kernel's DRM statistics. This is tested on AMD
  (`amdgpu`) only. System totals are hidden on cards that don't report them the same way.
- **Quit** asks the app to exit. *Force quit* is offered only if it is still there after a few
  seconds. Every process is pinned and rechecked first, so a reused process ID is never hit.
- **Privacy:** nothing leaves your computer, and command-line arguments are never shown
  because they can contain secrets.

## Development

`package/contents/code/background.py` reads `/proc` and prints JSON;
`package/contents/ui/AppsSource.qml` turns that into data for the views.

```bash
python3 tests/test_background.py
```

## License

GPL-3.0-only
