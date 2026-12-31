import QtQuick
import org.kde.taskmanager as TaskManager
import org.kde.plasma.plasma5support as P5Support

// Everything the panel shows: open windows, running apps, usage history and system load.
Item {
    id: src

    // Set while the panel is open; nothing is sampled when it is closed.
    property bool live: false

    property alias tasks: tasksModel
    property int count: 0
    // Opening the popup takes focus, so remember the window that had it.
    property string lastActive: ""

    property var apps: ({})           // key -> latest sample, with cpu in percent of the machine
    property var keyOfPid: ({})
    property var backgroundKeys: []   // apps running with no window open
    property var system: null
    property var network: ({ down: [], up: [] })  // bytes per second, two readings a second
    property var networkBefore: null
    readonly property int networkSlots: 60
    readonly property var downRate: recentRate(network.down)
    readonly property var upRate: recentRate(network.up)
    property var history: ({})        // key -> { cpu: [], mem: [] }; "" is the whole system
    property var stopping: ({})       // key -> { since, force, stuck }
    property string error: ""

    // Who uses the network most: { kind: "quiet" | "app" | "other", name, rate }, null if unknown.
    property var talker: null
    // Processor use needs two samples, so the second one comes quickly after opening.
    property bool warm: false

    readonly property string listingFailed: "Can't read app details, retrying. "

    property var previous: null
    readonly property int historyLength: 45
    readonly property var roles: TaskManager.AbstractTasksModel
    readonly property string script: decodeURIComponent(
        String(Qt.resolvedUrl("../code/background.py")).replace(/^file:\/\//, ""))

    // --- formatting ---
    function formatMemory(kb) {
        return kb >= 1048576 ? (kb / 1048576).toFixed(1) + " GB" : Math.round(kb / 1024) + " MB";
    }
    // Terminal style: 215M, 1.9G
    function formatShort(kb) {
        return kb >= 1048576 ? (kb / 1048576).toFixed(1) + "G" : kb >= 1024 ? Math.round(kb / 1024) + "M" : "–";
    }
    function formatTemperature(celsius) {
        return celsius === null || celsius === undefined ? "" : celsius + "°C";
    }
    function formatRate(bytes) {
        return bytes === null ? "–" : bytes >= 1e9 ? (bytes / 1e9).toFixed(1) + " GB/s" : bytes >= 1e6 ? (bytes / 1e6).toFixed(1) + " MB/s"
            : bytes >= 1000 ? Math.round(bytes / 1000) + " kB/s" : Math.round(bytes) + " B/s";
    }
    function formatPercent(value) {
        return value === null || value === undefined ? "–" : value < 0.05 ? "0%"
            : value > 0 && value < 9.95 ? value.toFixed(1) + "%" : Math.round(value) + "%";
    }
    function formatDuration(seconds) {
        const d = Math.floor(seconds / 86400), h = Math.floor(seconds / 3600) % 24, m = Math.floor(seconds / 60) % 60;
        return d ? d + " d " + h + " h" : h ? h + " h " + m + " min" : m ? m + " min" : "under a minute";
    }

    // --- windows ---
    function valueAt(row, role) { return tasksModel.data(tasksModel.index(row, 0), role); }
    function windowKey(ids) { return ids && ids.length ? String(ids[0]) : ""; }
    function keyForWindow(pid, appId) {
        const id = String(appId || "").replace(/\.desktop$/, "");
        return keyOfPid[pid] || (apps[id] ? id : "");
    }
    function rowsOf(key) {
        const rows = [];
        for (let i = 0; i < tasksModel.count; ++i) {
            if (valueAt(i, roles.IsWindow) && keyForWindow(valueAt(i, roles.AppPid), valueAt(i, roles.AppId)) === key) {
                rows.push(i);
            }
        }
        return rows;
    }
    function refreshWindows() {
        let n = 0;
        const windowed = new Set();
        for (let i = 0; i < tasksModel.count; ++i) {
            if (!valueAt(i, roles.IsWindow)) continue;
            ++n;
            windowed.add(keyForWindow(valueAt(i, roles.AppPid), valueAt(i, roles.AppId)));
        }
        count = n;
        const next = Object.keys(apps).filter(k => !windowed.has(k));
        // Replace the list only when it changes, so rows are not rebuilt under the pointer.
        if (next.join("\n") !== backgroundKeys.join("\n")) backgroundKeys = next;
    }
    function noteActive() {
        const idx = tasksModel.activeTask;
        if (idx && idx.valid) lastActive = windowKey(tasksModel.data(idx, roles.WinIdList));
    }
    function activate(row) { tasksModel.requestActivate(tasksModel.index(row, 0)); }
    function toggleMinimized(row) { tasksModel.requestToggleMinimized(tasksModel.index(row, 0)); }
    function close(row) { tasksModel.requestClose(tasksModel.index(row, 0)); }
    function minimizeAll() {
        for (let i = 0; i < tasksModel.count; ++i) {
            if (valueAt(i, roles.IsWindow) && valueAt(i, roles.IsMinimizable) && !valueAt(i, roles.IsMinimized)) {
                toggleMinimized(i);
            }
        }
    }

    // --- apps ---
    function quote(text) { return "'" + String(text).replace(/'/g, "'\\''") + "'"; }
    function run(action, key) {
        // "timeout" guarantees an answer even if something in the system hangs.
        shell.connectSource("/usr/bin/timeout " + (action === "open" ? 20 : 6) + " /usr/bin/python3 -I "
                            + quote(script) + " " + action + (key ? " " + quote(key) : ""));
    }
    function openApp(key) {
        const rows = rowsOf(key);
        if (rows.length) activate(rows[0]);
        else run("open", key);
    }
    function stopApp(key, force) {
        setStopping(key, { since: Date.now(), force: force, stuck: false });
        run(force ? "force" : "quit", key);
    }
    function setStopping(key, state) {
        const next = Object.assign({}, stopping);
        if (state) next[key] = state; else delete next[key];
        stopping = next;
    }
    function checkStopping() {
        for (const key in stopping) {
            const s = stopping[key];
            // Forget old requests: the app may have been kept on purpose, or started again.
            if (!apps[key] || Date.now() - s.since > 30000) {
                setStopping(key, null);
            } else if (!s.stuck && Date.now() - s.since > 6000) {
                if (s.force) report("Could not force " + apps[key].name + " to quit");
                setStopping(key, { since: s.since, force: s.force, stuck: true });
            }
        }
    }
    function report(message) { error = message; errorTimer.restart(); }

    // Averages the last second, so the number is readable while the graph stays quick.
    function recentRate(list) {
        const last = list.slice(-2);
        return last.length ? last.reduce((a, b) => a + b, 0) / last.length : null;
    }
    // Takes /proc/uptime followed by /proc/net/dev.
    function takeNetwork(text) {
        const lines = text.split("\n"), now = { time: parseFloat(lines[0]), cards: {} };
        for (const line of lines.slice(1)) {
            const m = line.match(/^\s*(\S+):\s*(.*)$/);
            if (!m) continue;
            const f = m[2].split(/\s+/).map(Number);
            if (f.length >= 9 && !isNaN(f[0]) && !isNaN(f[8])) now.cards[m[1]] = [f[0], f[8]];
        }
        if (isNaN(now.time)) return;
        const before = networkBefore, seconds = before ? now.time - before.time : 0;
        if (before && seconds < 0.1) return;
        networkBefore = now;
        if (!before || seconds > 5 || !system || !system.net) return;
        let down = 0, up = 0;
        // Only real cards, each on its own, so one that appears or resets causes no false spike.
        for (const name in system.net.counters) {
            const a = before.cards[name], b = now.cards[name];
            if (!a || !b) continue;
            down += Math.max(0, b[0] - a[0]) / seconds;
            up += Math.max(0, b[1] - a[1]) / seconds;
        }
        const add = (list, value) => list.concat([value]).slice(-networkSlots);
        network = { down: add(network.down, down), up: add(network.up, up) };
    }

    function push(list, value) { return (list || []).concat([value]).slice(-historyLength); }
    function takeSample(sample) {
        const before = previous && sample.time - previous.time < 15 ? previous : null;
        const old = before ? before.byKey : {}, past = before ? history : {};
        const seconds = before ? sample.time - before.time : 0;
        const nextApps = {}, nextPids = {}, nextHistory = {};
        for (const app of sample.apps) {
            const groups = {}, was = old[app.key];
            const share = ticks => 100 * ticks / (sample.hertz * sample.system.cores * seconds);
            let ticks = 0;
            for (const pid in app.procs) {
                const [role, kb, t, start] = app.procs[pid];
                const w = was ? was.procs[pid] : null;
                // Same id and same start time, or it is a different process.
                const used = w && w[3] === start ? Math.max(0, t - w[2]) : 0;
                ticks += used;
                const g = groups[role] || (groups[role] = { role: role, count: 0, kb: 0, cpu: 0 });
                g.count++; g.kb += kb;
                if (seconds > 0) g.cpu += share(used);
                nextPids[pid] = app.key;
            }
            app.cpu = was && seconds > 0 ? share(ticks) : null;
            app.memory = app.ram + app.swap;
            app.traffic = was && was.net && app.net && seconds > 0 ? 0 : null;
            if (app.traffic !== null) {
                for (const id in app.net) {
                    const now = app.net[id], then = was.net[id] || [0, 0];
                    app.traffic += (Math.max(0, now[0] - then[0]) + Math.max(0, now[1] - then[1])) / seconds;
                }
            }
            app.groups = Object.values(groups).sort((a, b) => b.kb - a.kb);
            const h = past[app.key] || {};
            nextHistory[app.key] = { cpu: app.cpu === null ? h.cpu || [] : push(h.cpu, app.cpu), mem: push(h.mem, app.memory), vram: push(h.vram, app.vram) };
            nextApps[app.key] = app;
        }
        const s = sample.system, p = before ? before.system : null;
        s.cpu = p && s.total > p.total ? 100 * (s.busy - p.busy) / (s.total - p.total) : null;
        const h = past[""] || {};
        nextHistory[""] = { cpu: s.cpu === null ? h.cpu || [] : push(h.cpu, s.cpu), mem: push(h.mem, s.ram) };

        talker = findTalker(nextApps, s.net, p ? p.net : null, seconds);
        warm = before !== null;
        previous = { time: sample.time, byKey: nextApps, system: s };
        history = nextHistory;
        keyOfPid = nextPids;
        apps = nextApps;
        system = s;
        refreshWindows();
        checkStopping();
    }

    // Apps are known by their TCP traffic. The rest of what the card moved is UDP, such as
    // some video and calls, or belongs to the system; say so rather than blame the wrong app.
    function findTalker(list, now, then, seconds) {
        if (!now || !then || seconds <= 0) return null;
        let total = 0, known = 0, top = null;
        for (const name in now.counters) {
            const a = then.counters[name], b = now.counters[name];
            if (a) total += (Math.max(0, b[0] - a[0]) + Math.max(0, b[1] - a[1])) / seconds;
        }
        if (total < 10000) return { kind: "quiet", name: "", rate: total };
        let measured = false;
        for (const key in list) {
            const app = list[key];
            if (app.traffic === null) continue;
            measured = true;
            known += app.traffic;
            if (!top || app.traffic > top.traffic) top = app;
        }
        if (!measured) return null;
        const rest = Math.max(0, total - known);
        return top.traffic >= rest ? { kind: "app", name: top.name, rate: top.traffic }
                                   : { kind: "other", name: "", rate: rest };
    }

    TaskManager.TasksModel {
        id: tasksModel
        groupMode: TaskManager.TasksModel.GroupDisabled
        sortMode: TaskManager.TasksModel.SortAlpha
        // Many changes arrive at once; count them once.
        onCountChanged: Qt.callLater(src.refreshWindows)
        onDataChanged: Qt.callLater(src.refreshWindows)
        onActiveTaskChanged: src.noteActive()
        Component.onCompleted: { src.refreshWindows(); src.noteActive(); }
    }

    P5Support.DataSource {
        id: shell
        engine: "executable"
        onNewData: (command, result) => {
            disconnectSource(command);
            const listing = command.endsWith(" list");
            let answer;
            try {
                answer = JSON.parse(result.stdout);
            } catch (e) {
                answer = { ok: false, error: result["exit code"] === 124 ? "The system took too long to answer"
                                                                          : "No usable answer from the helper script" };
            }
            if (!answer.ok) {
                src.report((listing ? src.listingFailed : "") + answer.error);
            } else if (listing) {
                try {
                    src.takeSample(answer);
                    if (src.error.startsWith(src.listingFailed)) src.error = "";
                } catch (e) {
                    console.warn("Task Sentinel:", e);
                    src.report(src.listingFailed + "The details were incomplete");
                }
            }
        }
    }
    // The network has its own reader: far cheaper than the full sample, so it can run often.
    onLiveChanged: if (live) { network = { down: [], up: [] }; networkBefore = null; talker = null; warm = false; }
    P5Support.DataSource {
        id: networkShell
        engine: "executable"
        onNewData: (command, result) => {
            disconnectSource(command);
            src.takeNetwork(result.stdout || "");
        }
    }
    Timer {
        interval: 500
        repeat: true
        running: src.live
        triggeredOnStart: true
        onTriggered: networkShell.connectSource("/usr/bin/cat /proc/uptime /proc/net/dev")
    }
    Timer {
        interval: src.warm ? 2000 : 700
        repeat: true
        running: src.live
        triggeredOnStart: true
        onTriggered: src.run("list")
    }
    Timer { id: errorTimer; interval: 8000; onTriggered: src.error = "" }
}
