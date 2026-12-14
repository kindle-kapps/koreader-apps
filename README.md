# KOReader Apps

**English** · [Español](README.es.md)

A small app system for [KOReader](https://github.com/koreader/koreader) on e-ink readers, plus the first apps built for it. Each app is a regular KOReader plugin: copy its folder in and it appears in the **Apps** grid.

Built and tested on a jailbroken Kindle (8th gen, 600×800) running KOReader 2026.07 with [SimpleUI](https://github.com/doctorhetfield-cmd/simpleui.koplugin). Every app is in English and Spanish: by default they follow KOReader's language, and you can pick one in **Apps** → settings → language.

| Plugin | What it does |
|---|---|
| `kapps.koplugin` | **Apps** launcher. A grid of every installed app, with search, filters (all, pinned, new), sorting, pin to top, and a detail sheet (version, author, install date, delete). Its **+** button opens **Add apps**, which installs and updates the apps of this repository. |
| `kapphoy.koplugin` | **Hoy** ("Today"). Time, battery, the book you are reading and how much you have read today. |
| `kappprensa.koplugin` | **Kiosco** ("Newsstand"). 16 Spanish newspapers and magazines. Read them online, or download today's edition as an EPUB with images to read offline. Your favorite downloads itself once a day when there is Wi-Fi. |
| `kappreposo.koplugin` | **Reposo** ("Sleep screen"). Choose what the screen shows when the reader sleeps: book cover, reading progress, an info page (time, current book, today's reading, battery, storage), an image from a URL, a random image from a folder, or nothing. |
| `kappcalc.koplugin` | **Calculadora** ("Calculator"). A simple calculator with big keys: +, −, ×, ÷, percent and sign change, with the usual operator precedence. After **=**, the next operator continues from the result. |
| `kappmines.koplugin` | **Buscaminas** ("Minesweeper"). Reveal safe squares, flag mines, and beat your best times. Choose a preset or build a custom board. |
| `kappdoom.koplugin` | **DOOM**. Play DOOM, DOOM II or Freedoom on the 8th-generation Kindle Basic with KOReader autostart. See the [engine setup](https://github.com/u0f/kindle-doom#install). |
| `kappbattery.koplugin` | **K-Battery**. Battery history, discharge rate and remaining time. |
| `kappwrapped.koplugin` | **K-Wrapped**. Year in reading with monthly charts, streaks, busiest day and top books. |
| `kappdesk.koplugin` | **K-Desk**. Live clock, weather on request, events, tasks and reading goal. |
| `kappstorage.koplugin` | **K-Storage**. Inspect space by format, large files and identical copies without deleting anything. |
| `kapptransfer.koplugin` | **K-Transfer**. Receive books via QR and a local browser on trusted Wi-Fi. |
| `kappbackup.koplugin` | **K-Backup**. Create dated local copies of saved progress, annotations, settings, statistics and KApps. |
| `kapptodo.koplugin` | **K-Todo**. Tasks, shopping and daily habits with filters and editing. |
| `kappcalendar.koplugin` | **K-Calendar**. Monthly calendar, local events and manual sync from documents/calendar.ics. |
| `kappquotes.koplugin` | **K-Quotes**. Browse saved highlights, search your notes and revisit a daily quote. |
| `kapprandom.koplugin` | **K-Random**. Pick a book by reading status, topic and estimated time remaining. |

The ten K- apps require **Apps 1.3** or later. Update the launcher first and restart KOReader. These apps look for books under `/mnt/us/documents` on Kindle.

- **K-Battery** keeps up to 240 samples, taken every half hour while active and on sleep and charging events. The estimate includes sleep and needs a drop of two points over at least half an hour.
- **K-Wrapped** and **K-Desk** use saved statistics. Annual counts include unfinished books. Tap the goal in K-Desk to change it. The clock updates while awake. Weather requests send the entered city to wttr.in only on demand. Tasks and events come from K-Todo and K-Calendar.
- **K-Storage** scans documents without deleting files. Duplicates compares SHA-256 hashes of nonempty files with matching sizes and can take time on large libraries.
- **K-Transfer** receives one book per upload, up to 128 MiB. Start receiving and scan the QR code on the same trusted Wi-Fi network. HTTP is unencrypted. The link expires after ten minutes, on close or on suspend. Existing files are never replaced.
- **K-Backup** creates dated folders under `koreader/backups` with saved reading metadata, general settings, top-level Lua settings, statistics and KApps plugins. Books and the SSH folder are excluded. Settings may contain private information. Copy the dated folder to a computer. To restore, close KOReader, keep a copy of the current data and copy selected files back to matching paths under `koreader` and `documents`. Folders ending in .partial are incomplete.
- **K-Calendar** rereads `documents/calendar.ics` on Sync ICS, replacing only imported events. Supports up to 2 MiB, start date, original time and summary, without recurrence expansion or time zone conversion.
- **K-Quotes** uses saved highlights in the current annotation format. **K-Random** searches title, author, keywords and path. Time filters assume two minutes per page and exclude books without a known page count.

## Install

### Option 1: with Kindle Manager (recommended)

[Kindle Manager](https://github.com/u0f/kindle-manager) is a Windows app for jailbroken Kindles with KOReader. It installs the store for you, with no folders to copy.

1. Download `Kindle-Manager-<version>.exe` from the [latest release](https://github.com/u0f/kindle-manager/releases/latest) and open it.
2. Connect the Kindle by USB, or over Wi-Fi with KOReader's SSH server on.
3. Go to **Tools → App store for KOReader** and click **Install**.
4. Restart KOReader (the app offers a button on Wi-Fi; on USB, eject the Kindle and restart KOReader on it).
5. Open **Apps** and tap **+** to install the apps you want (see below).

### Option 2: copy the folders by hand

1. Copy the `.koplugin` folders you want into `koreader/plugins/`. `kapps.koplugin` is needed to see the grid; every other app needs it.
2. Restart KOReader.
3. Open the grid from the tools menu → **Apps**.

With SimpleUI installed, the launcher also registers an **Apps** action: add it to the bottom bar in SimpleUI's settings and every app opens inside the interface, with the bar visible. Without SimpleUI the apps open full screen.

### Install more apps from the reader

Once the launcher is installed, tap **+** at the top of the **Apps** grid. It lists every app in this repository with its version and whether it is installed or has an update. Tap **Install** or **Update**, then restart KOReader. The launcher itself is listed first, so the store can update itself too. It needs Wi-Fi and only connects when you open that screen. Apps are downloaded from GitHub into a temporary folder, checked, and only then moved to `koreader/plugins/`.

To remove an app, long-press it in the grid → **Borrar** (delete), or delete its folder.

## Make your own app

An app is a KOReader plugin with a few extra keys in `_meta.lua`:

```lua
return {
    fullname = "My app",          -- name in the grid
    description = [[What it does.]],
    kapp = true,                  -- marks the plugin as an app
    kapp_order = 50,              -- lower comes first
    kapp_version = "1.0",
    kapp_author = "you",
    kapp_icon = "icon.svg",       -- inside the plugin folder (svg or png)
}
```

In `main.lua`, implement `onKAppLaunch()`; the launcher calls it when the app is tapped.

```lua
function MyApp:onKAppLaunch()
    UIManager:show(MyScreen:new{})
    return true
end
```

To list your app in the **+** store, regenerate `apps.json` with `python tools/build_index.py` (see [CONTRIBUTING](CONTRIBUTING.md)). Add `kapp_name_en` and `kapp_description_en` for the English name and description, and keep every visible string translated (see [CONTRIBUTING](CONTRIBUTING.md#translations)). Use `_meta.lua` keys only. A `name` key in `_meta.lua` breaks the plugin loader. To show the screen inside SimpleUI with its bars, register it with `require("infra/sui_core").BarInjection.register{ ... }` (see any app here).

## Contributing

Want to add an app or fix one? Fork the repository, work on a branch and open a pull request. The full steps, the rules apps must follow and how translations work are in [CONTRIBUTING.md](CONTRIBUTING.md).

## Notes

- **Kiosco** reads each site's public RSS feed and, when the feed only has a summary, the article page. Some sites block the article page; those editions keep the summary and say so. The news belongs to its publishers: this is a reader for personal use. Feeds change; if a source stops working, open an issue.
- **Night mode.** Kiosco can turn night mode off while you read news so photos are not shown in negative. Reposo keeps images in their real colors.
- The apps only touch KOReader's own settings and their files under `koreader/` and `documents/`. They need no root access.

## License

[MIT](LICENSE)
