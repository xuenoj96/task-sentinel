#!/usr/bin/python3 -I
"""Report on, open or quit the desktop apps this user is running.

  background.py list          JSON sample of the system and every running app
  background.py open <key>    launch the app again, which brings its window back
  background.py quit <key>    ask the app to exit (SIGTERM to its main processes)
  background.py force <key>   kill every process of the app (SIGKILL)

Always prints one JSON object. Actions look the app up again from scratch and pin each
process with a pidfd, so a recycled process id can never be signalled by mistake.
"""
import glob, json, os, re, shlex, signal, subprocess, sys, time

PROC = "/proc"
DRM = "/sys/class/drm"
NET = "/sys/class/net"
HWMON = "/sys/class/hwmon"
ENTRY_KEYS = ("Name", "Icon", "Exec", "NoDisplay", "Hidden")
MIN_KB = 5 * 1024  # smaller than this is a leftover helper, not a running app
HOME = os.path.expanduser("~")
DATA_DIRS = [os.environ.get("XDG_DATA_HOME") or HOME + "/.local/share",
             *(os.environ.get("XDG_DATA_DIRS") or "/usr/local/share:/usr/share").split(":"),
             HOME + "/.local/share/flatpak/exports/share", "/var/lib/flatpak/exports/share"]


# --- launcher entries -------------------------------------------------------

def shlex_split(text):
    if not re.search(r"['\"\\#]", text):
        return text.split()  # shlex is slow, and most launchers need none of it
    try:
        return shlex.split(text)
    except ValueError:
        return []


def program(text):
    return (shlex_split(text) or [""])[0]


def read_entry(path):
    """The [Desktop Entry] group only; much faster than configparser on every sample."""
    try:
        with open(path, "rb") as f:
            text = f.read().decode(errors="replace")
    except OSError:
        return None
    _, found, body = ("\n" + text).partition("\n[Desktop Entry]")
    if not found:
        return None
    body = body.split("\n[", 1)[0] + "\n"
    out = {}
    for key in ENTRY_KEYS:  # jumping to each key skips the many lines of translations
        at = body.find("\n" + key)
        while at >= 0:
            name, eq, value = body[at + 1:body.index("\n", at + 1)].partition("=")
            if eq and name.rstrip(" \t") == key:
                out[key] = value.strip(" \t\r")
                break
            at = body.find("\n" + key, at + 1)
    return out


def desktop_entries():
    """Apps shown in the launcher menu, plus aliases from hidden duplicates to them."""
    seen, out, hidden = set(), {}, {}
    for base in DATA_DIRS:
        top = os.path.join(base, "applications")
        for folder, _, files in os.walk(top):
            for name in files:
                if not name.endswith(".desktop"):
                    continue
                path = os.path.join(folder, name)
                key = os.path.relpath(path, top)[:-8].replace("/", "-")
                if key in seen:
                    continue
                seen.add(key)
                e = read_entry(path)
                if not e:
                    continue
                if "true" in (e.get("NoDisplay", "").lower(), e.get("Hidden", "").lower()):
                    hidden[key] = program(e.get("Exec", ""))
                    continue
                out[key] = {"name": e.get("Name", key), "icon": e.get("Icon", key),
                            "exec": e.get("Exec", ""), "path": path}
    # Chrome runs under a hidden duplicate entry; point those at the visible one.
    by_program = {program(e["exec"]): k for k, e in reversed(list(out.items()))
                  if len(shlex_split(e["exec"])) <= 2}
    return out, {k: by_program[p] for k, p in hidden.items() if p and p in by_program}


# --- processes --------------------------------------------------------------

def read(*parts):
    with open(os.path.join(PROC, *map(str, parts)), "rb") as f:
        return f.read().decode(errors="replace")


def parse_stat(text):
    """Fields after the command name, which may itself contain spaces and brackets."""
    return text.rsplit(")", 1)[1].split()


def role(comm, args):
    """'renderer', 'gpu-process'... for Chromium-style helpers, else the command name."""
    # Chrome rewrites its arguments into one space-separated string.
    m = re.search(r"\s--type=([\w-]+)(?=\s|$)", " ".join(args))
    return m.group(1) if m else comm


def processes():
    procs = {}
    for pid in filter(str.isdigit, os.listdir(PROC)):
        try:
            if os.stat(os.path.join(PROC, pid)).st_uid != os.getuid():
                continue
            st = dict(l.split(":\t", 1) for l in read(pid, "status").split("\n") if ":\t" in l)
            stat = parse_stat(read(pid, "stat"))
            args = read(pid, "cmdline").split("\0")
            unit = read(pid, "cgroup").strip().rsplit("/", 1)[-1]
            if stat[0] in "ZX":
                continue
            kb = lambda k: int(st.get(k, "0").split()[0])
            info = {"ppid": int(stat[1]), "unit": unit, "argv0": args[0], "exe": "",
                    "role": role(st.get("Name", "?").strip(), args), "ram": kb("RssAnon"),
                    "swap": kb("VmSwap"), "threads": int(stat[17]), "start": int(stat[19]),
                    "ticks": int(stat[11]) + int(stat[12])}
        except (OSError, ValueError, IndexError):
            continue  # it exited while we were reading it
        try:
            info["exe"] = os.readlink(os.path.join(PROC, pid, "exe"))
        except OSError:
            pass
        procs[int(pid)] = info
    return procs


def unit_app(unit):
    """app-com.example.App-123.scope or app-foo\\x2dbar@id.service -> desktop id"""
    m = re.match(r"app-(.+)\.(?:scope|service)$", unit)
    if not m:
        return None
    body = re.sub(r"-\d+$", "", m.group(1).split("@")[0])
    return re.sub(r"\\x([0-9a-f]{2})", lambda h: chr(int(h.group(1), 16)), body.split("-")[-1])


# --- AppImages --------------------------------------------------------------

def image_stem(path):
    return re.sub(r"(?i)[-_ ]v?\d.*$|\.appimage$", "", os.path.basename(path))


def image_mounts():
    """/tmp/.mount_XYZ -> AppImage file name"""
    try:
        rows = [l.split() for l in read("mounts").splitlines()]
    except OSError:
        return {}
    return {r[1]: r[0].replace("\\040", " ") for r in rows
            if len(r) > 2 and "/.mount_" in r[1] and r[0].lower().endswith(".appimage")}


def image_icon(name, mount):
    """Use the icon shipped inside a running AppImage, as the theme may lack it."""
    if os.path.isabs(name) or not mount:
        return name
    for icon in (f"{mount}/{name}.png", f"{mount}/{name}.svg", f"{mount}/.DirIcon"):
        if os.path.isfile(icon):
            return os.path.realpath(icon)
    return name


# --- grouping ---------------------------------------------------------------

def running_apps(procs=None):
    entries, aliases = desktop_entries()
    procs = processes() if procs is None else procs
    mounts = image_mounts()
    images = {pid: p["argv0"] for pid, p in procs.items()
              if p["argv0"].lower().endswith(".appimage")}
    path_of = {os.path.basename(path): path for path in images.values()}

    def entry_key(p):
        key = unit_app(p["unit"])
        key = aliases.get(key, key)
        return key if key in entries else None

    def own_image(pid):
        if pid in images:
            return images[pid]
        for text in (procs[pid]["exe"], procs[pid]["argv0"]):
            m = re.match(r"(/tmp/\.mount_[^/]+)/", text)
            if m and m.group(1) in mounts:
                name = mounts[m.group(1)]
                return path_of.get(name, name)
        return None

    def image_of(pid):
        """The AppImage this process belongs to, directly or through its parents."""
        unit, known, seen = procs[pid]["unit"], entry_key(procs[pid]), set()
        at = pid
        while at in procs and at not in seen:
            seen.add(at)
            image = own_image(at)
            if image:
                # A separate app merely started from an AppImage is not part of it.
                return image if at == pid or not known or procs[at]["unit"] == unit else None
            at = procs[at]["ppid"]
        return None

    apps = {}
    for pid, p in procs.items():
        image = image_of(pid)
        if image:
            # AppImages started by another app sit in that app's unit, so name them by file.
            stem = image_stem(image)
            key = next((k for k, e in entries.items() if ".appimage" in e["exec"].lower()
                        and image_stem(program(e["exec"])).lower() == stem.lower()), None)
            e = entries.get(key)
            mount = next((m for m, n in mounts.items() if n == os.path.basename(image)), None)
            info = {"name": e["name"] if e else re.sub(r"[-_]", " ", stem),
                    "icon": image_icon(e["icon"] if e else stem.lower(), mount),
                    "launch": e["path"] if e and os.path.exists(program(e["exec"])) else image}
            key = key or "appimage:" + image
        else:
            key = entry_key(p)
            if not key:
                continue
            e = entries[key]
            info = {"name": e["name"], "icon": e["icon"], "launch": e["path"]}
        apps.setdefault(key, {"key": key, **info, "pids": []})["pids"].append(pid)

    for a in apps.values():
        mine = set(a["pids"])
        a["roots"] = sorted(pid for pid in mine if procs[pid]["ppid"] not in mine)
    return apps, procs


def vram_clients(pid, sockets=None):
    """(device, client) -> VRAM in kB, from the DRM usage stats the kernel keeps per open file.

    Looking through open files is slow, so ids of open sockets are added to "sockets" on the way.
    """
    out = {}
    try:
        fds = os.listdir(os.path.join(PROC, str(pid), "fd"))
    except OSError:
        return out
    for fd in fds:
        try:
            target = os.readlink(os.path.join(PROC, str(pid), "fd", fd))
            if sockets is not None and target.startswith("socket:["):
                sockets.add(target[8:-1])
            if not target.startswith("/dev/dri/"):
                continue
            info = dict(re.findall(r"^(drm-[\w-]+):\s*(.+)$", read(pid, "fdinfo", fd), re.M))
        except OSError:
            continue
        used = info.get("drm-resident-vram") or info.get("drm-memory-vram") or info.get("drm-resident-vram0")
        m = re.match(r"(\d+)\s*(KiB|MiB)?", used or "")
        if m and "drm-client-id" in info:
            kb = int(m.group(1)) * 1024 if m.group(2) == "MiB" else \
                int(m.group(1)) if m.group(2) else int(m.group(1)) // 1024
            out[info.get("drm-pdev"), info["drm-client-id"]] = kb
    return out


def app_files(pids):
    """(VRAM in kB, ids of open sockets) of an app."""
    clients, sockets = {}, set()  # processes can share these, so count each one once
    for pid in pids:
        clients.update(vram_clients(pid, sockets))
    return sum(clients.values()), sockets


def temperature(hwmon, labels=()):
    """Degrees Celsius from a sensor folder: the first label that matches, else its first sensor."""
    found = {}
    for path in sorted(glob.glob(hwmon + "/temp*_input")):
        try:
            with open(path) as f:
                value = round(int(f.read()) / 1000)
        except (OSError, ValueError):
            continue
        try:
            with open(path[:-5] + "label") as f:
                label = f.read().strip()
        except OSError:
            label = ""
        if 0 < value < 150:  # broken sensors report nonsense
            found.setdefault(label, value)
    return next((found[l] for l in labels if l in found), next(iter(found.values()), None))


def cpu_temperature():
    for hwmon in sorted(glob.glob(HWMON + "/hwmon*")):
        try:
            with open(hwmon + "/name") as f:
                name = f.read().strip()
        except OSError:
            continue
        if name in ("k10temp", "zenpower", "coretemp", "cpu_thermal"):
            value = temperature(hwmon, ("Tdie", "Tctl", "Package id 0"))
            if value is not None:
                return value
    return None


def gpu():
    """The graphics card with the most VRAM, or None. Sleeping cards are left asleep."""
    best = None
    for dev in glob.glob(DRM + "/card[0-9]*/device"):
        def get(name):
            with open(f"{dev}/{name}") as f:
                return f.read().strip()
        try:
            if get("power/runtime_status") == "suspended":
                continue
            card = {"vram": int(get("mem_info_vram_used")) // 1024,
                    "vramTotal": int(get("mem_info_vram_total")) // 1024, "busy": None,
                    "temp": next((t for h in sorted(glob.glob(dev + "/hwmon/hwmon*"))
                                  if (t := temperature(h, ("edge",))) is not None), None)}
        except (OSError, ValueError):
            continue
        try:
            card["busy"] = int(get("gpu_busy_percent"))
        except (OSError, ValueError):
            pass
        if card["vramTotal"] and (not best or card["vramTotal"] > best["vramTotal"]):
            best = card
    return best


def tool(*cmd):
    """Output of a small system tool, or None if it is missing, fails or hangs."""
    try:
        done = subprocess.run(cmd, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL,
                              timeout=2, env={"PATH": "/usr/sbin:/usr/bin:/sbin:/bin", "LC_ALL": "C"})
    except (OSError, subprocess.TimeoutExpired):
        return None
    return done.stdout.decode(errors="replace") if done.returncode == 0 else None


def parse_sockets(text):
    """socket id -> [bytes received, bytes sent] from "ss -tineHO". Addresses are not kept."""
    out = {}
    for line in text.splitlines():
        f = line.split()
        if len(f) < 4 or re.match(r"(127\.|\[::1\]|\[::ffff:127\.)", f[3]):
            continue  # traffic inside this machine never reaches a network card
        ino = re.search(r"\sino:(\d+)", line)
        if not ino:
            continue
        count = lambda k: int(m.group(1)) if (m := re.search(rf"\s{k}:(\d+)", line)) else 0
        out[ino.group(1)] = [count("bytes_received"), count("bytes_sent")]
    return out


def connections():
    """Traffic of each open TCP connection, or None. The kernel keeps no such counters for UDP."""
    text = tool("ss", "-tineHO", "state", "established")
    return None if text is None else parse_sockets(text)


def parse_link(text):
    """(dBm, GHz band) from "iw dev X link"."""
    level, freq = re.search(r"signal:\s*(-?\d+)", text), re.search(r"freq:\s*(\d+)", text)
    mhz = int(freq.group(1)) if freq else 0
    band = "6 GHz" if mhz >= 5925 else "5 GHz" if mhz >= 5000 else "2.4 GHz" if mhz else None
    return int(level.group(1)) if level else None, band


def network():
    """Byte counters of the real network cards, and facts about the one in use, or None.

    Virtual interfaces (VPNs, bridges, containers) are skipped: their traffic also passes
    through a real card and would be counted twice.
    """
    try:
        real = {n for n in os.listdir(NET) if os.path.exists(f"{NET}/{n}/device")}
        counters = {}
        for line in read("net/dev").splitlines()[2:]:
            name, _, rest = line.partition(":")
            if name.strip() in real:
                counters[name.strip()] = [int(rest.split()[0]), int(rest.split()[8])]
        if not counters:
            return None
        routes = [l.split() for l in read("net/route").splitlines()[1:]]
        routes = sorted((int(r[6]), r[0]) for r in routes if r[1] == "00000000" and r[0] in counters)
    except (OSError, ValueError, IndexError):
        return None
    name = routes[0][1] if routes else max(counters, key=lambda n: sum(counters[n]))
    level = speed = band = None
    if os.path.exists(f"{NET}/{name}/phy80211"):
        level, band = parse_link(tool("iw", "dev", name, "link") or "")
    try:  # older kernels only; newer ones dropped this file
        for line in read("net/wireless").splitlines()[2:]:
            if level is None and line.split(":")[0].strip() == name:
                level = int(float(line.split()[3]))
    except (OSError, ValueError, IndexError):
        pass
    try:
        with open(f"{NET}/{name}/speed") as f:
            speed = max(0, int(f.read())) or None
    except (OSError, ValueError):
        pass  # Wi-Fi and unplugged cards have no link speed
    return {"name": name, "signal": level, "band": band, "speed": speed, "counters": counters}


def describe(app, procs, uptime, hertz, conns=None):
    """What the panel shows. Arguments are left out: they can contain secrets."""
    mine = {pid: procs[pid] for pid in app["pids"]}
    main_pid = max(app["roots"], key=lambda pid: mine[pid]["ram"] + mine[pid]["swap"])
    total = lambda k: sum(p[k] for p in mine.values())
    vram, sockets = app_files(app["pids"])
    return {**{k: app[k] for k in ("key", "name", "icon", "pids")},
            "ram": total("ram"), "swap": total("swap"), "threads": total("threads"),
            "vram": vram,
            "net": None if conns is None else {k: conns[k] for k in sockets if k in conns},
            "mainPid": main_pid, "program": mine[main_pid]["exe"] or mine[main_pid]["argv0"].split(" -")[0],
            "units": sorted({p["unit"] for p in mine.values()}),
            "uptime": max(0, int(uptime - min(p["start"] for p in mine.values()) / hertz)),
            "procs": {str(pid): [p["role"], p["ram"] + p["swap"], p["ticks"], p["start"]]
                      for pid, p in mine.items()}}


def system():
    cpu = [int(x) for x in read("stat").split("\n", 1)[0].split()[1:9]]
    mem = {l.split(":")[0]: int(l.split()[1]) for l in read("meminfo").splitlines() if ":" in l}
    return {"busy": sum(cpu) - cpu[3] - cpu[4], "total": sum(cpu), "cores": os.cpu_count() or 1,
            "ram": mem["MemTotal"] - mem["MemAvailable"], "ramTotal": mem["MemTotal"],
            "swap": mem["SwapTotal"] - mem["SwapFree"], "swapTotal": mem["SwapTotal"],
            "temp": cpu_temperature(), "gpu": gpu(), "net": network(),
            "load": read("loadavg").split()[0], "uptime": float(read("uptime").split()[0])}


# --- actions ----------------------------------------------------------------

def protected(procs):
    """This script, whatever started it, and the desktop shell."""
    out, pid = set(), os.getpid()
    while pid in procs and pid not in out:
        out.add(pid)
        pid = procs[pid]["ppid"]
    return out | {pid for pid, p in procs.items()
                  if os.path.basename(p["exe"]) in ("plasmashell", "kwin_wayland", "systemd")}


def send(pid, start, sig):
    """Signal a process only if it is still the one we looked at."""
    try:
        fd = os.pidfd_open(pid)
    except OSError:
        return False
    try:
        if int(parse_stat(read(pid, "stat"))[19]) != start:
            return False
        signal.pidfd_send_signal(fd, sig)
        return True
    except (OSError, ValueError, IndexError):
        return False
    finally:
        os.close(fd)


def stop(app, procs, force):
    keep = protected(procs)
    targets = [p for p in app["pids" if force else "roots"] if p not in keep]
    sig = signal.SIGKILL if force else signal.SIGTERM
    return sum(send(pid, procs[pid]["start"], sig) for pid in targets)


def launch(app):
    if app["launch"].endswith(".desktop"):
        cmd = ["kioclient", "exec", app["launch"]]
    elif os.access(app["launch"], os.X_OK):
        cmd = ["systemd-run", "--user", "--collect", "--quiet", "--", app["launch"]]
    else:
        return f"The program file for {app['name']} is missing"
    try:
        done = subprocess.run(cmd, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL,
                              stderr=subprocess.DEVNULL, timeout=15)
    except subprocess.TimeoutExpired:
        return None  # still starting
    except OSError:
        return f"Could not start {app['name']}"
    return None if done.returncode == 0 else f"Could not open {app['name']}"


def main(argv):
    action = argv[0] if argv else "list"
    apps, procs = running_apps()
    if action == "list":
        info, hertz = system(), os.sysconf("SC_CLK_TCK")
        conns = connections()
        shown = [describe(a, procs, info["uptime"], hertz, conns) for a in apps.values()]
        shown = sorted((a for a in shown if a["ram"] + a["swap"] >= MIN_KB),
                       key=lambda a: (a["name"].lower(), a["key"]))
        return {"ok": True, "time": time.monotonic(), "hertz": hertz, "system": info, "apps": shown}
    if action not in ("open", "quit", "force") or len(argv) != 2:
        return {"ok": False, "error": "Unknown request"}
    app = apps.get(argv[1])
    if not app:
        return {"ok": True} if action != "open" else {"ok": False, "error": "That app has already closed"}
    if action == "open":
        error = launch(app)
        return {"ok": not error, "error": error}
    if stop(app, procs, action == "force"):
        return {"ok": True}
    return {"ok": False, "error": f"Could not stop {app['name']}"}


if __name__ == "__main__":
    try:
        result = main(sys.argv[1:])
    except Exception as e:  # the panel must always get an answer it can show
        result = {"ok": False, "error": f"{type(e).__name__}: {e}"}
    print(json.dumps(result))
