#!/usr/bin/env node
// Claude Code status line.
//   row 1: project | model | effort | activity | tokens | path | branch
//   row 2: trail's own status line, in repos that use trail
//
// Colours are only the terminal's own 16 ANSI slots, so any theme works. The
// project label uses reverse video: its text is the terminal background colour,
// which stays readable on light and dark themes alike.
const fs = require("fs");
const os = require("os");
const path = require("path");
const { execFileSync } = require("child_process");
const { createHash } = require("crypto");

const C = { red: 31, green: 32, yellow: 33, blue: 34, magenta: 35, cyan: 36 };
const RESET = "\x1b[0m";
const TAIL_BYTES = 512 * 1024;
const TRAIL_CACHE_MS = 10_000;

const paint = (code, text) => `\x1b[${code}m${text}${RESET}`;
const SEP = "  │  ";
const TIGHT_SEP = " │ ";
const textWidth = (parts, sep) => parts.reduce((sum, p) => sum + [...p.text].length + sep.length, -sep.length);
const join = (parts, sep) => parts.map((p) => paint(p.style, p.text)).join(paint(90, sep));

const clip = (s, max) => {
  const chars = [...s];
  return chars.length > max ? chars.slice(0, max - 1).join("") + "…" : s;
};

const compact = (n) => {
  if (n >= 999_500) return `${(n / 1e6).toFixed(1).replace(/\.0$/, "")}M`;
  return n >= 1000 ? `${Math.round(n / 1000)}k` : String(Math.round(n));
};

// --- activity: read from the end of the session transcript -------------------

function tailEntries(file) {
  let fd;
  try {
    fd = fs.openSync(file, "r");
    const { size } = fs.fstatSync(fd);
    const start = Math.max(0, size - TAIL_BYTES);
    const buf = Buffer.alloc(size - start);
    fs.readSync(fd, buf, 0, buf.length, start);
    // A cut-off first line, or a half-written last one, just fails to parse.
    return buf.toString("utf8").split("\n").flatMap((line) => {
      try { return [JSON.parse(line)]; } catch { return []; }
    });
  } catch {
    return [];
  } finally {
    if (fd !== undefined) fs.closeSync(fd);
  }
}

function toolActivity(name, input) {
  if (name === "Bash") {
    const cmd = String((input && input.command) || "");
    if (/\bgit\b[^|;&]*\s(commit|push|merge|tag)\b|\bgh\s+(pr|release)\b|\bglab\s+mr\b/.test(cmd)) return ["shipping", C.magenta];
    if (/\b(test|tests|vitest|jest|pytest|playwright)\b/.test(cmd)) return ["testing", C.yellow];
    return ["running", C.yellow];
  }
  if (/^(Edit|Write|MultiEdit|NotebookEdit)$/.test(name)) return ["editing", C.yellow];
  if (/^(Read|Grep|Glob|LSP|ToolSearch)$/.test(name)) return ["reading", C.cyan];
  if (/^Web/.test(name)) return ["searching", C.cyan];
  if (/^(Agent|Task)$/.test(name)) return ["delegating", C.magenta];
  if (/^(AskUserQuestion|ExitPlanMode)$/.test(name)) return ["waiting", C.red];
  if (/^(EnterPlanMode|TodoWrite)$/.test(name)) return ["planning", C.blue];
  return ["working", C.yellow];
}

function activity(file) {
  const ready = ["ready", C.green];
  const entries = tailEntries(file);
  const mode = entries.findLast((e) => e.permissionMode);
  const thinking = mode && mode.permissionMode === "plan" ? ["planning", C.blue] : ["thinking", C.yellow];

  for (const e of entries.reverse()) {
    if (e.isSidechain || e.isMeta) continue;
    if (e.type === "system" && e.subtype === "turn_duration") return ready;
    if (e.type !== "user" && e.type !== "assistant") continue;

    const content = e.message && e.message.content;
    const blocks = Array.isArray(content) ? content : [{ type: "text", text: String(content || "") }];
    const last = blocks[blocks.length - 1] || {};

    if (e.type === "user") {
      const text = last.text || "";
      if (/^\s*<(command-|local-command|bash-)/.test(text)) continue; // slash and ! commands
      return text.startsWith("[Request interrupted") ? ready : thinking;
    }
    if (last.type === "tool_use") return toolActivity(last.name, last.input);
    if (last.type === "text") return /^(end_turn|stop_sequence|max_tokens)$/.test(e.message.stop_reason) ? ready : ["writing", C.yellow];
    return thinking;
  }
  return ready;
}

// --- row 1 -------------------------------------------------------------------

function tokens(data) {
  const w = data.context_window || {};
  const size = w.context_window_size || 0;
  const pct = typeof w.used_percentage === "number" ? w.used_percentage : 0;
  const used = w.total_input_tokens || (size * pct) / 100;
  const left = Math.max(0, size - used);
  const five = data.rate_limits && data.rate_limits.five_hour;
  return {
    pct,
    color: pct >= 80 ? C.red : C.yellow,
    short: `ctx ${Math.round(pct)}%`,
    mid: `ctx ${Math.round(pct)}%` + (size ? ` · ${compact(left)} left` : ""),
    full: `ctx ${Math.round(pct)}%` + (size ? ` · ${compact(left)} left / ${compact(used)} used` : ""),
    limit: five && typeof five.used_percentage === "number" ? ` · 5h ${Math.round(100 - five.used_percentage)}% left` : "",
  };
}

function branch(dir) {
  const git = (...args) => {
    try {
      return execFileSync("git", ["-C", dir, ...args], { encoding: "utf8", timeout: 1000, stdio: ["ignore", "pipe", "ignore"] }).trim();
    } catch { return ""; }
  };
  return git("branch", "--show-current") || git("rev-parse", "--short", "HEAD");
}

function shortPath(dir, keep) {
  const home = os.homedir();
  const p = dir === home || dir.startsWith(home + "/") ? "~" + dir.slice(home.length) : dir;
  const parts = p.split("/");
  return keep && parts.length > keep + 1 ? "…/" + parts.slice(-keep).join("/") : p;
}

// A random colour per session, steady across refreshes. Red is left for warnings.
function labelColor(sessionId) {
  const colors = [C.green, C.yellow, C.blue, C.magenta, C.cyan];
  const hash = createHash("sha1").update(String(sessionId || "")).digest();
  return colors[hash.readUInt32BE(0) % colors.length];
}

function row1(data, width) {
  const ws = data.workspace || {};
  const cwd = ws.current_dir || data.cwd || process.cwd();
  const project = path.basename(ws.project_dir || cwd) || "/";
  const model = ((data.model && (data.model.display_name || data.model.id)) || "Claude").replace(/\s*\(.*\)$/, "");
  const effort = data.effort && data.effort.level;
  const [doing, doingColor] = activity(data.transcript_path);
  const t = tokens(data);
  const br = branch(cwd);

  const build = (o) => [
    { style: `1;7;${labelColor(data.session_id)}`, text: ` ✦ ${clip(project.toUpperCase(), o.name)} ` },
    { style: C.magenta, text: model },
    effort && { style: C.magenta, text: effort },
    { style: doingColor, text: doing },
    { style: t.color, text: t[o.ctx || "full"] + (o.limit ? t.limit : "") },
    !o.noPath && { style: C.magenta, text: clip(shortPath(cwd, o.keep), o.path) },
    br && !o.noBranch && { style: C.cyan, text: clip(br, o.branch) },
  ].filter(Boolean);

  // Roomiest first; use the first that fits.
  const layouts = [
    { sep: SEP, name: 30, limit: true, path: 60, branch: 40 },
    { sep: SEP, name: 30, limit: true, path: 40, keep: 2, branch: 30 },
    { sep: SEP, name: 24, path: 30, keep: 2, branch: 24 },
    { sep: TIGHT_SEP, name: 20, path: 24, keep: 1, branch: 20 },
    { sep: TIGHT_SEP, name: 20, ctx: "mid", path: 24, keep: 1, branch: 20 },
    { sep: TIGHT_SEP, name: 16, ctx: "short", path: 20, keep: 1, branch: 16 },
    { sep: TIGHT_SEP, name: 16, ctx: "short", noPath: true, branch: 14 },
    { sep: TIGHT_SEP, name: 12, ctx: "short", noPath: true, noBranch: true },
  ];
  let parts;
  let sep;
  for (const layout of layouts) {
    sep = layout.sep;
    parts = build(layout);
    if (textWidth(parts, sep) <= width) break;
  }
  return join(parts, sep);
}

// --- row 2 -------------------------------------------------------------------

// Trail paints with fixed RGB; move each colour to the nearest terminal slot.
const TRAIL_COLORS = { "38;5;244": 90, "38;5;251": 39, "38;2;84;111;255": C.blue, "38;2;224;165;68": C.yellow };
const TRAIL_SEP = "\x1b[38;5;244m · \x1b[0m";
const TRAIL_MARK = "\x1b[38;5;244m◤ \x1b[0m";

function trailRow(raw, projectDir) {
  // Always the copy in the home folder: a cloned repo could ship its own.
  const shim = path.join(os.homedir(), ".trail", "statusline.cjs");
  if (projectDir === os.homedir() || !fs.existsSync(path.join(projectDir, ".trail")) || !fs.existsSync(shim)) return "";
  const out = execFileSync(process.execPath, [shim], {
    input: raw,
    encoding: "utf8",
    timeout: 3000,
    stdio: ["pipe", "pipe", "ignore"],
    env: { ...process.env, CLAUDE_PROJECT_DIR: projectDir },
  });
  // Row 1 names the project already. Only an exact match goes, so a change in
  // trail's format can't hide some other item.
  const named = `${TRAIL_MARK}\x1b[38;5;251m${path.basename(projectDir)}\x1b[0m${TRAIL_SEP}`;
  const rest = out.startsWith(named) ? TRAIL_MARK + out.slice(named.length) : out;
  return " " + rest
    .split("\n")
    .flatMap((line) => line.split(TRAIL_SEP))
    .filter((part) => part.trim() && !/ctx \d+%/.test(part)) // row 1 has the context already
    .join(paint(90, SEP))
    .replace(/\x1b\[(38;[\d;]+)m/g, (_, code) => `\x1b[${TRAIL_COLORS[code] || 39}m`);
}

function cachedTrailRow(raw, data) {
  const projectDir = (data.workspace && data.workspace.project_dir) || data.cwd || process.cwd();
  const dir = path.join(os.homedir(), ".cache", "claude-statusline");
  const file = path.join(dir, `${String(data.session_id || "default").replace(/[^\w-]/g, "")}.txt`);
  try {
    if (Date.now() - fs.statSync(file).mtimeMs < TRAIL_CACHE_MS) return fs.readFileSync(file, "utf8");
  } catch { /* no cache yet */ }
  let row = "";
  try { row = trailRow(raw, projectDir); } catch { /* row 1 still shows without trail */ }
  try {
    fs.mkdirSync(dir, { recursive: true });
    fs.writeFileSync(file, row);
  } catch { /* uncached is only slower */ }
  return row;
}

function clipAnsi(s, max) {
  let seen = 0;
  let out = "";
  for (const token of s.match(/\x1b\[[\d;]*m|[^\x1b]/gu) || []) {
    if (token[0] === "\x1b") { out += token; continue; }
    if (++seen >= max) return out + "…" + RESET;
    out += token;
  }
  return out;
}

const raw = fs.readFileSync(0, "utf8");
let data = {};
try { data = JSON.parse(raw); } catch { /* show what we can */ }
const width = (Number(process.env.COLUMNS) || 120) - 4; // Claude Code pads both sides
const trail = cachedTrailRow(raw, data);
process.stdout.write([row1(data, width), trail && clipAnsi(trail, width)].filter(Boolean).join("\n") + "\n");
