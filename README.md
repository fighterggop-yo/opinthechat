# OPINTHECHAT — Blox Fruits client tools

Modular Blox Fruits client: Auto Farm Level (with automatic Sea 2 unlock), Fast Attack,
Shop purchases, Zioles Fruit Gacha, plus Auto Stat, Auto Haki and Walk on Water in Misc.
The window, colours, log tag, settings file and download URL all come from **one file**:
[`src/Brand.lua`](src/Brand.lua).

## Rename it (3 edits)

1. `src/Brand.lua` — set `Name`, `Short` (minimised bubble), `Tag`, `GuiName`,
   `SettingsFile`, `EnvPrefix`, and `Repo`.
2. `main.lua` — replace `amanrai011/opin-the-chat` in `REPO`
   (the loader uses it to fetch `Brand.lua` itself, before Brand is known).
3. `logger.lua` — optional: `BRAND_NAME` and `ENV_KEY` at the top.

Nothing else hardcodes the name. Bump `Build` after a change so executors do not serve
a cached module.

## Host it

Already configured for `amanrai011/opin-the-chat` (branch `main`).

1. Upload `main.lua`, `logger.lua` and the module files to the repo named
   `opin-the-chat` under `amanrai011`.
2. Layout is flexible: the loader looks for the modules in `src/` first, then in the
   repo root, and tries both `Brand.Repo` and the compiled-in default. A flat upload
   (all 17 module files next to `main.lua`) works.
3. Nothing to edit — `Brand.Repo` and `REPO` in `main.lua` already point there.
4. Launch:

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/amanrai011/opin-the-chat/main/main.lua"))()
```

The loader tags every module request with `Build`, so an executor HTTP cache will not
serve a stale module after you change something.

## Window

Two-panel layout, themed from one place:

- **Sidebar** — brand logo and name, six icon nav rows (Farm, Attack, Misc, Shop, Fruit,
  Settings), and a profile card pinned to the bottom showing your Roblox display name,
  `@username` and status dot.
- **Content** — a header with the page icon, page title, a search box, and a minimise
  button, above card-based pages on a near-black surface.
- Search filters the visible cards on the current page by their label text; clearing it
  restores them.
- Draggable by the header, resizable from the bottom-right grip, and minimise collapses to
  a 52 px bubble that can still be dragged. A plain click on the bubble restores the window.
- The window shrinks to fit smaller screens on first load instead of overflowing.
- Palette lives in the `Colors` table in [`src/UI.lua`](src/UI.lua); feature modules read it
  through `Context.UI.Colors`, so changing those values re-themes the whole hub. Nav icons
  are drawn from primitives, so they never depend on which glyphs a font supports.

## Features

- **Farm** — picks the highest eligible regular quest from live `ReplicatedStorage.Quests`
  data, skips boss quests, travels with a velocity-based controller, hovers at a stable
  altitude, and can pull the quest mobs to you (Bring, default 200 studs). At level 700+
  in Sea 1 it runs the Dressrosa unlock sequence.
- **Attack** — grouped hit requests on the nearest living NPCs, 0.12–0.14 s interval,
  55–60 stud range, optional LOCK to freeze the active target set.
- **Misc** — Auto Stat (batch size plus three priority stats), Auto Armament Haki, and a
  client-side Walk on Water platform that is disabled during Auto Farm.
- **Shop** — collapsed Haki group (Geppo / Buso / Soru) that sends the observed purchase calls.
- **Fruit** — one-shot and two-hourly Zioles Gacha rolls with a cooldown-aware status line.
- **Settings** — farm weapon category and Bring distance.

Saved preferences live in `OPINTHECHAT_Settings.json`. On first run the client also reads
`MyBloxFruitScript_Settings.json` once and rewrites it under the new name, so existing
values carry over.

The executor needs `readfile` / `writefile` for persistence, plus `game:HttpGet` and
`loadstring` for module loading. Fast Attack, Auto Farm and Auto Random Fruit start OFF;
Bring and Auto Haki default ON.

## Remote Inspector

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/amanrai011/opin-the-chat/main/logger.lua"))()
```

Records `FireServer` / `InvokeServer` calls with return values, grouped by remote, with
search, pause, copy-all, filtering and a SEND ON/OFF pass-through switch. It needs
`hookmetamethod`, `getnamecallmethod` and `newcclosure`.

## Notes

- Client-side script; the game server stays authoritative for rewards, purchases and travel.
- Executors without `queue_on_teleport` need auto-execute or a manual reload after teleport.
- Use at your own risk and follow Roblox and game rules.
