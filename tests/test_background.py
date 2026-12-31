"""python3 tests/test_background.py  -- uses a fake /proc, plus processes it starts itself."""
import importlib.util, os, signal, subprocess, sys, tempfile, time, unittest
HERE = os.path.dirname(os.path.abspath(__file__))
SCRIPT = os.path.join(HERE, "../package/contents/code/background.py")
spec = importlib.util.spec_from_file_location("bg", SCRIPT)
bg = importlib.util.module_from_spec(spec); sys.dont_write_bytecode = True; spec.loader.exec_module(bg)
REAL = bg.PROC


class Fake(unittest.TestCase):
    def setUp(self):
        self.t = tempfile.TemporaryDirectory(); self.addCleanup(self.t.cleanup)
        bg.PROC = self.t.name + "/proc"; os.makedirs(bg.PROC)
        self.addCleanup(setattr, bg, "PROC", REAL)
        self.old = bg.DATA_DIRS; bg.DATA_DIRS = [self.t.name + "/share"]
        self.addCleanup(setattr, bg, "DATA_DIRS", self.old)
        os.makedirs(self.t.name + "/share/applications"); self.w("mounts", "")

    def w(self, name, text, base=None):
        p = os.path.join(base or bg.PROC, name); os.makedirs(os.path.dirname(p), exist_ok=True)
        with open(p, "wb") as f: f.write(text if isinstance(text, bytes) else text.encode())

    def entry(self, key, exe, extra=""):
        self.w(f"applications/{key}.desktop", f"[Desktop Entry]\nName={key.title()}\nIcon=i\nExec={exe}\n{extra}", self.t.name + "/share")

    def proc(self, pid, ppid=1, unit="x.scope", argv="prog", comm="prog", state="S", exe=None, kb=9000):
        rest = [state, ppid] + [0] * 9 + [5, 5] + [0] * 4 + [3, 0, 100]
        self.w(f"{pid}/stat", f"{pid} ({comm}) " + " ".join(map(str, rest)))
        self.w(f"{pid}/status", f"Name:\t{comm}\nRssAnon:\t{kb} kB\nVmSwap:\t10 kB\n")
        self.w(f"{pid}/cmdline", argv.replace(" ", "\0")); self.w(f"{pid}/cgroup", f"0::/a/{unit}\n")
        if exe: os.symlink(exe, f"{bg.PROC}/{pid}/exe")

    def apps(self): return {k: sorted(a["pids"]) for k, a in bg.running_apps()[0].items()}

    def test_units(self):
        for u, want in {"app-com.a.B-12.scope": "com.a.B", "app-foo\\x2dbar@ab12.service": "foo-bar",
                        "app-flatpak-org.x.Y-9.scope": "org.x.Y", "session.slice": None}.items():
            self.assertEqual(bg.unit_app(u), want)

    def test_hidden_helpers_left_out_and_duplicates_merged(self):
        self.entry("chrome", "/usr/bin/chrome %U"); self.entry("com.Chrome", "/usr/bin/chrome", "NoDisplay=true\n")
        self.entry("helper", "/usr/bin/helper", "NoDisplay=true\n")
        self.proc(10, unit="app-com.Chrome-10.scope"); self.proc(11, unit="app-helper@autostart.service")
        self.assertEqual(self.apps(), {"chrome": [10]})

    def test_appimage_started_by_another_app(self):
        self.entry("anti", "/x/Anti.AppImage")
        self.w("mounts", "LM-Studio-0.4.AppImage /tmp/.mount_LMabc fuse ro 0 0\n")
        u = "app-anti-5.scope"
        self.proc(20, unit=u, argv="/y/LM-Studio-0.4.AppImage --svc")
        self.proc(21, unit="app-Chromium-21.scope", argv="/tmp/.mount_LMabc/lm")
        self.proc(22, 21, unit=u, argv="/proc/self/exe", exe="/tmp/.mount_LMabc/lm")
        self.assertEqual(self.apps(), {"appimage:/y/LM-Studio-0.4.AppImage": [20, 21, 22]})

    def test_app_launched_from_appimage_stays_separate(self):
        self.entry("edit", "/usr/bin/edit")
        self.proc(30, unit="app-z-1.scope", argv="/y/Tool.AppImage"); self.proc(31, 30, unit="app-edit-31.scope")
        self.assertEqual(self.apps(), {"appimage:/y/Tool.AppImage": [30], "edit": [31]})

    def test_broken_input_is_skipped(self):
        self.entry("good", "/usr/bin/good"); self.entry("quote", "/usr/bin/x 'oops")
        self.w("applications/bin.desktop", b"\xff\xfe\x00bad", self.t.name + "/share")
        self.w("applications/none.desktop", "no header", self.t.name + "/share")
        self.proc(40, unit="app-good-40.scope", comm="we) ird ( name\xff")
        self.proc(41, unit="app-good-40.scope", state="Z"); self.w("42/stat", ""); self.w("43/status", "junk")
        self.assertEqual(self.apps(), {"good": [40]})

    def test_parent_loop_ends(self):
        self.proc(50, 51); self.proc(51, 50); self.assertEqual(self.apps(), {})

    def test_shared_gpu_client_counted_once(self):
        self.entry("good", "/usr/bin/good")
        for pid, fds in {70: {"5": (1, "2048 KiB")}, 71: {"5": (1, "2048 KiB"), "6": (2, "3 MiB"), "7": (3, "")}}.items():
            self.proc(pid, unit="app-good-7.scope"); os.makedirs(f"{bg.PROC}/{pid}/fd")
            for fd, (client, used) in fds.items():
                os.symlink("/dev/dri/renderD128", f"{bg.PROC}/{pid}/fd/{fd}")
                self.w(f"{pid}/fdinfo/{fd}", f"drm-pdev:\tx\ndrm-client-id:\t{client}\ndrm-memory-vram:\t{used}\n")
        self.assertEqual(bg.app_files([70, 71, 999])[0], 5120)

    def test_gpu_missing_sleeping_or_present(self):
        old = bg.DRM; bg.DRM = self.t.name + "/drm"; self.addCleanup(setattr, bg, "DRM", old)
        self.assertIsNone(bg.gpu())
        def card(n, state, total):
            for k, v in {"power/runtime_status": state, "mem_info_vram_used": "1048576", "mem_info_vram_total": total}.items():
                self.w(f"card{n}/device/{k}", v, bg.DRM)
        card(0, "suspended", "9999999999"); self.assertIsNone(bg.gpu())
        card(1, "active", "4194304"); self.assertEqual(bg.gpu(), {"vram": 1024, "vramTotal": 4096, "busy": None, "temp": None})
        self.w("card1/device/hwmon/hwmon3/temp1_input", "51400", bg.DRM); self.assertEqual(bg.gpu()["temp"], 51)

    def test_cpu_temperature(self):
        old = bg.HWMON; bg.HWMON = self.t.name + "/hw"; self.addCleanup(setattr, bg, "HWMON", old)
        self.assertIsNone(bg.cpu_temperature())
        self.w("hwmon0/name", "nvme\n", bg.HWMON); self.w("hwmon0/temp1_input", "40000", bg.HWMON)
        self.assertIsNone(bg.cpu_temperature())
        self.w("hwmon1/name", "coretemp\n", bg.HWMON)
        self.w("hwmon1/temp1_input", "junk", bg.HWMON); self.w("hwmon1/temp2_input", "-5000", bg.HWMON)
        self.assertIsNone(bg.cpu_temperature())
        self.w("hwmon1/temp3_input", "50000", bg.HWMON)
        self.w("hwmon1/temp4_input", "61600", bg.HWMON); self.w("hwmon1/temp4_label", "Package id 0\n", bg.HWMON)
        self.assertEqual(bg.cpu_temperature(), 62)

    def test_network(self):
        old = bg.NET; bg.NET = self.t.name + "/net"; self.addCleanup(setattr, bg, "NET", old)
        self.assertIsNone(bg.network())
        os.makedirs(bg.NET + "/tun0"); self.w("eth0/device/x", "", bg.NET); self.w("wlan0/device/x", "", bg.NET)
        self.w("eth0/speed", "1000", bg.NET); self.w("wlan0/speed", "-1", bg.NET)
        row = lambda n, rx, tx: f"  {n}: {rx} 1 0 0 0 0 0 0 {tx} 1 0 0 0 0 0 0\n"
        self.w("net/dev", "h\nh\n" + row("lo", 9, 9) + row("eth0", 10, 20) + row("wlan0", 500, 600) + row("tun0", 7, 7))
        self.w("net/route", "h\ntun0 00000000 0 3 0 0 50\neth0 00000000 0 3 0 0 100\nwlan0 00000000 0 3 0 0 600\n")
        self.w("net/wireless", "h\nh\n wlan0: 0000   58.  -52.  -256  0 0 0 0 0 0\n")
        counters = {"eth0": [10, 20], "wlan0": [500, 600]}
        self.assertEqual(bg.network(), {"name": "eth0", "signal": None, "band": None, "speed": 1000, "counters": counters})
        self.w("net/route", "h\nwlan0 00000000 0 3 0 0 600\n")
        self.assertEqual(bg.network(), {"name": "wlan0", "signal": -52, "band": None, "speed": None, "counters": counters})
        self.w("net/dev", "a\nb\nwlan0: x"); self.assertIsNone(bg.network())

    def test_wifi_link(self):
        text = "Connected to 00:00:00:00:00:00 (on wlan0)\n\tfreq: 5240.0\n\tsignal: -55 dBm\n"
        self.assertEqual(bg.parse_link(text), (-55, "5 GHz"))
        self.assertEqual(bg.parse_link("Not connected.\n"), (None, None))

    def test_connections(self):
        row = lambda peer, more: f"0 0 10.0.0.2:40000 {peer} timer:(x) uid:1000 {more}\n"
        text = (row("1.2.3.4:443", "ino:11 sk:1 bytes_sent:5 bytes_acked:6 bytes_received:70")
                + row("127.0.0.1:80", "ino:12 sk:1 bytes_sent:9 bytes_received:9")
                + row("[::1]:80", "ino:13 sk:1 bytes_sent:9") + row("[2001:db8::1]:443", "ino:14 sk:1") + "junk\n")
        self.assertEqual(bg.parse_sockets(text), {"11": [70, 5], "14": [0, 0]})
        self.entry("good", "/usr/bin/good"); self.proc(70, unit="app-good-6.scope"); os.makedirs(bg.PROC + "/70/fd")
        for fd, to in ((3, "socket:[11]"), (4, "socket:[99]"), (5, "/dev/null")): os.symlink(to, f"{bg.PROC}/70/fd/{fd}")
        apps, procs = bg.running_apps()
        self.assertEqual(bg.describe(apps["good"], procs, 100, 100, bg.parse_sockets(text))["net"], {"11": [70, 5]})
        self.assertIsNone(bg.describe(apps["good"], procs, 100, 100)["net"])
        self.assertIsNone(bg.tool("no-such-tool-here"))

    def test_launcher_file_parsing(self):
        self.w("a.desktop", "# x\n[Desktop Entry]\nName = A b \r\nName[de]=Z\nExec=/a --x=1\n[Desktop Action n]\nName=No\n", self.t.name)
        self.assertEqual(bg.read_entry(self.t.name + "/a.desktop"), {"Name": "A b", "Exec": "/a --x=1"})
        self.assertEqual(bg.program('"/opt/My App/run" %U'), "/opt/My App/run")

    def test_roles(self):
        self.assertEqual(bg.role("c", ["/c", "--type=gpu-process", ""]), "gpu-process")
        self.assertEqual(bg.role("c", ["/c --type=renderer --x=1", ""]), "renderer")
        self.assertEqual(bg.role("c", ["/c", "--mytype=a"]), "c")

    def test_rewritten_arguments_not_reported(self):
        self.entry("good", "/usr/bin/good"); self.proc(61, unit="app-good-6.scope")
        self.w("61/cmdline", "/usr/bin/good --token=SECRET")
        apps, procs = bg.running_apps()
        self.assertNotIn("SECRET", repr(bg.describe(apps["good"], procs, 100, 100)))

    def test_arguments_never_reported(self):
        self.entry("good", "/usr/bin/good"); self.proc(60, unit="app-good-6.scope", argv="good --token=SECRET")
        apps, procs = bg.running_apps()
        self.assertNotIn("SECRET", repr(bg.describe(apps["good"], procs, 100, 100)))


class Signals(unittest.TestCase):
    def child(self, code="import time; time.sleep(30)"):
        p = subprocess.Popen([sys.executable, "-c", code], stdout=subprocess.PIPE)
        self.addCleanup(lambda: (p.kill(), p.wait(), p.stdout.close())); return p

    def test_reused_pid_is_not_signalled(self):
        p = self.child(); start = int(bg.parse_stat(bg.read(p.pid, "stat"))[19])
        self.assertFalse(bg.send(p.pid, start + 1, signal.SIGKILL)); self.assertIsNone(p.poll())
        self.assertTrue(bg.send(p.pid, start, signal.SIGTERM)); p.wait(3)
        self.assertFalse(bg.send(p.pid, start, signal.SIGTERM))

    def test_never_stops_itself_or_shell(self):
        procs = bg.processes(); keep = bg.protected(procs)
        self.assertIn(os.getpid(), keep); self.assertIn(os.getppid(), keep)
        self.assertEqual(bg.stop({"pids": [os.getpid()], "roots": [os.getpid()]}, procs, True), 0)

    def test_force_beats_ignored_quit(self):
        p = self.child("import signal,time; signal.signal(15,signal.SIG_IGN); print('r',flush=True); time.sleep(30)")
        p.stdout.readline(); procs = bg.processes(); app = {"pids": [p.pid], "roots": [p.pid]}
        self.assertEqual(bg.stop(app, procs, False), 1); time.sleep(.3); self.assertIsNone(p.poll())
        self.assertEqual(bg.stop(app, procs, True), 1); self.assertEqual(p.wait(3), -9)

    def test_bad_requests_still_answer(self):
        import json
        for args in (["bogus"], ["open"], ["open", "'; rm x"], ["quit", "nope"]):
            r = subprocess.run([sys.executable, "-I", SCRIPT, *args], capture_output=True, text=True, timeout=10)
            self.assertIn("ok", json.loads(r.stdout)); self.assertEqual(r.stderr, "")


unittest.main()
