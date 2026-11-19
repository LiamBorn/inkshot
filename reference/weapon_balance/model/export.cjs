// node model/export.cjs [plan|today] -> prints BalanceConfig.lua for those values
const fs = require("fs"), path = require("path");
const S = require("./sheet.cjs");
const current = JSON.parse(fs.readFileSync(path.join(__dirname, "..", "audit", "current.json"), "utf8"));
const which = process.argv[2] || "plan";
const vals = S.values(which === "today" ? "Current" : "Recommended", current);
if (process.argv[3] === "paths") process.stdout.write(S.pathsLua(current));
else process.stdout.write(S.toLua(current, vals, { source: which === "today" ? "Today" : "Plan", stamp: "2026-11-03" }));
