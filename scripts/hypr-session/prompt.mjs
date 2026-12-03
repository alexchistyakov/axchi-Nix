// Full-screen TUI asking whether to restore the saved session, with a scaled
// map of the monitors showing each workspace's windows in their saved layout.
// Colors use the 16-color palette so the terminal theme (stylix) applies.

import fs from "node:fs";
import path from "node:path";

const HOME = process.env.HOME;
const CELL_ASPECT = 2.1;
const sgr = (...codes) => `\x1b[${codes.join(";")}m`;
const RESET = sgr(0);
const DIM = sgr(90);
const BOLD = sgr(1);
const KIND_COLOR = { chrome: 3, cursor: 4, claude: 5, terminal: 2, app: 6 };

const WIDE = /[\p{Extended_Pictographic}\u{FE0F}\u{200D}\u{1100}-\u{115F}\u{2E80}-\u{A4CF}\u{AC00}-\u{D7A3}\u{F900}-\u{FAFF}\u{FE30}-\u{FE4F}\u{FF00}-\u{FF60}\u{FFE0}-\u{FFE6}]/gu;
const clean = (s) => (s ?? "").replace(WIDE, "").replace(/\s+/g, " ").trim();
const tilde = (p) => (p?.startsWith(HOME) ? `~${p.slice(HOME.length)}` : p ?? "");
const visible = (s) => s.replace(/\x1b\[[0-9;]*m/g, "").length;
const wsSort = (a, b) => (Number(a) || 1e9) - (Number(b) || 1e9) || a.localeCompare(b);

function describe(w) {
  switch (w.kind) {
    case "chrome": {
      const extra = w.urls.length > 1 ? ` +${w.urls.length - 1} tabs` : "";
      return { name: "Chrome", detail: `${clean(w.title.replace(/ - Google Chrome$/, ""))}${extra}`, color: KIND_COLOR.chrome };
    }
    case "cursor":
      return { name: "Cursor", detail: path.basename(w.folder), color: KIND_COLOR.cursor };
    case "terminal":
      if (w.claude) {
        const account = path.basename(w.claude.configDir).replace(/^\.claude-?/, "") || "personal";
        const what = w.claude.sessionId ? "resume" : "new";
        return { name: `Claude ${account}`, detail: `${path.basename(w.cwd)} · ${what}`, color: KIND_COLOR.claude };
      }
      return { name: "Terminal", detail: tilde(w.cwd), color: KIND_COLOR.terminal };
    default: {
      const name = w.command[0];
      return { name: name[0].toUpperCase() + name.slice(1), detail: "", color: KIND_COLOR.app };
    }
  }
}

class Canvas {
  constructor(w, h) {
    this.w = w;
    this.h = h;
    this.cells = Array.from({ length: h }, () => Array.from({ length: w }, () => [" ", ""]));
  }

  put(x, y, ch, style = "") {
    if (x >= 0 && y >= 0 && x < this.w && y < this.h) this.cells[y][x] = [ch, style];
  }

  text(x, y, str, style = "", max = Infinity) {
    [...str].slice(0, Math.max(0, max)).forEach((c, i) => this.put(x + i, y, c, style));
  }

  box(x0, y0, x1, y1, style) {
    if (x1 - x0 < 1 || y1 - y0 < 1) {
      for (let y = y0; y <= y1; y++) for (let x = x0; x <= x1; x++) this.put(x, y, "█", style);
      return;
    }
    for (let y = y0; y <= y1; y++) for (let x = x0; x <= x1; x++) this.put(x, y, " ");
    for (let x = x0 + 1; x < x1; x++) {
      this.put(x, y0, "─", style);
      this.put(x, y1, "─", style);
    }
    for (let y = y0 + 1; y < y1; y++) {
      this.put(x0, y, "│", style);
      this.put(x1, y, "│", style);
    }
    this.put(x0, y0, "╭", style);
    this.put(x1, y0, "╮", style);
    this.put(x0, y1, "╰", style);
    this.put(x1, y1, "╯", style);
  }

  lines() {
    return this.cells.map((row) => {
      let out = "";
      let cur = null;
      for (const [ch, st] of row) {
        if (st !== cur) {
          out += RESET + st;
          cur = st;
        }
        out += ch;
      }
      return out + RESET;
    });
  }
}

function monitorWorkspaces(snap, monitor) {
  const names = new Set(snap.windows.filter((w) => w.monitor === monitor.description && !w.workspace.startsWith("special")).map((w) => w.workspace));
  names.add(monitor.activeWorkspace);
  return [...names].sort(wsSort);
}

function drawWindow(canvas, w, x0, y0, x1, y1) {
  const d = describe(w);
  const color = sgr(30 + d.color);
  canvas.box(x0, y0, x1, y1, color);
  const inner = x1 - x0 - 1;
  if (inner < 1 || y1 - y0 < 2) return;
  const midY = y0 + Math.max(1, Math.floor((y1 - y0) / 2) - (d.detail && y1 - y0 >= 4 ? 1 : 0));
  const center = (s) => x0 + 1 + Math.max(0, Math.floor((inner - [...s].length) / 2));
  canvas.text(center(d.name), midY, d.name, sgr(1, 30 + d.color), inner);
  if (d.detail && y1 - y0 >= 4) {
    const detail = [...d.detail].length > inner ? `${[...d.detail].slice(0, inner - 1).join("")}…` : d.detail;
    canvas.text(center(detail), midY + 1, detail, DIM, inner);
  }
}

function renderMap(snap, geo, page, maxW, maxH) {
  const mons = snap.monitors.map((m) => ({ ...m, ...geo[m.description] })).filter((m) => m.width);
  if (!mons.length) return null;
  const bx = Math.min(...mons.map((m) => m.x));
  const by = Math.min(...mons.map((m) => m.y));
  const bw = Math.max(...mons.map((m) => m.x + m.width)) - bx;
  const bh = Math.max(...mons.map((m) => m.y + m.height)) - by;
  const s = Math.min(maxW / bw, (maxH * CELL_ASPECT) / bh);
  const sv = s / CELL_ASPECT;
  const canvas = new Canvas(Math.ceil(bw * s), Math.ceil(bh * sv));

  for (const m of mons) {
    const x0 = Math.round((m.x - bx) * s);
    const x1 = Math.round((m.x + m.width - bx) * s) - 1;
    const y0 = Math.round((m.y - by) * sv);
    const y1 = Math.round((m.y + m.height - by) * sv) - 1;
    const list = monitorWorkspaces(snap, m);
    const base = list.indexOf(m.activeWorkspace);
    const ws = list[(((base + page) % list.length) + list.length) % list.length];
    canvas.box(x0, y0, x1, y1, DIM);

    let lx = x0 + 2;
    for (const name of list) {
      const label = ` ${name} `;
      canvas.text(lx, y0, label, name === ws ? sgr(1, 7) : DIM, x1 - lx);
      lx += label.length;
    }

    const ix = x0 + 1;
    const iy = y0 + 1;
    const iw = x1 - x0 - 1;
    const ih = y1 - y0 - 1;
    const windows = snap.windows.filter((w) => w.workspace === ws && w.monitor === m.description);
    windows.sort((a, b) => a.floating - b.floating);
    if (!windows.length) {
      canvas.text(ix + Math.floor((iw - 5) / 2), iy + Math.floor(ih / 2), "empty", DIM);
      continue;
    }
    for (const w of windows) {
      const fx0 = (w.at[0] - m.x) / m.width;
      const fx1 = (w.at[0] + w.size[0] - m.x) / m.width;
      const fy0 = (w.at[1] - m.y) / m.height;
      const fy1 = (w.at[1] + w.size[1] - m.y) / m.height;
      const cx0 = Math.max(ix, ix + Math.round(fx0 * iw));
      const cx1 = Math.min(ix + iw - 1, ix + Math.round(fx1 * iw) - 1);
      const cy0 = Math.max(iy, iy + Math.round(fy0 * ih));
      const cy1 = Math.min(iy + ih - 1, iy + Math.round(fy1 * ih) - 1);
      drawWindow(canvas, w, cx0, cy0, cx1, cy1);
    }
  }
  return canvas;
}

function workspaceList(snap, width) {
  const groups = new Map();
  for (const w of snap.windows) {
    if (!groups.has(w.workspace)) groups.set(w.workspace, []);
    groups.get(w.workspace).push(w);
  }
  return [...groups.keys()].sort(wsSort).map((ws) => {
    let line = `${sgr(7, 1)} ${ws.replace(/^special:/, "★")} ${RESET}  `;
    let used = visible(line);
    for (const w of groups.get(ws)) {
      const d = describe(w);
      const plain = `● ${d.name}${d.detail ? ` ${d.detail}` : ""}   `;
      if (used + plain.length > width) {
        line += `${DIM}…${RESET}`;
        break;
      }
      line += `${sgr(30 + d.color)}●${RESET} ${BOLD}${d.name}${RESET}${d.detail ? ` ${DIM}${d.detail}${RESET}` : ""}   `;
      used += plain.length;
    }
    return line;
  });
}

function ago(iso) {
  const min = Math.round((Date.now() - Date.parse(iso)) / 60000);
  if (min < 1) return "just now";
  if (min < 60) return `${min} min ago`;
  const h = Math.round(min / 60);
  if (h < 48) return `${h} h ago`;
  return `${Math.round(h / 24)} days ago`;
}

export function runPrompt({ snap, savedAt, geo, fallback, choiceFile }) {
  const out = process.stdout;
  const stdin = process.stdin;
  let page = 0;

  const key = (k, label) => `${sgr(1, 7, 34)} ${k} ${RESET} ${label}`;

  function draw() {
    const W = out.columns || 120;
    const H = out.rows || 40;
    const contentW = Math.min(W - 4, 180);
    const workspaces = new Set(snap.windows.map((w) => w.workspace)).size;

    const header = [
      `${BOLD}Restore previous session?${RESET}`,
      `${DIM}Saved ${ago(savedAt)} · ${snap.windows.length} windows · ${workspaces} workspaces${RESET}`,
    ];
    const list = workspaceList(snap, contentW);
    const footer = [
      [key("⏎", "Restore"), fallback ? key("w", "Work layout") : null, key("esc", "Start fresh"), key("tab", "Cycle workspaces")]
        .filter(Boolean).join("     "),
    ];
    const mapH = H - header.length - list.length - footer.length - 7;
    const map = mapH >= 6 ? renderMap(snap, geo, page, contentW, mapH) : null;

    const lines = ["", ...header, ""];
    if (map) lines.push(...map.lines(), "");
    lines.push(...list, "", ...footer);

    const top = Math.max(0, Math.floor((H - lines.length) / 2));
    const body = lines.map((l) => " ".repeat(Math.max(0, Math.floor((W - visible(l)) / 2))) + l);
    out.write(`\x1b[H\x1b[2J${"\n".repeat(top)}${body.join("\n")}`);
  }

  function finish(choice) {
    fs.writeFileSync(choiceFile, choice);
    out.write("\x1b[?25h\x1b[?1049l");
    process.exit(0);
  }

  out.write("\x1b[?1049h\x1b[?25l");
  stdin.setRawMode(true);
  stdin.setEncoding("utf8");
  stdin.on("data", (k) => {
    if (k === "\r" || k === "r" || k === "y") finish("restore");
    else if (k === "w" && fallback) finish("fallback");
    else if (k === "\x1b" || k === "n" || k === "q" || k === "\x03") finish("none");
    else if (k === "\t" || k === "\x1b[C" || k === "l") { page++; draw(); }
    else if (k === "\x1b[Z" || k === "\x1b[D" || k === "h") { page--; draw(); }
  });
  out.on("resize", draw);
  draw();
}
