#!/usr/bin/env node
// Builds dist/OPINTHECHAT.lua: every module inlined into one pasteable script.
// No HTTP, no loadstring, no hosting required. Run: node tools/bundle.js

const fs = require("fs");
const path = require("path");

const ROOT = path.resolve(__dirname, "..");
const SRC = path.join(ROOT, "src");
const MAIN = path.join(ROOT, "main.lua");
const OUT = path.join(ROOT, "dist", "OPINTHECHAT.lua");

// Load order matters: Config creates the shared state the rest read.
const ORDER = [
  "Brand", "Config", "EnemyUtils", "UI", "WeaponUtils", "Movement",
  "QuestData", "Bring", "SeaUnlock", "FastAttack", "AutoStat", "Misc",
  "Settings", "Shop", "Fruit", "AutoFarm", "AutoHaki",
];

const main = fs.readFileSync(MAIN, "utf8");
const lines = main.split("\n");

// Reuse the service lookups from the top of main.lua, and everything from the
// point where the shared config is built.
const servicesEnd = lines.indexOf("local Env = (type(getgenv) == \"function\" and getgenv()) or _G");
const tailStart = lines.findIndex((l) => l.startsWith("local Shared = ConfigFactory(Env, Brand)"));
if (servicesEnd < 0 || tailStart < 0) {
  throw new Error("main.lua layout changed; update the markers in tools/bundle.js");
}

const services = lines.slice(0, servicesEnd).join("\n");
const tail = lines.slice(tailStart).join("\n");

const moduleBlocks = ORDER.map((name) => {
  const file = path.join(SRC, name + ".lua");
  const body = fs.readFileSync(file, "utf8").trimEnd();
  return [
    `-- ===== ${name}.lua =====`,
    `do`,
    `    local function chunk()`,
    body.split("\n").map((l) => (l ? "        " + l : l)).join("\n"),
    `    end`,
    `    Modules["${name}"] = chunk()`,
    `end`,
  ].join("\n");
});

const factories = [
  `local Brand = assert(Modules["Brand"], "Brand module missing")`,
  `Brand.Repo = REPO`,
  `Brand.Branch = BRANCH`,
  `local MODULE_BUILD = Brand.Build or "dev"`,
  "",
  ...ORDER.filter((n) => n !== "Brand").map((n) => `local ${n}Factory = Modules["${n}"]`),
].join("\n");
const buildLine = main.match(/local MODULE_BUILD = "([^"]+)"/);
const REPO = (main.match(/local REPO = "([^"]+)"/) || [])[1] || "";
const BRANCH = (main.match(/local BRANCH = "([^"]+)"/) || [])[1] || "main";

const bundle = `-- OPINTHECHAT | single-file build ${buildLine ? buildLine[1] : "dev"}
-- Self-contained: all 17 modules are inlined below, so this needs no repo,
-- no loadstring and no HTTP. Paste the whole file into your executor.
-- Hosted modules version: ${REPO || "unset"} (${BRANCH})

if getgenv and getgenv().OPINTHECHATBundleLoaded then
    warn("[OPINTHECHAT] Already running; rerun after the previous instance stops.")
end
if getgenv then
    getgenv().OPINTHECHATBundleLoaded = true
end

local Modules = {}
local REPO = "${REPO}"
local BRANCH = "${BRANCH}"

${services}

local Env = (type(getgenv) == "function" and getgenv()) or _G

${moduleBlocks.join("\n\n")}

${factories}

${tail}
`;

fs.mkdirSync(path.dirname(OUT), { recursive: true });
fs.writeFileSync(OUT, bundle);

const kb = (Buffer.byteLength(bundle) / 1024).toFixed(1);
console.log(`wrote ${path.relative(ROOT, OUT)} (${kb} KB, ${ORDER.length} modules inlined)`);
