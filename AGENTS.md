# Project notes

freecode reads this file before every change. Add anything it should always remember about this project.

## Rebrand (OPINTHECHAT)
- `src/Brand.lua` is the single source of truth: Name, Short, Tag, GuiName, SettingsFile, EnvPrefix, Repo, Build.
- `main.lua` has `REPO`/`BRANCH` with the same repo path (needed before Brand is fetched) — change both `REPO` and `Brand.Repo` together.
- UI shell is `src/UI.lua`: sidebar + header + card pages (mirrors the reference hub). `Colors` themes all feature modules via `Context.UI.Colors`. Keep the exported API keys (`ScreenGui`, `Main`, pages, `Colors`, `Create`, `AddCorner`, `AddStroke`, `KeepConnection`, `SetActiveSlider`) intact.
- Nav icons are drawn from Frames in `DrawIcon`, not emoji, so they render on any font. Pages are ScrollingFrames with UIPadding; modules position cards absolutely inside them, so do not add a UIListLayout to a page.
- Old brand strings intentionally remain only as `LegacySettingsFile` for one-time settings migration.
- Lua files use the Luau `continue` statement, so a Lua 5.1 parser only validates when that keyword is stripped.

## Verification harness
- `~/.cache/luacheck` (outside the project) holds luaparse checks: `check.js` (syntax), `contract.js` (every LoadModule name resolves + valid export), `scope.js` (unresolved identifiers), and `sim/` (fengari + stubbed Roblox API) which actually executes `UI.lua` and `Config.lua`.
- Run `node sim/run.js` and `node sim/config.js` after touching the UI shell or Config; both print OK on success.
- Feature modules (Farm, Attack, Fruit, SeaUnlock, Movement, Shop) differ from upstream only in log-tag strings, except SeaUnlock's queued-loader URL which is built from Brand fields.

## Current identity
- Brand: name `OPINTHECHAT`, badge `OP`, tag `[OPINTHECHAT]`, GuiName `OPINTHECHATUI`, settings `OPINTHECHAT_Settings.json`, EnvPrefix `OPINTHECHAT`.
- Hosted at `amanrai011/opin-the-chat` (note the hyphens), branch `main`, build `20261210-3`. `main.lua` `REPO` must match `Brand.Repo`; `MakeBases` derives the URLs from them.
- The live repo holds the modules FLAT at the root, not in `src/`. `LoadModule` probes `src/` then the root for both `Brand.Repo` and the compiled-in `REPO`, then reuses the base that answered, so either layout works.
- `~/.cache/luacheck/sim/loader.js` simulates HttpGet against a fake flat repo with a stale Brand.lua; expect ~18 requests, 1 failed probe, no errors.
- Repo state 2026-12-10: `amanrai011/opin-the-chat` served the files flat at the root, then
  began returning 404 for the repo AND the whole profile. Confirm the live URL with the user
  before assuming the loader paths are right.
