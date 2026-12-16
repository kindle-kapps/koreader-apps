# KOReader Apps

**English** · [Español](README.es.md)

A small app system for [KOReader](https://github.com/koreader/koreader) on e-ink readers, plus the first apps built for it. Each app is a regular KOReader plugin: copy its folder in and it appears in the **K-Apps** grid.

Built and tested on a jailbroken Kindle (8th gen, 600×800) running KOReader 2026.07 with [SimpleUI](https://github.com/doctorhetfield-cmd/simpleui.koplugin). Every app is in English and Spanish: by default they follow KOReader's language, and you can pick one in **K-Apps** → settings → language.

| Plugin | What it does |
|---|---|
| `kapps.koplugin` | **K-Apps**. App launcher: shows the plugins marked as apps (kapp = true in their _meta.lua) in a grid and installs more from the store. |
| `kappbackup.koplugin` | **K-Backup**. Create dated local copies of saved progress, annotations, settings, statistics and KApps. |
| `kappbattery.koplugin` | **K-System**. Battery history, memory, CPU, temperature, storage and processes. |
| `kappcalc.koplugin` | **K-Calculator**. Simple calculator with big keys: addition, subtraction, multiplication, division and percentages. |
| `kappcalendar.koplugin` | **K-Calendar**. Monthly calendar, local events and manual sync from documents/calendar.ics. |
| `kappclipboard.koplugin` | **K-Clipboard**. Edit and pin text snippets, exchange text with a PC and share by QR. |
| `kappdesk.koplugin` | **K-Desk**. Daily reading, book progress, clock, weather and agenda. |
| `kappdiagnostics.koplugin` | **K-Diagnostics**. Test screen shades, touch targets, battery and Wi-Fi with a local report. |
| `kappdoom.koplugin` | **K-DOOM**. Play DOOM or Freedoom on Kindle and return to KOReader when you quit. |
| `kappfonts.koplugin` | **K-Fonts**. Preview installed fonts, save favorites and apply a panel font. |
| `kapphoy.koplugin` | **K-Dashboard**. Live PC metrics, status and recent activity over SSH. |
| `kapplogs.koplugin` | **K-Logs**. Inspect, search and export recent KOReader log entries. |
| `kappmagic.koplugin` | **K-Magic**. Find cards and prices on Scryfall, manage decks and track life for 2–6 players. |
| `kappmines.koplugin` | **K-Minesweeper**. Reveal safe squares, flag mines, and beat your best times. |
| `kapppet.koplugin` | **K-Pet**. Raise a pixel companion by reading, unlock outfits and track daily progress. |
| `kappprensa.koplugin` | **K-Newsstand**. Newspapers and magazines: read them online or download them as a book to read offline. Your favorite downloads by itself every day when there is wifi. |
| `kappquotes.koplugin` | **K-Quotes**. Browse saved highlights, search your notes and revisit a daily quote. |
| `kapprandom.koplugin` | **K-Random**. Pick a book by reading status, topic and estimated time remaining. |
| `kappreposo.koplugin` | **K-Sleep**. Choose what the Kindle shows when the screen turns off: the book cover, your progress, Kindle information, an image from the internet or your own images. |
| `kappstorage.koplugin` | **K-Explorer**. Browse and copy documents in batches, compare duplicates and analyze storage. |
| `kappstudio.koplugin` | **K-Studio**. Style K-Apps with grid, icon, typography and contrast presets and share themes. |
| `kapptodo.koplugin` | **K-Todo**. Tasks, shopping and daily habits with filters and editing. |
| `kapptransfer.koplugin` | **K-Transfer**. Receive books via QR and a local browser on trusted Wi-Fi. |
| `kappwrapped.koplugin` | **K-Wrapped**. Year in reading with monthly charts, streaks, busiest day and top books. |
| `kappdiscover.koplugin` | **K-Discover**. Find titles, authors, genres and ISBNs on Open Library. Save a wishlist and read summaries when available. |
| `kappwiki.koplugin` | **K-Wiki**. Search English or Spanish Wikipedia and save plain-text articles for offline reading. |
| `kappremote.koplugin` | **K-Remote**. Control PC media, slides and windows with a customizable six-button pad. |
| `kappriftbound.koplugin` | **K-Riftbound**. Track a 1v1 duel, search Riftcodex, save favorites and build deck lists. |

In K-Riftbound, tap a name to rename a player. Each player taps their own left or right side to subtract or add a point. Tap a battlefield to claim or release it. Scoring is manual, including the winning point. Search by English card name. Saved cards retain their text offline. Images require Wi-Fi.

K-Discover and K-Wiki send searches to the selected service on demand. Open a summary before saving a book to keep the summary offline. K-Wiki keeps saved text in KOReader settings. Remove a saved copy to load a fresh version.

Update **K-Apps 1.4** first and restart KOReader. Stable plugin IDs retain pins and settings. K-System replaces K-Battery and K-Explorer replaces K-Storage. Today’s reading summary moves to K-Desk. The previous Today plugin now provides K-Dashboard for the PC. The document root on Kindle is `/mnt/us/documents`.

- **K-System** keeps up to 240 samples, taken every half hour while active and on sleep and charging events. The estimate includes sleep and needs a drop of two points over at least half an hour.
- **K-Wrapped** and **K-Desk** use saved statistics. Annual counts include unfinished books. Tap the goal in K-Desk to change it. The clock updates while awake. Weather requests send the entered city to wttr.in only on demand. Tasks and events come from K-Todo and K-Calendar.
- **K-Explorer** scans documents without deleting files. Duplicates compares SHA-256 hashes of nonempty files with matching sizes and can take time on large libraries.
- **K-Transfer** receives one book per upload, up to 128 MiB. Start receiving and scan the QR code on the same trusted Wi-Fi network. HTTP is unencrypted. The link expires after ten minutes, on close or on suspend. Existing files are never replaced.
- **K-Backup** creates dated folders under `koreader/backups` with saved reading metadata, general settings, top-level Lua settings, statistics and KApps plugins. Books and the SSH folder are excluded. Settings may contain private information. Copy the dated folder to a computer. To restore, close KOReader, keep a copy of the current data and copy selected files back to matching paths under `koreader` and `documents`. Folders ending in .partial are incomplete.
- **K-Calendar** rereads `documents/calendar.ics` on Sync ICS, replacing only imported events. Supports up to 2 MiB, start date, original time and summary, without recurrence expansion or time zone conversion.
- **K-Quotes** uses saved highlights in the current annotation format. **K-Random** searches title, author, keywords and path. Time filters assume two minutes per page and exclude books without a known page count.

## PC companion

In [Kindle Manager](https://github.com/kindle-kapps/kindle-manager) 0.5.0 or later, open **K-Apps → PC connection** to send stats, share a window, activate K-Remote or exchange text. On the reader, open **K-Dashboard → PC screen** to view the window. Click Stop in Manager to end sharing. The app catalog and launcher settings are in the same section.

### Windows

Run [tools/KApps-PC.ps1](tools/KApps-PC.ps1) from PowerShell with a Kindle already paired through OpenSSH. The ZIP puts the script in PC. Enable Wi-Fi and KOReader SSH, replace READER_IP with the reader address and run the desired command from the script folder. Use -Key and -Port to override the existing Kindle key and port.

```powershell
.\KApps-PC.ps1 -Mode Dashboard -Kindle READER_IP -Status "Build in progress"
.\KApps-PC.ps1 -Mode Send -Kindle READER_IP
.\KApps-PC.ps1 -Mode Receive -Kindle READER_IP
.\KApps-PC.ps1 -Mode Remote -Kindle READER_IP
```

### Linux

Run the examples from `tools/` in the repository (`cd tools`) or `PC/` in the extracted ZIP (`cd PC`).

Use [tools/kapps-pc.sh](tools/kapps-pc.sh) with Bash and OpenSSH, after pairing and verifying the host key. Enable Wi-Fi and KOReader SSH. Dashboard uses Python 3 for JSON. Install wl-clipboard and wtype on Wayland (requires virtual keyboard support), or xclip or xsel and xdotool on X11. Replace READER_IP with the reader address. Defaults are `--key ~/.ssh/kindle_ed25519` and `--port 2222`. Use `--once` for a single update or `--dry-run` to print shortcuts.

```bash
./kapps-pc.sh --mode dashboard --kindle READER_IP --status "Build in progress"
./kapps-pc.sh --mode send --kindle READER_IP
./kapps-pc.sh --mode receive --kindle READER_IP
./kapps-pc.sh --mode remote --kindle READER_IP
```

Remote runs until Ctrl+C. Keep the intended app in front. Slide controls send keys to the focused window. Use `-DryRun` to print actions without pressing keys. In **My pad → Edit**, select a tile, then choose its replacement from a profile. Only the fixed shortcuts in the script are supported.

Dashboard sends aggregate CPU, memory, disk, process count, uptime and optional text every 30 seconds until Ctrl+C. Use -Once for a single update. K-Dashboard keeps the latest snapshot on disk and marks old data. Send copies the current clipboard text to the inbox. Tap From PC in K-Clipboard to import it. In the other direction, tap To PC first, then run Receive. Exchange files are plain text (32 KiB maximum). Pinned items are saved in settings and included in backups. Do not pin secrets.

## Customization and tools

- K-Studio changes the launcher grid, icons, shared panel appearance and K-Desk widgets. Its JSON file contains layout and styling, excluding fonts and widget choices. K-Fonts previews installed fonts. These settings stay within K-Apps and leave global SimpleUI and book typography unchanged.
- In K-Explorer, select files, open a destination folder and tap Copy here. Copies exclude reading metadata and existing names are skipped. K-Logs exports the filtered log locally. Inspect it before sharing.
- K-Pet uses saved statistics and can appear on K-Sleep’s information screen. K-Diagnostics uses visual checks, a touch grid, the battery sensor and an optional DNS check.
- In **K-Magic → Game**, tap the left or right half of your life total to subtract or add. Hold for five. Tap your name to edit or rotate your seat. Poison and Commander open separate counters. Commander damage also subtracts life. Use the center menu to choose two to six seats and starting life. History keeps the last 100 changes. Undo reverses one tap.
- K-Magic sends card searches to [Scryfall](https://scryfall.com). Card text and prices are snapshots of a specific printing. Images require a connection. Decks and game scores are local. Unofficial fan tool, unaffiliated with Wizards of the Coast or Scryfall.

## Install

### Option 1: with Kindle Manager (recommended)

[Kindle Manager](https://github.com/kindle-kapps/kindle-manager) is a Windows and Linux desktop app for jailbroken Kindles with KOReader. It installs the store for you, with no folders to copy.

1. **Linux** — Download the [Linux build](https://github.com/kindle-kapps/kindle-manager/actions/workflows/ci.yml) and extract the artifact. Install with `sudo apt install ./Kindle*.deb` on Debian/Ubuntu and open Kindle Manager, or run `chmod +x ./Kindle*.AppImage` and double-click the AppImage.
   **Windows** — Download `Kindle-Manager-<version>.exe` from the [latest release](https://github.com/kindle-kapps/kindle-manager/releases/latest) and open it.
2. Connect the Kindle by USB, or over Wi-Fi with KOReader's SSH server on.
3. Go to **Tools → App store for KOReader** and click **Install**.
4. Restart KOReader (the app offers a button on Wi-Fi; on USB, eject the Kindle and restart KOReader on it).
5. Open **K-Apps** and tap **+** to install the apps you want (see below).

### Option 2: copy the folders by hand

1. Copy the `.koplugin` folders you want into `koreader/plugins/`. `kapps.koplugin` is needed to see the grid; every other app needs it.
2. Restart KOReader.
3. Open the grid from the tools menu → **K-Apps**.

With SimpleUI installed, the launcher also registers an **K-Apps** action: add it to the bottom bar in SimpleUI's settings and every app opens inside the interface, with the bar visible. Without SimpleUI the apps open full screen.

### Install more apps from the reader

Once the launcher is installed, tap **+** at the top of the **K-Apps** grid. It lists every app in this repository with its version and whether it is installed or has an update. Tap **Install** or **Update**, then restart KOReader. The launcher itself is listed first, so the store can update itself too. It needs Wi-Fi and only connects when you open that screen. Apps are downloaded from GitHub into a temporary folder, checked, and only then moved to `koreader/plugins/`.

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

- **K-Newsstand** reads each site's public RSS feed and, when the feed only has a summary, the article page. Some sites block the article page; those editions keep the summary and say so. The news belongs to its publishers: this is a reader for personal use. Feeds change; if a source stops working, open an issue.
- **Night mode.** K-Newsstand can turn night mode off while you read news so photos are not shown in negative. K-Sleep keeps images in their real colors.
- The apps only touch KOReader's own settings and their files under `koreader/` and `documents/`. They need no root access.

## License

[MIT](LICENSE)
