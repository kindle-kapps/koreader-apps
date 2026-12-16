# K-Apps design

How every K-Apps screen looks and why. Code lives in `kapps.koplugin/kapps_ui.lua` (components) and
`kapps.koplugin/kapps_panel.lua` (the paged screen most apps use). New screens use these; do not draw
your own buttons, headers or lists.

## Brief

- **Device:** Kindle 8th gen, 600 × 800, 16 grays, touch, slow e-ink refresh. Often with SimpleUI's top and
  bottom bars, which leave about 690 px of height. Night mode inverts the whole screen.
- **People:** one reader who wants small tools around their books (tasks, calendar, files, battery, games).
  They open an app, do one thing and go back to reading.
- **Goal from the owner:** "make them look like mobile phone apps": visual, easy to use, tidy. No animations.
- **Keep:** what every app does, the app names and icons, Spanish and English, pagination with swipe, K-Studio's
  theme options (columns, icon size, high contrast, square corners).

### Audit of the previous design (K-Apps 1.7)

Captures of the old screens were taken with the same renderer used for the new ones.

1. **Everything was a bordered box.** Actions, values, list items and labels all used the same thin-bordered
   rectangle with centered text (`kapps_panel.lua` `cell()`), so nothing told the eye what to tap or read first.
2. **Rows of equal buttons.** K-Todo showed *Complete* and *Delete* next to every task; K-Clipboard showed
   eleven buttons on one screen; K-Explorer mixed folders, tools and filters in one grid.
3. **No list hierarchy.** Titles and secondary text were centered in their box; nothing was left-aligned, there
   were no icons, and long names were cut in the middle of a box.
4. **Inconsistent headers.** Apps had a boxed `‹` and a centered title; the launcher and the store each had their
   own header with up to four controls.
5. **The launcher** wrapped each app in a bordered card with a caption, with filter chips and four header actions
   above the grid. The **store** showed tiny screenshots in boxes that were hard to read on e-ink.

The tension to solve: **show a lot (27 apps, long lists, many actions) on a small gray screen while keeping one
obvious thing to do per screen.**

## Directions considered

| | Idea | Why not / why |
|---|---|---|
| A. Phone list (chosen) | Screens are lists of rows with an icon tile, a title, gray detail and one trailing value or chevron; one black primary button; everything else in a single ⋯ menu. Launcher is a home-screen icon grid. | Matches "like a phone" literally, scales to every app (lists, settings, stats), and left-aligned rows read best on e-ink. |
| B. Card dashboard | Each app is a stack of big gray cards (widgets) that open sheets. | Good for K-Desk or K-System, but forms and long lists (files, tasks, feeds) become card soup and paginate badly. Kept only as the `hero` and `stats` components inside A. |
| C. Book-like pages | Serif titles, rules and margins like a printed page; actions as text links. | Calm and fitting for a reader, but tap targets become small text links and it does not feel like a phone, which is the brief. |

A was chosen; B contributes the hero and stat cards.

## Visual system

**Color** (black, white and grays only; e-ink shows them as 16 levels):

| Token | Value | Use |
|---|---|---|
| `INK` | black | text, primary button, selected tab, progress fill |
| `PAPER` | white | background, text on black |
| `MUTED` | gray `0x55` | secondary text, section labels, values (black with K-Studio high contrast) |
| `LINE` | gray `0xBB` | dividers, outlines |
| `FILL` | gray `0xE6` | icon tiles, cards, search field, quiet buttons, progress track |

No pure decorative grays: anything lighter than `0xE6` disappears on the Kindle, anything darker than `0x55`
competes with the text.

**Type** (KOReader's `cfont`, Noto Sans): screen title 26 bold · row title 18 (K-Studio's panel text size and the font chosen in K-Fonts apply here) · secondary 14–15 ·
section label 13 bold uppercase · button 18 bold (16 when small) · hero number 40 bold.

**Spacing and size:** 16 px side margins; header 60 px (70 with subtitle); list row 68 px (76 in the store);
buttons 52 px tall; small pills 36 px inside a 44 px touch area; icon buttons 48 × 48; tabs 48 px. Every tap target is at least 44 px
high and usually 48 or more. Sizes always go through `Screen:scaleBySize()`.

**Shape:** pills for buttons and tabs, 14 px radius for cards, icon tiles with radius = size / 4.5 (a phone
"squircle"). K-Studio's *square corners* sets every radius to 0.

**Icons:** apps keep their own `icon.svg` inside a gray tile. Interface icons are KOReader's built-in ones
(`chevron.left`, `chevron.right`, `appbar.search`, `plus`, `close`) so nothing new has to be drawn. The ⋯ glyph
is text.

**Motion:** none. E-ink repaints, so state changes are instant.

## Components (`kapps_ui.lua`)

| Component | Rule |
|---|---|
| `header{ title, subtitle, back, action, menu }` | Back arrow on the left when the screen can go back; title left-aligned; at most **one** action icon and the ⋯ menu on the right. |
| `menu(title, items)` | The only place for secondary actions and settings. Items can show a ✓. |
| `tabs(labels, selected, fn)` | Segmented control for 2–4 views of the same data. Never for actions. |
| `row{ title, subtitle, icon, value, check, trailing, on_tap, on_hold }` | The basic list item. Tappable rows show a chevron unless they carry a value-changing control (check, pill). |
| `section(text)` | Groups rows. Short, uppercase, gray. |
| `button(text, w, fn, style)` | `primary` (black) once per screen; `secondary` (outline) and `quiet` (gray) for the rare second button. |
| `pill(text, fn, filled)` | Trailing action inside a row (store: Install, Update, Open). Only updates are filled. |
| `hero{ label, value, caption, progress }` | One big number per screen at most (battery %, reading time, today). |
| `stats(list)` | Pairs of small numbers under a hero. |
| `progress(w, fraction)` | Thick rounded track. |
| `empty(w, h, text, icon, button)` | Every list has an empty state: icon tile, one sentence, optional button. |
| `pager(w, page, pages, go)` | Dots (‹ ● ○ ○ ›) up to 8 pages, `n / m` beyond. Swipe left/right also pages. |
| `paginate(heights, available)` | Splits rows into pages by height. Lists never scroll. |

## Screen rules

1. **One primary action.** If a screen has a main thing to do (Add task, Install, Open), it is the black
   button: pinned to the bottom (`Panel:primary`) or under the title in detail pages. Everything else goes to
   ⋯, to a row's detail screen, or disappears.
2. **Lists, not button grids.** Items are rows; tapping a row opens it or toggles it; per-item actions
   (edit, delete, pin) live in a detail screen or a long-press menu, not as buttons repeated on every row.
3. **Values on the right.** Settings are rows with the current value in gray on the right
   ("Language · Español ›"), not buttons whose label is the value.
4. **Grids only for things that are grids:** the home screen, a calendar month, a game board, a keypad.
5. **Empty states** explain what will appear and offer the action that fills them.
6. **Text:** sentence case, short; Spanish uses tú; buttons are verb + object.

## Screens

- **Launcher (Apps):** title, app count and a search field; `+` opens the store; ⋯ holds filters (all,
  pinned, new), order, columns, versions and language. The grid is a phone home screen: icon tile + name, 4
  columns by default (3 in K-Studio's *classic*), pinned apps first with a black ring. Long-press opens the app
  page (icon, author, version, **Open**, description; ⋯ has Pin and Delete).
- **Store:** tabs *Explore · Installed · Updates (n)*. Explore lists the collections as sections of rows: icon,
  name, one-line description and one pill (*Install*, *Update*, *Open*). Tapping a row opens the app page:
  icon, author and version, one black button, description and the screenshot (tap to enlarge). Uninstall is
  in ⋯.
- **Apps on `kapps_panel`:** header with back (`Panel:back(fn)` turns it into "back to the previous view" for sub-views) and ⋯, optional tabs, content as rows/hero/stats, the primary
  button at the bottom, dots when there is more than one page. The old `Panel:row()` grid still works (cells
  are drawn as soft gray pills) so apps not yet migrated keep working.

## Compatibility

- `Panel.version` is `2.0`. Migrated apps check it and ask to update **Apps** when it is older.
- Works without SimpleUI (back arrow in every header, close in the launcher) and inside it (content height from
  `sui_core.getContentHeight()`).
- Night mode: no images are drawn by the components except icons, which KOReader handles; grays invert evenly.

## Screenshots

Captured with KOReader's own widget code (frontend from `koreader/koreader`) on a 600 × 800 8-bit canvas, with
the real Noto Sans fonts. App icons and KOReader icons are rasterized with a browser instead of NanoSVG, so
line weights can differ by a pixel from the Kindle.
