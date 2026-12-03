// Save and restore the Hyprland session: which apps are open, on which
// workspace/monitor, and the exact dwindle split arrangement and sizes.
//
//   hypr-session save                  snapshot now
//   hypr-session restore [file]        reopen and arrange a snapshot
//   hypr-session watch                 save on window events and every 2 minutes
//   hypr-session prompt [file]         preview a snapshot and ask what to do
//   hypr-session autostart [fallback]  ask, then restore or run fallback, then watch

import { execFileSync, spawn, spawnSync } from "node:child_process";
import fs from "node:fs";
import net from "node:net";
import path from "node:path";
import { runPrompt } from "./prompt.mjs";

const HOME = process.env.HOME;
const STATE_DIR = path.join(process.env.XDG_STATE_HOME || path.join(HOME, ".local/state"), "hypr-session");
const SESSION_FILE = path.join(STATE_DIR, "session.json");
const PREVIOUS_FILE = path.join(STATE_DIR, "session.previous.json");
const CHOICE_FILE = path.join(STATE_DIR, "choice");
const LOG_FILE = path.join(STATE_DIR, "log");
const STAGE = "special:session-restore";
const SCRATCH = "name:restoring";
const PROMPT_CLASS = "hypr-session-prompt";
// Windows managed elsewhere (the dropdowns are started hidden at login).
const IGNORED_CLASSES = new Set([PROMPT_CLASS, ...JSON.parse(process.env.HYPR_SESSION_IGNORED_CLASSES ?? "[]")]);
const BROWSER = (process.env.HYPR_SESSION_BROWSER || "google-chrome-stable").split(/\s+/).filter(Boolean);
const CHROME_DIR = path.join(HOME, ".config/google-chrome");
const CURSOR_STORAGE = path.join(HOME, ".config/Cursor/User/globalStorage/storage.json");

const SAVE_DEBOUNCE_MS = 10_000;
const SAVE_INTERVAL_MS = 120_000;
const LAUNCH_DEADLINE_MS = 45_000;
const SAVE_EVENTS = new Set([
  "openwindow", "closewindow", "movewindow", "movewindowv2",
  "changefloatingmode", "fullscreen", "moveworkspace", "moveworkspacev2",
]);

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

function log(msg) {
  fs.mkdirSync(STATE_DIR, { recursive: true });
  fs.appendFileSync(LOG_FILE, `${new Date().toISOString()} ${msg}\n`);
}

// ---------- Hyprland ----------

const hypr = (what) => JSON.parse(execFileSync("hyprctl", ["-j", what], { encoding: "utf8" }));
const lua = (v) => JSON.stringify(v);

function dispatch(expr) {
  const out = execFileSync("hyprctl", ["dispatch", expr], { encoding: "utf8" }).trim();
  if (out !== "ok") log(`dispatch failed: ${expr} -> ${out}`);
}

const win = (addr) => lua(`address:${addr}`);

function wsTarget(name) {
  if (/^\d+$/.test(name)) return Number(name);
  if (name.startsWith("special")) return lua(name);
  return lua(`name:${name}`);
}

// ---------- /proc ----------

const readProc = (pid, file) => {
  try { return fs.readFileSync(`/proc/${pid}/${file}`, "utf8"); } catch { return null; }
};
// Electron apps rewrite their argv into one space-joined string.
const cmdline = (pid) => {
  const argv = (readProc(pid, "cmdline") ?? "").split("\0").filter(Boolean);
  return argv.length === 1 ? argv[0].split(" ") : argv;
};
const cwdOf = (pid) => {
  try { return fs.readlinkSync(`/proc/${pid}/cwd`); } catch { return null; }
};
const envOf = (pid) =>
  Object.fromEntries(
    (readProc(pid, "environ") ?? "").split("\0").filter(Boolean)
      .map((kv) => [kv.slice(0, kv.indexOf("=")), kv.slice(kv.indexOf("=") + 1)]),
  );

function childrenTable() {
  const children = new Map();
  for (const pid of fs.readdirSync("/proc").filter((d) => /^\d+$/.test(d))) {
    const stat = readProc(pid, "stat");
    if (!stat) continue;
    const ppid = Number(stat.slice(stat.lastIndexOf(")") + 2).split(" ")[1]);
    if (!children.has(ppid)) children.set(ppid, []);
    children.get(ppid).push(Number(pid));
  }
  return children;
}

function descendants(children, pid) {
  const out = [];
  const queue = [...(children.get(pid) ?? [])];
  while (queue.length) {
    const p = queue.shift();
    out.push(p);
    queue.push(...(children.get(p) ?? []));
  }
  return out;
}

const onPath = (name) =>
  (process.env.PATH ?? "").split(":").some((dir) => {
    try { fs.accessSync(path.join(dir, name), fs.constants.X_OK); return true; } catch { return false; }
  });

// ---------- Chrome session (SNSS) ----------

function newestSessionFile(profileDir) {
  const dir = path.join(CHROME_DIR, profileDir, "Sessions");
  try {
    return fs.readdirSync(dir).filter((f) => f.startsWith("Session_"))
      .map((f) => path.join(dir, f))
      .sort((a, b) => fs.statSync(b).mtimeMs - fs.statSync(a).mtimeMs)[0] ?? null;
  } catch { return null; }
}

// Replays session commands (see chrome/browser/sessions/session_service_commands.cc)
// and returns the open normal windows with their tabs in order.
function parseChromeSession(file) {
  const buf = fs.readFileSync(file);
  if (buf.toString("latin1", 0, 4) !== "SNSS") return [];
  const tabs = new Map();
  const windows = new Map();
  const closedTabs = new Set();
  const closedWindows = new Set();
  const tab = (id) => {
    if (!tabs.has(id)) tabs.set(id, { navs: new Map(), selected: 0, index: 0, window: null });
    return tabs.get(id);
  };
  const window = (id) => {
    if (!windows.has(id)) windows.set(id, { type: 0, selectedTab: 0 });
    return windows.get(id);
  };

  let off = 8;
  while (off + 3 <= buf.length) {
    const size = buf.readUInt16LE(off);
    const id = buf.readUInt8(off + 2);
    const p = buf.subarray(off + 3, off + 2 + size);
    off += 2 + size;
    if (p.length < 8) continue;
    switch (id) {
      case 0: tab(p.readInt32LE(4)).window = p.readInt32LE(0); break;
      case 2: tab(p.readInt32LE(0)).index = p.readInt32LE(4); break;
      case 7: tab(p.readInt32LE(0)).selected = p.readInt32LE(4); break;
      case 8: window(p.readInt32LE(0)).selectedTab = p.readInt32LE(4); break;
      case 9: window(p.readInt32LE(0)).type = p.readInt32LE(4); break;
      case 16: closedTabs.add(p.readInt32LE(0)); break;
      case 17: closedWindows.add(p.readInt32LE(0)); break;
      case 6: {
        let o = 4;
        const tabId = p.readInt32LE(o); o += 4;
        const idx = p.readInt32LE(o); o += 4;
        const urlLen = p.readInt32LE(o); o += 4;
        const url = p.toString("utf8", o, o + urlLen); o += (urlLen + 3) & ~3;
        const titleLen = p.readInt32LE(o); o += 4;
        const title = p.toString("utf16le", o, o + titleLen * 2);
        tab(tabId).navs.set(idx, { url, title });
        break;
      }
    }
  }

  const byWindow = new Map();
  for (const [id, t] of tabs) {
    if (closedTabs.has(id) || t.window === null || closedWindows.has(t.window)) continue;
    if ((windows.get(t.window)?.type ?? 0) !== 0) continue;
    const nav = t.navs.get(t.selected) ?? [...t.navs.values()].at(-1);
    if (!nav) continue;
    if (!byWindow.has(t.window)) byWindow.set(t.window, []);
    byWindow.get(t.window).push({ index: t.index, ...nav });
  }
  return [...byWindow.entries()].map(([id, list]) => {
    list.sort((a, b) => a.index - b.index);
    const active = list[Math.min(windows.get(id)?.selectedTab ?? 0, list.length - 1)];
    return { title: active.title, urls: list.map((t) => t.url).filter((u) => !u.startsWith("chrome://newtab")) };
  });
}

function chromeSessionWindows() {
  let profiles = ["Default"];
  try {
    const state = JSON.parse(fs.readFileSync(path.join(CHROME_DIR, "Local State"), "utf8"));
    profiles = state.profile?.last_active_profiles?.length ? state.profile.last_active_profiles : profiles;
  } catch {}
  return profiles.flatMap((profile) => {
    const file = newestSessionFile(profile);
    if (!file) return [];
    try { return parseChromeSession(file).map((w) => ({ ...w, profile })); } catch (e) {
      log(`chrome session parse failed for ${profile}: ${e.message}`);
      return [];
    }
  });
}

// ---------- capture ----------

function cursorFolders() {
  try {
    const state = JSON.parse(fs.readFileSync(CURSOR_STORAGE, "utf8")).windowsState ?? {};
    return [state.lastActiveWindow, ...(state.openedWindows ?? [])]
      .map((w) => w?.folder).filter(Boolean)
      .map((uri) => decodeURIComponent(uri.replace(/^file:\/\//, "")));
  } catch { return []; }
}

const cursorFolderName = (title) => {
  const parts = title.split(" - ");
  return parts.length >= 2 && parts.at(-1) === "Cursor" ? parts.at(-2) : null;
};

function claudeTranscriptExists(configDir, sessionId) {
  const projects = path.join(configDir, "projects");
  try {
    return fs.readdirSync(projects).some((d) => fs.existsSync(path.join(projects, d, `${sessionId}.jsonl`)));
  } catch { return false; }
}

function captureTerminal(c, children) {
  const shell = children.get(c.pid)?.[0];
  const cwd = cwdOf(shell ?? c.pid) ?? HOME;
  const claudePid = descendants(children, c.pid).find((p) => path.basename(cmdline(p)[0] ?? "") === "claude");
  if (!claudePid) return { kind: "terminal", cwd };
  const configDir = envOf(claudePid).CLAUDE_CONFIG_DIR || path.join(HOME, ".claude");
  let sessionId = null;
  try {
    sessionId = JSON.parse(fs.readFileSync(path.join(configDir, "sessions", `${claudePid}.json`), "utf8")).sessionId;
  } catch {}
  if (sessionId && !claudeTranscriptExists(configDir, sessionId)) sessionId = null;
  return { kind: "terminal", cwd, claude: { configDir, sessionId } };
}

function captureApp(c) {
  const argv = cmdline(c.pid);
  if (!argv.length) return null;
  const name = path.basename(argv[0]).replace(/^\.(.+)-wrapped$/, "$1");
  if (!onPath(name)) return null;
  const args = argv.slice(1).filter((a) => !a.startsWith("-") && !a.includes("/nix/store"));
  return { kind: "app", command: [name, ...args] };
}

function snapshot() {
  const monitors = hypr("monitors");
  const workspaces = hypr("workspaces");
  const clients = hypr("clients").filter(
    (c) => c.mapped && !c.hidden && c.workspace.name !== STAGE && !IGNORED_CLASSES.has(c.class),
  );
  const descOf = Object.fromEntries(monitors.map((m) => [m.name, m.description]));
  const wsMonitor = Object.fromEntries(workspaces.map((w) => [w.name, descOf[w.monitor]]));
  const children = childrenTable();
  const folders = cursorFolders();
  const chromePool = chromeSessionWindows();

  const chromeClients = clients.filter((c) => c.class === "google-chrome");
  const chromeMatch = new Map();
  for (const c of chromeClients) {
    const title = c.title.replace(/ - Google Chrome$/, "");
    const i = chromePool.findIndex((w) => w.title === title || (w.title && title.startsWith(w.title)));
    if (i >= 0) chromeMatch.set(c.address, chromePool.splice(i, 1)[0]);
  }
  for (const c of chromeClients) {
    if (!chromeMatch.has(c.address) && chromePool.length) chromeMatch.set(c.address, chromePool.shift());
  }

  const windows = [];
  for (const c of clients) {
    let data = null;
    if (c.class === "Alacritty") {
      data = captureTerminal(c, children);
    } else if (c.class === "cursor") {
      const name = cursorFolderName(c.title);
      const folder = name && folders.find((f) => path.basename(f) === name);
      if (folder) data = { kind: "cursor", folder };
    } else if (c.class === "google-chrome") {
      const w = chromeMatch.get(c.address);
      if (w) data = { kind: "chrome", profile: w.profile, urls: w.urls };
    } else {
      data = captureApp(c);
    }
    if (!data) continue;
    windows.push({
      class: c.class,
      title: c.title,
      workspace: c.workspace.name,
      monitor: wsMonitor[c.workspace.name] ?? null,
      at: c.at,
      size: c.size,
      floating: c.floating,
      fullscreen: c.fullscreen,
      ...data,
    });
  }

  return {
    monitors: monitors.map((m) => ({
      description: m.description,
      activeWorkspace: m.activeWorkspace.name,
      focused: m.focused,
      ...monitorGeometry(m),
    })),
    windows,
  };
}

// Layout-space rectangle of a monitor (rotation and scale applied).
function monitorGeometry(m) {
  const rotated = m.transform % 2 === 1;
  return {
    x: m.x,
    y: m.y,
    width: Math.round((rotated ? m.height : m.width) / m.scale),
    height: Math.round((rotated ? m.width : m.height) / m.scale),
  };
}

function save() {
  const state = spawnSync("systemctl", ["is-system-running"], { encoding: "utf8" }).stdout.trim();
  if (state === "stopping") return;
  const snap = snapshot();
  if (!snap.windows.length) return;
  let previous = null;
  try { previous = JSON.parse(fs.readFileSync(SESSION_FILE, "utf8")).session; } catch {}
  if (JSON.stringify(previous) === JSON.stringify(snap)) return;
  fs.mkdirSync(STATE_DIR, { recursive: true });
  const tmp = `${SESSION_FILE}.tmp`;
  fs.writeFileSync(tmp, JSON.stringify({ savedAt: new Date().toISOString(), session: snap }, null, 2));
  fs.renameSync(tmp, SESSION_FILE);
}

// ---------- restore ----------

function launch(command, opts = {}) {
  const child = spawn(command[0], command.slice(1), { detached: true, stdio: "ignore", ...opts });
  child.on("error", (e) => log(`launch failed: ${command.join(" ")}: ${e.message}`));
  child.unref();
  return child.pid;
}

const shq = (s) => `'${s.replaceAll("'", "'\\''")}'`;

function launchTerminal(slot) {
  const args = ["--working-directory", slot.cwd];
  if (slot.claude) {
    const env = slot.claude.configDir === path.join(HOME, ".claude") ? "" : `env CLAUDE_CONFIG_DIR=${shq(slot.claude.configDir)} `;
    const resume = slot.claude.sessionId ? ` --resume ${slot.claude.sessionId}` : "";
    args.push("-e", "fish", "-C", `${env}claude${resume}`);
  }
  return launch(["alacritty", ...args]);
}

// Guillotine-cut the tiled rectangles back into a dwindle-style binary tree.
function buildTree(items) {
  if (items.length === 1) return { leaf: items[0] };
  for (const [axis, dir] of [[0, "r"], [1, "d"]]) {
    const sorted = [...items].sort((a, b) => a.at[axis] - b.at[axis]);
    for (let k = 1; k < sorted.length; k++) {
      const a = sorted.slice(0, k);
      const b = sorted.slice(k);
      const aEnd = Math.max(...a.map((w) => w.at[axis] + w.size[axis]));
      const bStart = Math.min(...b.map((w) => w.at[axis]));
      if (aEnd <= bStart) return { dir, a: buildTree(a), b: buildTree(b) };
    }
  }
  return { dir: null, a: { leaf: items[0] }, b: buildTree(items.slice(1)) };
}

const firstLeaf = (node) => node.leaf ?? firstLeaf(node.a);

function placeTree(node, existing, target) {
  if (node.leaf) return;
  const next = firstLeaf(node.b);
  dispatch(`hl.dsp.focus({ window = ${win(existing.addr)} })`);
  if (node.dir) dispatch(`hl.dsp.layout(${lua(`preselect ${node.dir}`)})`);
  dispatch(`hl.dsp.window.move({ window = ${win(next.addr)}, workspace = ${target}, follow = false })`);
  placeTree(node.a, existing, target);
  placeTree(node.b, next, target);
}

function arrangeWorkspace(name, slots) {
  const target = wsTarget(name);
  const special = name.startsWith("special");
  const monitor = slots.find((s) => s.monitor)?.monitor;
  if (!special) {
    if (monitor) dispatch(`hl.dsp.focus({ monitor = ${lua(`desc:${monitor}`)} })`);
    dispatch(`hl.dsp.focus({ workspace = ${target} })`);
    if (monitor) dispatch(`hl.dsp.workspace.move({ workspace = ${target}, monitor = ${lua(`desc:${monitor}`)} })`);
  }

  const tiled = slots.filter((s) => !s.floating);
  if (tiled.length) {
    const tree = buildTree(tiled);
    const first = firstLeaf(tree);
    dispatch(`hl.dsp.window.move({ window = ${win(first.addr)}, workspace = ${target}, follow = false })`);
    if (special) {
      for (const s of tiled.slice(1)) dispatch(`hl.dsp.window.move({ window = ${win(s.addr)}, workspace = ${target}, follow = false })`);
    } else {
      placeTree(tree, first, target);
      if (tiled.length > 1) {
        for (let pass = 0; pass < 2; pass++) {
          for (const s of tiled) {
            dispatch(`hl.dsp.window.resize({ window = ${win(s.addr)}, x = ${s.size[0]}, y = ${s.size[1]}, relative = false })`);
          }
        }
      }
    }
  }

  for (const s of slots.filter((x) => x.floating)) {
    dispatch(`hl.dsp.window.move({ window = ${win(s.addr)}, workspace = ${target}, follow = false })`);
    dispatch(`hl.dsp.window.float({ window = ${win(s.addr)}, action = "set" })`);
    dispatch(`hl.dsp.window.resize({ window = ${win(s.addr)}, x = ${s.size[0]}, y = ${s.size[1]}, relative = false })`);
    dispatch(`hl.dsp.window.move({ window = ${win(s.addr)}, x = ${s.at[0]}, y = ${s.at[1]}, relative = false })`);
  }

  for (const s of slots.filter((x) => x.fullscreen)) {
    const mode = s.fullscreen === 1 ? "maximized" : "fullscreen";
    dispatch(`hl.dsp.window.fullscreen({ window = ${win(s.addr)}, action = "set", mode = ${lua(mode)} })`);
  }
}

const locked = () => spawnSync("pgrep", ["-x", "hyprlock"]).status === 0;

const stage = (addr) => dispatch(`hl.dsp.window.move({ window = ${win(addr)}, workspace = ${lua(STAGE)}, follow = false })`);

// Matches already-open windows to snapshot slots, so restoring over a live
// session reuses them instead of launching duplicates.
function adoptExisting(slots) {
  const children = childrenTable();
  const chromePool = chromeSessionWindows();
  const claimed = new Set(slots.map((s) => s.claude?.sessionId).filter(Boolean));
  const sameClaude = (want, have) => {
    if (!want || !have) return !want && !have;
    if (want.configDir !== have.configDir) return false;
    return want.sessionId ? want.sessionId === have.sessionId : !claimed.has(have.sessionId);
  };
  for (const c of hypr("clients")) {
    if (!c.mapped || c.hidden) continue;
    const open = slots.filter((s) => !s.addr);
    let slot = null;
    if (c.class === "Alacritty") {
      const t = captureTerminal(c, children);
      slot = open.find((s) => s.kind === "terminal" && s.cwd === t.cwd && sameClaude(s.claude, t.claude));
    } else if (c.class === "cursor") {
      const name = cursorFolderName(c.title);
      slot = name ? open.find((s) => s.kind === "cursor" && path.basename(s.folder) === name) : null;
    } else if (c.class === "google-chrome") {
      const title = c.title.replace(/ - Google Chrome$/, "");
      const urls = chromePool.find((w) => w.title === title || (w.title && title.startsWith(w.title)))?.urls ?? [];
      slot = open.find((s) => s.kind === "chrome" && s.urls.some((u) => urls.includes(u)));
    } else {
      slot = open.find((s) => s.kind === "app" && s.class === c.class);
    }
    if (!slot) continue;
    slot.addr = c.address;
    stage(c.address);
  }
}

async function restore(file = SESSION_FILE) {
  const snap = JSON.parse(fs.readFileSync(file, "utf8")).session;
  const known = new Set(hypr("clients").map((c) => c.address));
  // Snapshots saved before a class was ignored can still contain it.
  const slots = snap.windows
    .filter((w) => !IGNORED_CLASSES.has(w.class))
    .map((w) => ({ ...w, addr: null, required: true, pid: null }));

  // New windows open on the focused workspace; keep them off already-arranged ones.
  const home = hypr("monitors").find((m) => m.focused)?.description;
  const scratch = () => {
    if (home) dispatch(`hl.dsp.focus({ monitor = ${lua(`desc:${home}`)} })`);
    dispatch(`hl.dsp.focus({ workspace = ${lua(SCRATCH)} })`);
  };
  scratch();
  adoptExisting(slots);

  const apps = new Map();
  for (const s of slots.filter((x) => x.kind === "app")) {
    const key = s.command.join("\0");
    if (apps.has(key)) s.required = false;
    else apps.set(key, s);
  }

  for (const s of slots.filter((x) => x.kind === "terminal" && !x.addr)) s.pid = launchTerminal(s);
  for (const s of apps.values()) if (!s.addr) launch(s.command);

  const cursorPaths = [...new Set(slots.filter((x) => x.kind === "cursor" && !x.addr).map((x) => x.folder))];
  if (cursorPaths.length) launch(["cursor", cursorPaths[0]]);
  let cursorRestLaunched = cursorPaths.length <= 1;

  // Chrome is started with one window; once it is up, the remaining windows are
  // requested together and matched in the order they appear.
  const chromeQueue = slots.filter((x) => x.kind === "chrome" && !x.addr);
  const chromePending = [];
  const launchChrome = (s) => {
    chromePending.push(s);
    launch([...BROWSER, `--profile-directory=${s.profile}`, "--new-window", ...s.urls]);
  };
  if (chromeQueue.length) launchChrome(chromeQueue.shift());

  const byWorkspace = new Map();
  for (const s of slots) {
    if (!byWorkspace.has(s.workspace)) byWorkspace.set(s.workspace, []);
    byWorkspace.get(s.workspace).push(s);
  }
  const arranged = new Set();
  // Arrange each workspace as soon as its windows are in, so one slow app only delays its own workspace.
  const arrangeReady = (force) => {
    for (const [name, list] of byWorkspace) {
      if (arranged.has(name) || (!force && list.some((s) => s.required && !s.addr))) continue;
      arranged.add(name);
      const present = list.filter((s) => s.addr);
      if (!present.length) continue;
      arrangeWorkspace(name, present);
      scratch();
    }
  };

  const deadline = Date.now() + LAUNCH_DEADLINE_MS;
  while (Date.now() < deadline && arranged.size < byWorkspace.size) {
    for (const c of hypr("clients")) {
      // Electron apps can map a window before setting its class; check it again later.
      if (known.has(c.address) || !c.class) continue;
      const open = slots.filter((s) => !s.addr);
      let slot = null;
      if (c.class === "Alacritty") slot = open.find((s) => s.kind === "terminal" && s.pid === c.pid);
      else if (c.class === "cursor") {
        const name = cursorFolderName(c.title);
        if (!name) continue;
        slot = open.find((s) => s.kind === "cursor" && path.basename(s.folder) === name);
        if (!cursorRestLaunched) {
          for (const p of cursorPaths.slice(1)) launch(["cursor", p]);
          cursorRestLaunched = true;
        }
      } else if (c.class === "google-chrome") {
        slot = chromePending.shift() ?? null;
        known.add(c.address);
        while (chromeQueue.length) {
          await sleep(300);
          launchChrome(chromeQueue.shift());
        }
      } else slot = open.find((s) => s.kind === "app" && s.class === c.class);

      if (!slot) continue;
      known.add(c.address);
      slot.addr = c.address;
      stage(c.address);
    }
    if (!locked()) arrangeReady(false);
    await sleep(250);
  }
  for (const s of slots.filter((x) => x.required && !x.addr)) log(`not restored: ${s.class} ${s.title}`);

  while (locked()) await sleep(500);
  arrangeReady(true);

  const order = [...snap.monitors.filter((m) => !m.focused), ...snap.monitors.filter((m) => m.focused)];
  for (const m of order) {
    dispatch(`hl.dsp.focus({ monitor = ${lua(`desc:${m.description}`)} })`);
    dispatch(`hl.dsp.focus({ workspace = ${wsTarget(m.activeWorkspace)} })`);
  }
}

// ---------- watch ----------

function trySave() {
  try { save(); } catch (e) { log(`save failed: ${e.message}`); }
}

function watch() {
  const sock = path.join(process.env.XDG_RUNTIME_DIR, "hypr", process.env.HYPRLAND_INSTANCE_SIGNATURE, ".socket2.sock");
  let timer = null;
  let pending = "";
  const conn = net.connect(sock);
  conn.setEncoding("utf8");
  conn.on("data", (chunk) => {
    const lines = (pending + chunk).split("\n");
    pending = lines.pop();
    if (lines.some((l) => SAVE_EVENTS.has(l.split(">>")[0]))) {
      clearTimeout(timer);
      timer = setTimeout(trySave, SAVE_DEBOUNCE_MS);
    }
  });
  conn.on("close", () => process.exit(0));
  conn.on("error", (e) => { log(`event socket: ${e.message}`); process.exit(1); });
  setInterval(trySave, SAVE_INTERVAL_MS);
}

// ---------- prompt ----------

function prompt(file, fallback) {
  const { savedAt, session } = JSON.parse(fs.readFileSync(file, "utf8"));
  const geo = Object.fromEntries(
    (session.monitors.every((m) => m.width) ? session.monitors : hypr("monitors").map((m) => ({ ...m, ...monitorGeometry(m) })))
      .map((m) => [m.description, { x: m.x, y: m.y, width: m.width, height: m.height }]),
  );
  runPrompt({ snap: session, savedAt, geo, fallback, choiceFile: CHOICE_FILE });
}

// The monitor under the mouse pointer; a newly mapped window steals focus, so
// the focused monitor is not a reliable answer once the prompt is open.
function monitorAtCursor() {
  const monitors = hypr("monitors");
  const { x, y } = hypr("cursorpos");
  return (
    monitors.find((m) => {
      const g = monitorGeometry(m);
      return x >= g.x && x < g.x + g.width && y >= g.y && y < g.y + g.height;
    }) ?? monitors.find((m) => m.focused)
  );
}

function centerOn(m, addr) {
  if (!m) return;
  const g = monitorGeometry(m);
  const w = Math.round(g.width * 0.6);
  const h = Math.round(g.height * 0.7);
  dispatch(`hl.dsp.window.move({ window = ${win(addr)}, monitor = ${lua(`desc:${m.description}`)}, follow = false })`);
  dispatch(`hl.dsp.window.resize({ window = ${win(addr)}, x = ${w}, y = ${h}, relative = false })`);
  dispatch(`hl.dsp.window.move({ window = ${win(addr)}, x = ${g.x + Math.round((g.width - w) / 2)}, y = ${g.y + Math.round((g.height - h) / 2)}, relative = false })`);
}

// Shows the prompt in a floating terminal and waits until it is answered.
async function ask(file, fallback) {
  fs.rmSync(CHOICE_FILE, { force: true });
  const target = monitorAtCursor();
  const child = spawn("alacritty", [
    "--class", PROMPT_CLASS,
    "--title", "Restore session",
    "-o", "window.padding.x=32",
    "-o", "window.padding.y=24",
    "-e", process.execPath, process.argv[1], "prompt", file, ...(fallback ? ["--fallback"] : []),
  ], { stdio: "ignore" });
  const exited = new Promise((resolve) => child.on("close", resolve));

  let addr = null;
  for (let i = 0; i < 100 && !addr; i++) {
    addr = hypr("clients").find((c) => c.pid === child.pid)?.address ?? null;
    if (!addr) await sleep(100);
  }
  if (addr) {
    centerOn(target, addr);
    if (locked()) {
      while (locked()) await sleep(300);
      centerOn(monitorAtCursor(), addr);
    }
  }

  await exited;
  try { return fs.readFileSync(CHOICE_FILE, "utf8").trim(); } catch { return "none"; }
}

// ---------- main ----------

const [cmd, ...args] = process.argv.slice(2);
switch (cmd) {
  case "save":
    save();
    break;
  case "restore":
    await restore(args[0]);
    break;
  case "watch":
    watch();
    break;
  case "prompt":
    prompt(args[0] ?? SESSION_FILE, args.includes("--fallback"));
    break;
  case "ask":
    console.log(await ask(args[0] ?? SESSION_FILE, null));
    break;
  case "autostart": {
    const fallback = args[0] && onPath(args[0]) ? args[0] : null;
    let choice = fallback ? "fallback" : "none";
    if (fs.existsSync(SESSION_FILE)) {
      fs.copyFileSync(SESSION_FILE, PREVIOUS_FILE);
      choice = await ask(PREVIOUS_FILE, fallback);
    }
    if (choice === "restore") {
      try { await restore(PREVIOUS_FILE); } catch (e) { log(`restore failed: ${e.stack}`); }
    } else if (choice === "fallback" && fallback) {
      spawnSync(fallback, { stdio: "ignore" });
    }
    watch();
    break;
  }
  default:
    console.error("usage: hypr-session save | restore [file] | watch | prompt [file] | autostart [fallback-command]");
    process.exit(2);
}
