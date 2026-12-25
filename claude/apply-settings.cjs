#!/usr/bin/env node
// Merge claude/settings.json into ~/.claude/settings.json (run by setup.sh).
// Only the top-level keys listed in this repo are set; everything else in the
// live file belongs to Claude Code and is kept.
const fs = require("fs");
const os = require("os");
const path = require("path");

const target = path.join(os.homedir(), ".claude", "settings.json");
const wanted = JSON.parse(fs.readFileSync(path.join(__dirname, "settings.json"), "utf8"));
const before = fs.existsSync(target) ? fs.readFileSync(target, "utf8") : "";

let current;
try {
  current = before.trim() ? JSON.parse(before) : {};
} catch (err) {
  console.error(`${target} is not valid JSON, left alone: ${err.message}`);
  process.exit(1);
}

const changed = Object.keys(wanted).filter((k) => JSON.stringify(current[k]) !== JSON.stringify(wanted[k]));
if (changed.length === 0) {
  console.log("Claude settings already up to date.");
} else {
  fs.mkdirSync(path.dirname(target), { recursive: true });
  if (before) fs.writeFileSync(`${target}.bak-dotfiles`, before, { mode: 0o600 });
  fs.writeFileSync(target, JSON.stringify({ ...current, ...wanted }, null, 2) + "\n");
  console.log(`Claude settings updated: ${changed.join(", ")}`);
}
