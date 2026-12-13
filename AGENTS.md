# AGENTS.md

Instructions for AI coding agents working in this repository. Humans: see [CONTRIBUTING.md](CONTRIBUTING.md).

## What this is

KOReader plugins (Lua 5.1 / LuaJIT) for e-ink readers:

- `kapps.koplugin`: the **Apps** launcher (grid, search, filters, pin, details, delete, language setting).
- `kapphoy.koplugin`, `kappprensa.koplugin`, `kappreposo.koplugin`: apps shown in the grid.

Reference device: Kindle 8th gen, 600×800, 16 grays, 512 MB RAM, KOReader 2026.07, often with the SimpleUI plugin. Code must also work without SimpleUI.

## Golden rules

1. Change only what the task needs. No refactors of unrelated code, no new dependencies.
2. Every user-visible string goes through `_()` and exists in English and Spanish (see *Translations*).
3. Never break another app: unique module names, no globals, no edits to other plugin folders unless asked.
4. Write only inside `koreader/` (settings, your data folder) and `documents/`. Never root, never system files.
5. Network only when the user asks or has turned on an automatic feature. No tracking or analytics.
6. Do not claim something was tested on a device unless it was. Say what was checked and how.

## App layout

```
k<appname>.koplugin/
  _meta.lua          -- metadata (below)
  main.lua           -- the plugin
  k<appname>_en.lua  -- English strings
  icon.svg           -- 24×24 grid icon
  k<appname>_*.lua   -- optional extra modules, always prefixed
```

`_meta.lua`:

```lua
return {
    fullname = "Nombre",                    -- Spanish name
    description = [[Descripción en español.]],
    kapp = true,
    kapp_order = 40,                        -- grid order, lower first
    kapp_version = "1.0",
    kapp_author = "github-user",
    kapp_icon = "icon.svg",
    kapp_name_en = "Name",
    kapp_description_en = [[English description.]],
}
```

Never add a `name` key to `_meta.lua`: it breaks KOReader's plugin loader.

`main.lua` returns a `WidgetContainer:extend{ name = "k<appname>", is_doc_only = false }` and implements `onKAppLaunch()`, which shows the app's screen and returns `true`.

## Translations (English and Spanish)

Source strings are written in Spanish. English lives in `k<appname>_en.lua`, a table keyed by the exact Spanish string:

```lua
-- English translations. Keys are the Spanish source strings.
return {
    ["Hoy"] = "Today",
    ["%d página"] = "%d page",
    ["%d páginas"] = "%d pages",
}
```

Put this helper at the top of `main.lua` (and of any other module with visible text), after the requires:

```lua
local EN = require("k<appname>_en")
local function isSpanish()
    local pref = G_reader_settings:readSetting("kapps_language") or "auto"
    if pref == "es" or pref == "en" then return pref == "es" end
    local lang = G_reader_settings:readSetting("language") or "en"
    return lang:sub(1, 2) == "es"
end
-- Translate a Spanish source string; unknown strings are returned as they are.
local function _(s)
    if isSpanish() then return s end
    return EN[s] or s
end
```

Rules:

- `kapps_language` is shared by every app (`"auto"`, `"es"`, `"en"`); the launcher's settings change it. Look the language up every time (as above) so a change applies without restart.
- Sentences with values use templates: `string.format(_("Hoy: %s"), value)`, never `_("Hoy: ") .. value`.
- Plurals: two keys, pick by count.
- Dates: keep Spanish and English arrays of day and month names and choose with `isSpanish()`. Spanish "domingo, 13 de diciembre", English "Sunday, 13 December".
- Tables built at load time (mode lists, categories) keep Spanish values; translate where they are displayed: `_(mode.title)`.
- Do not translate: `logger` messages, setting keys, file and folder names, publication or brand names, URLs, data from feeds.
- **Never name a variable `_`.** Loops use `for _k, v in ipairs(t)`: a loop variable called `_` hides the translator and crashes with "attempt to call local '_'".
- Every key passed to `_()` must exist in the `_en.lua` file. Check it before finishing (a small script comparing `_("...")` literals with the table keys is enough).
- English copy: short, sentence case, same tone as the Spanish. Spanish copy: tú, sentence case, verb + object for buttons ("Descargar", "Ver a pantalla completa").

## Screens

- A screen is an `InputContainer:extend{ name = "k<appname>_screen", covers_fullscreen = true }` with a `FrameContainer` body that is rebuilt by `refresh()`: `self.body[1] = self:build(); UIManager:setDirty(self, "ui")`.
- Inside SimpleUI, register the screen so the top and bottom bars stay visible:
  ```lua
  local ok, UI = pcall(require, "infra/sui_core")
  if ok and UI.BarInjection and UI.BarInjection.register then
      UI.BarInjection.register{ id = "k<appname>", widget_name = SCREEN_NAME,
          active_action_id = "kapps_open", is_pageable = false }
      self.with_bars = true
  end
  ```
  Then size the content with `UI.getContentHeight()` instead of the screen height.
- Visual language shared by the apps: white background, 16 px side margins (`Screen:scaleBySize(16)`), title 28 bold, gray subtitle 15, small uppercase gray section labels (13 bold), cards with a thin gray border and `Size.radius.window`, the selected card with a thick black border, buttons with `Size.radius.button`. Black and grays only. Always use `Screen:scaleBySize()` for sizes.
- Pagination with `‹ n / m ›` at the bottom plus swipe east/west, never scrolling lists of unknown length.
- Every screen needs a way back: bottom bar with SimpleUI, otherwise a close icon or "‹ Volver".

## Pitfalls (all seen in this repo)

- Do not append children to a `VerticalGroup`/`HorizontalGroup` after calling `getSize()` on it: it caches its size. Build a new group instead.
- Do not pass `title_bar_fm_style = false` to `Menu`/`TitleBar`: KOReader crashes. SimpleUI also moves `Menu` back arrows to the right; for a custom header use your own widgets.
- SVG icons: `ImageWidget{ file = ..., is_icon = true, alpha = true }`, and set `fill`/`stroke` explicitly on every element, otherwise they render as black squares.
- Night mode: KOReader inverts the screen and re-inverts images in `ImageWidget`. Photos in HTML or generated buffers can show in negative; offer a setting to turn night mode off while reading (`UIManager:broadcastEvent(Event:new("SetNightMode", false))`) and restore it on close.
- Images: decode with `RenderImage:renderImageData(data, #data, false)`, scale with `RenderImage:scaleBlitBuffer`, and `free()` every buffer you create. JPEG encoding needs RGB24 and `ffi.cast("const char *", bb.data)`.
- Long work (downloads, builds) must not block the UI: run it in a forked subprocess (see Kiosco) or show a message first and use `UIManager:forceRePaint()`.
- KOReader overwrites `settings.reader.lua` on exit: change settings through `G_reader_settings`, never by editing the file while KOReader runs.

## Checking your work

1. Syntax: `luajit -bl file.lua > /dev/null` for every changed file (on the device: `cd koreader && LD_LIBRARY_PATH=libs ./luajit -bl ...`), or a Lua 5.1 parser.
2. Translation keys: every `_("...")` literal has an entry in the `_en.lua` file.
3. On a device or the KOReader emulator: copy the folder to `koreader/plugins/`, restart, open the app from **Apps** in English and Spanish, in night mode, and check `koreader/crash.log` for new errors.

## Git

- Commit messages in English, imperative ("Add Weather app", "Fix Kiosco paging").
- One app or one fix per pull request. Update `README.md` and `README.es.md` when adding an app (the table of apps).
- Never commit personal data: IPs, device serials, local paths, e-mail addresses, keys.
