# NSL Writer Tools — progress log

A World Bible app for novel writers (characters, places, orgs, events, items, rules, species) with
`[[links]]`, backlinks, timeline, relationship graph and PC ↔ Android sync. Flutter, one codebase
for Windows and Android. UI is Thai.

**Date:** 2026-10-13 (log started 2026-10-12) · **Machine clock:** UTC+07:00

> **About the times.** They come from the last-modified time of each step's key files, so they are
> approximate (a file touched again later shows the later time). The design bundle itself was
> exported at **02:29**; the first code was written at **02:41**.

---

## สถานะล่าสุด (ตรวจ 2026-12-07)
- `flutter analyze` สะอาด · เทสต์ **203 ผ่านทั้งหมด** (อัปเดต 2026-12-08)
- แผนรอบ 2: เฟส 1 [~] ค้าง T4/T5 (รอดูหน้าจอด้วยตา) · เฟส 2 [~] เกือบเสร็จ · เฟส 3–8 [ ] ยังไม่เริ่ม
- ตารางด้านล่างเป็นสถานะเก่า (ณ ตอนเพิ่มรูปภาพ) · รอบนี้ไม่ได้ build exe/APK ใหม่

## Status (after entry pictures)

| Check | Result |
|---|---|
| `flutter analyze` | no issues |
| Tests | **139 passing** |
| Windows release build | builds: `build\windows\x64\runner\Release\nsl_writer_tools.exe` |
| Android release APK | builds: `build\app\outputs\flutter-apk\app-release.apk` (63.3 MB, debug-signed — fine for sideloading, not for the Play Store) |
| Picture UI looked at by eye | **no** (a screenshot test hung and was dropped) |
| Run on a real Android device | **not done yet** (no device/emulator was available) |
| Wi-Fi sync between two real devices | **not done yet** |
| Looked at the screens by eye | only via rendered screenshots of the graph; **night theme not yet looked at by eye** |

Project: `D:\nsl_writer_tools` · Design handoff (untouched): `D:\world-bible-design-system`

---

## Timeline

### 02:29 — Design handoff read
- Read `README.md`, `World Bible.dc.html` (3 screens: PC 3-column, Android list/detail/edit) and
  `uploads/world-bible-app-plan.md` (features, data model, tech, build order).
- Decisions: app name **NSL Writer Tools**; work through the plan step by step.

### 02:41 – 02:44 — Step 1: project skeleton + database
- Created the Flutter project (Windows + Android). Added Riverpod, go_router, drift/sqlite3, file_picker, google_fonts.
- Schema: **World / Entry / Relation**. Repository with create / edit / delete / duplicate, backlinks, search.
- `[[ ]]` link parser (split, extract, snippet, autocomplete trigger).
- Tests: 6.

### 02:44 – 02:56 — Step 2: main UI
- Design tokens → `theme.dart` (paper palette, Thai fonts, 7 type colours/glyphs, 3 status badges).
- PC: top bar, list | content | backlinks columns, shortcuts (Ctrl+F / N / S).
- Android: list + chips + FAB + bottom bar, detail with Content/Backlinks tabs, edit screen.
- Editor with 0.6 s autosave and `[[` autocomplete; relations dialog; broken links create entries.
- Sample world loader (from the design's data).

### ~02:56 — Steps 3 & 4: links polish, search and filters
- **Rename-safe links:** renaming an entry rewrites `[[old]]` everywhere (other entries keep their "last edited").
- Duplicate titles are refused (links resolve by title); new entries are "รายการใหม่ 2", …
- Status + tag filters, sort by last edited or Thai name (ignores leading vowels เ แ โ ใ ไ).
- Tests: 10.

### ~02:59 — Step 5: export / import
- JSON backup of a world (import always makes a **new** world — never overwrites).
- Markdown export (one entry with front matter, or the whole world).
- Settings screen (page on Android, dialog on PC). Round-trip tests.
- **Fix:** Android build failed (Kotlin incremental cache across `D:`/`C:`) → `kotlin.incremental=false`.
- Tests: 16.

### ~03:05 — Step 6: multiple worlds + dashboard
- Rename / delete / create / switch worlds (last world can't be deleted).
- Dashboard: counts by type and status, recent edits, **orphan entries**, **broken links** (tap to create).
- Tests: 18.

### ~03:09 — Step 7 (part): fonts + layout tests
- Bundled Noto Serif Thai, IBM Plex Sans Thai, IBM Plex Mono (9 files, SHA-256 verified) → works offline.
- Widget tests at 360×760, 1.3–1.5× text, and desktop.
- **Bug found:** the "empty world" screen overflowed by 225 px on phones.
- Not done: the real-device check (no device available).
- Tests: 23.

### 03:17 – 03:21 — Timeline (plan phase 2)
- Custom world calendar (word before the year, month names); dates with optional month/day; spans; participants.
- Timeline view grouped by year, filter by character/place; dates and "related events" on each entry.
- **Schema v2** with migration; backups became format v2 (v1 files still import).
- **Bug found:** the exporter/importer returned stale world rows (calendar lost) → now re-read.
- **Bug found:** v1 → v2 migration test caught a path where a column could be added twice.
- Tests: 37.

### 03:37 – 03:44 — Relationship graph (plan phase 2)
- Own force-directed layout (deterministic), pan / zoom / pinch / mouse wheel, drag nodes (they stay put).
- Filter by relation type, include `[[link]]` lines, show unlinked entries, focus on one entry (1–2 hops).
- Layout and filters survive opening an entry and coming back.
- **Fix before shipping:** gesture-detector drag started 36 px late and missed nodes → switched to raw pointer events.
- Replaced rarely-available symbols (◎ ◷ ⌬) with Material icons; toolbar wraps on wide windows.
- Tests: 60.

### 03:56 – 04:14 — Sync (PC ↔ Android, no server)
Decision: **no cloud server** — move data by file or over the same Wi-Fi, one shared merge engine.
- **03:57 Schema v3:** `modified` stamp on every record, **tombstones** for deletes, `lastSyncAt`; v1/v2 → v3 migration.
- **04:06 Merge engine** (`sync.dart`): newest edit wins; the loser is kept as a "(ขัดแย้ง)" conflict copy
  (deterministic id, so no duplicates); delete vs edit rules; renames carry link rewrites;
  title clashes renamed identically on both devices; clock-skew safe convergence.
- **04:06 Repository:** injectable clock, unique ids across devices, no-op autosaves no longer count as edits.
- **04:08 Wi-Fi transport** (`sync_net.dart`): server inside the app, HMAC-signed requests, local-network
  callers only, 5-wrong-codes lockout, 15-minute idle stop. Android `INTERNET` permission added.
- **04:10 – 04:14 UI:** Settings → ซิงก์ระหว่างเครื่อง: *รับซิงก์ผ่าน Wi-Fi*, *ซิงก์กับอีกเครื่อง*,
  *ส่งออกไฟล์ซิงก์*, *รวมจากไฟล์ซิงก์*; remembered address.
- **Tests (94 total):** 17 engine scenarios incl. a randomized 15-seed convergence test with a 40 s clock skew,
  12 real-socket transport tests, UI tests.
- **Bugs found by tests and fixed:** fake clocks made everything look "edited since last sync"
  (→ strict comparison + a clock floor after each sync); v1→v3 migration added a column twice;
  host dialog overflowed at 360 px (→ address and code scale to fit).
- 04:14: launched the new build on the existing database → schema version 2 → 3, app stayed up.

### 13:39 — Night theme
- **Palette:** `Palette.light` / `Palette.dark` in `theme.dart` (warm dark brown ground, lighter accent / type / status colours). `C.*` now reads the palette in force; `typeMeta` / `statusMeta` follow it. Remaining hard-coded colours became tokens.
- **Setting:** Settings → ธีม: ตามระบบ / สว่าง / กลางคืน, remembered in `theme_prefs.json` (`ThemePrefs`). Default follows the system.
- **Switching:** `NslApp` sets the palette and rebuilds every element once, so the open screen/dialog keeps its state and restyles in place.
- **Tests (102 total):** contrast checks for both palettes, prefs round-trip, phone at 1.5× text + desktop switch, system-brightness follow.
- **Note:** a test saw a debug-only text-layout assertion when switching right after Settings first opened (bundled font weight still loading); the test now waits for fonts. Not a theme bug, but not reproduced in a real run.

### 14:38 — Data-safety fixes: sync + automatic backups
- **Open editor vs sync (fixed):** the editor remembers the entry's `modified` stamp. Nothing typed → a change that arrives from a sync (or a link rewrite) is shown in place with a notice. Typing at the same time → your text wins and the other version is kept as an "(ขัดแย้ง)" copy (same id scheme as the sync engine), with a notice. Saves are serialised so the editor's own autosaves never look like conflicts. `Repository.updateEntry` takes `expectedModified` and now returns the stored entry + any copy title.
- **Deleting a world now syncs (fixed):** a `world` tombstone, carried in the bundle as `deletedWorlds` (no format bump; older builds ignore it). The other device deletes the world unless it was edited there after the deletion — then the world comes back everywhere. A device's last world is never deleted by a sync.
- **Automatic backups:** on each launch (and from Settings → สำรองอัตโนมัติ) every world that differs from its newest backup is written as a dated JSON in the app folder (a `backups` folder inside the app's data folder; Settings → สำรองอัตโนมัติ shows the exact path), newest 10 per world kept; backups of deleted worlds stay. Restore = Settings → นำเข้าจากไฟล์ JSON (always a new world).
- **Bugs found by tests and fixed:** a lazy `late` field read the *new* widget after an update (would have hidden every external change); reload/snackbar ran during build; Settings gained rows, so two sync UI tests needed `ensureVisible`.
- **Tests (124 total):** 7 world-deletion scenarios, 6 backup, 9 editor/conflict.
- **Not verified:** two real devices; the editor notice wording on screen.

### 15:19 — Legibility pass (both themes)
- **Text:** nothing smaller than 13 (11–12 → 13, 13 → 14, 14–15 → +1), via `T.ui/serif/mono`. Faint/soft text darkened (light) / lightened (night) to ≥ 4.5:1 / ≥ 7:1.
- **Lines and outlines:** panel lines, input/button outlines, card borders and graph edges are clearly visible now (checked by contrast tests).
- **Buttons:** theme-wide — outlined buttons have a real border, text buttons use the accent colour, filled ones are solid; entry actions on PC are outlined buttons that wrap, and ลบ is red (`C.danger`). Small icons 14–16 → 18–20.
- **Graph:** node titles 14, edge labels 13, glyph min 12, edges thicker (1.8 / 3 when selected), faded nodes/edges less faint.
- **Status badges** and type colours now meet 4.5:1 (light status colours darkened).
- **Tests (124):** contrast thresholds raised; two UI tests now scroll to their target (larger text pushes rows down). Looked at rendered PC screenshots in both themes; phone, graph and timeline screens were **not** looked at by eye. Symbols such as ✎ ▾ depend on system font fallback (blank in the test renderer).

### 16:46 — Entry pictures (one cover image per entry)
- **Add / change / remove** in the editor (รูปภาพ: เพิ่มรูป / เปลี่ยนรูป / เอารูปออก), using the file picker on PC and Android. Saved at once (not debounced), through the same conflict-safe save as text.
- **Shown** as a picture at the top of the entry (tap to zoom full-screen) and as the thumbnail in the list instead of the type letter.
- **Storage:** `ImageStore` keeps files in the app's `images` folder, named by content (`<16 hex sha-256>.jpg|png`); `Entry.imagePath` holds that name (no schema change). Pictures are decoded in a background isolate, scaled to ≤ 1280 px, JPEG (PNG if they use transparency).
- **Backup and sync carry the pictures** as base64 (`imageData`), so they reach the other device and restore from a backup. Names are validated (only names the store would make for exactly those bytes; no paths), size-capped at 12 MB, and stored before the entries that use them.
- **Housekeeping:** duplicating an entry keeps its picture; on launch, picture files no entry uses are deleted (before the automatic backup).
- **Bug found while testing:** the launch hook used `ref` after the app widget was gone.
- **Tests (139):** 12 store/backup/sync (incl. malicious sync file), 3 editor/UI.
- **Limits:** every sync resends all pictures (large worlds make big sync files; the Wi-Fi limit is 64 MB total); automatic backups embed pictures too, so they grow; Markdown export and the graph don't show pictures; not tried with a real Android file picker/camera roll.

### 2026-12-06 — รองรับ NSL UI (nsl_ui) ครบ
- **ธีม/สี:** `theme.dart` สร้าง `Palette` จาก `nsl.lyra.paper` (parity กับสีเดิมทุกช่อง ดู `test/nsl_ui_theme_test.dart` + `test/support/original_theme.dart`) ; ธีมจากไฟล์ `.nslt`, preset accent, สีกำหนดเอง เปลี่ยนสดทั้งแอป
- **หน้าตั้งค่า "ธีมและสีเน้น"** (`lib/ui/appearance_settings.dart`): โหมด ตามระบบ/สว่าง/มืด + preset 8 ชุด + สีเอง (`NslAppearancePanel`), รายการธีม (กระดาษอุ่น, NSL Default, ไฟล์ของผู้ใช้), นำเข้า/ส่งออก/ลบ `.nslt`, คืนค่าเริ่มต้นทั้งหมด ; safe mode (ไม่มีตัวควบคุม) ใช้ตัวเลือกโหมดเดิม
- **โหมดสว่าง/มืด:** ตัวควบคุมเป็นเจ้าของ (`themeControllerProvider`) ; ค่าเดิมใน `theme_prefs.json` ย้ายเข้าครั้งเดียวตอนเปิด แล้วรีเซ็ตเป็น system
- **รูปทรง/ตัวอักษร/density ตามธีม:** `R.c(n)` แทน `BorderRadius.circular(n)` ทั้ง 48 จุด (คูณตาม `shape.md`, pill คงเดิม) ; `T._f` ผ่าน `type.fit` (scale/minSize) ; `buildTheme` ใช้ textTheme ที่คูณขนาด, density (เมื่อไม่ใช่ normal ; จอสัมผัสยก compact เป็น normal), มุมโค้ง dialog ; ค่าเริ่มต้นหน้าตาเท่าเดิม (มีเทสต์)
- **สีตายตัวหมดจาก `lib/ui`:** ขีดเส้นประลิงก์เสีย → `C.dash`, เงา popup → `C.p.shadow` (โทนเงาเปลี่ยนจากน้ำตาลอุ่นเป็นสีเงาของธีม — ต่างเล็กน้อย) ; guard test ห้ามกลับมา
- **core (NSL-UI):** `NslThemeController.select` เลือกธีมในตัว (เช่น `nsl.default`) ได้ (เพิ่มอย่างเดียว) + เทสต์ `controller_builtin_select_test.dart`
- ผล: Lyra **163 เทสต์ผ่าน** (155 + 8 ใหม่), analyze สะอาด · NSL-UI analyze สะอาด ; เทสต์ NSL-UI ล้ม 2 ไฟล์ (`nsl_ui_theme`/`parity_dev` ที่ import `theme.dart` ของแอปจริง — ล้มตั้งแต่ก่อนเริ่มตามบันทึก NSL-UI เฟส 13) นอกนั้นผ่าน
- **ยังไม่ได้ทำ:** ดูด้วยตา/รันจริงบน Windows-Android · ปุ่มนำเข้าด้วย file picker จริง (ทดสอบผ่านตัวควบคุม) · `T.ui` ยังใช้ IBM Plex Sans Thai (ฟอนต์จากธีมยังไม่ถูกนำมาใช้) · `BorderRadius` ของ canvas กราฟ (`Radius.circular(4)` ป้ายบนกราฟ) คงเดิมตั้งใจ · A7 (แทน widget เองด้วย `NslBadge/NslButton`) ยังไม่ทำ เพราะเปลี่ยนหน้าตา รอ Redesign

---

### 2026-12-06 — Round 2, phase 1 (UI redesign): started — T1 desktop shell done
- New `lib/ui/app_rail.dart` (84 px left rail: world mark, ภาพรวม / ไทม์ไลน์ / กราฟ, ตั้งค่า at the bottom).
- `desktop_shell.dart`: rail | list column (340 px, now with the world switcher, "ใหม่" button and search) | content with a slim breadcrumb bar | backlinks panel. The old full-width top bar and the three tab buttons are gone. `Ctrl K` focuses search (`Ctrl F` still works).
- Decisions: no "รายการ" rail item (the list column is always visible); no "ซิงก์" rail item (sync lives in settings); "แผนที่" will be added in phase 3. Tab label is now "ไทม์ไลน์" (was "เส้นเวลา" on PC; the dashboard button and phone still say "เส้นเวลา" until T4/T5).
- `ui_smoke_test.dart` updated to the rail keys. 163 tests pass, `flutter analyze` clean. One phone test failed once under full-suite load and passed on rerun (looks flaky, not caused by this change).
- **Phone bottom bar** is now five tabs: รายการ · ภาพรวม · ไทม์ไลน์ · กราฟ · ตั้งค่า (was รายการ · ค้นหา · โลก · ตั้งค่า). Search stays on the app-bar button. Tests updated + one new test (five labels, no overflow at 1.5× text). 164 tests pass.
- **T2 decision — NOT done on purpose:** `NslBadge` / `NslButton` always draw in the theme's font family (Noto Sans Thai bundled by nsl_ui), while the rest of Lyra uses IBM Plex Sans Thai from google_fonts. Swapping them in would mix two Thai fonts on screen. Revisit when Lyra can hand its fonts to the theme (the known "fonts from theme not applied" limit). Lyra's own badge/buttons already follow the theme's shape/density through `R.c` and the palette.
- **T3 (part 1):** body text now renders `**bold**`, `*italic*`, `***both***` (`parseInlineMarks` in `core/wiki_links.dart`; stored as plain text, so old data and the JSON/Markdown exports are unchanged). Editor toolbar: **B** / *I* / `[[ ]]` buttons + Ctrl B / Ctrl I (`toggleMark` wraps, or un-wraps, the selection). Headings and `#tag` buttons were NOT added (tags are their own field; headings need a larger renderer).
- **T3 (part 2):** `Ctrl K` opens a search palette (`lib/ui/quick_search.dart`): entries by title/alias/text/tag (recent entries when empty) plus commands (new entry, overview, timeline, graph, settings); ↑ ↓ Enter Esc. The list column's own search keeps `Ctrl F`. A "ค้นหาทั้งโลก… Ctrl K" button sits in the content top bar. Desktop only for now.
- Housekeeping: I ran `dart format` on `entry_editor.dart` once by mistake (80 columns); re-ran it at `-l 120` to match the project's style, but the file's diff against the earlier version is larger than the real change. 175 tests pass, analyze clean.
- **T3 (part 3):** PC inspector (right column, 320 px) now holds the relations list, the related-events list and Backlinks; the reading column no longer repeats them (`EntryContent(relationsInline: false)`; phone keeps them inline). New `InvolvedEventsSection`. The map position block is left for phase 3.
- **T4 (partial):** every "เส้นเวลา" label is now "ไทม์ไลน์" (dashboard button, timeline title, editor, sync summary). Dashboard / timeline / graph / settings / dialogs were NOT re-laid-out — they already follow the theme tokens; layout-level differences from the design remain.
- 175 tests pass, analyze clean.
- Still open in phase 1: T4 (dashboard / timeline / graph / settings / dialog reskin to the design), rest of T5 (phone detail / editor / dashboard screens). Not looked at by eye.

## Decisions that shape the app
- **Links are by title** (`[[ท่าเรือ]]`, aliases also resolve); titles are unique per world.
- **Offline-first, no accounts, no server.** Sync is a merge of snapshots, not a live connection.
- Search is plain substring matching (Thai has no word spaces), not FTS5.
- Backups never overwrite: import = new world. Sync merges into the same world by id.

## Known limits
- Sync trusts device clocks; a badly wrong clock can make the wrong edit win (the text is still kept as a copy).
- If a sync would delete a device's only world, that device keeps it (the two devices then differ until a world is edited).
- Two edits in the same second can't be told apart by the editor's conflict check (stamps are whole seconds).
- The Wi-Fi transport is **not encrypted** (signed only) — use it on a trusted network.
- A calendar only names things; no month lengths, leap years or date arithmetic. One date per entry.
- Graph positions are kept while the app runs but not saved to the database.
- Headings and a `#tag` button are not in the editor (only bold / italic / `[[ ]]`; the body isn't fully rendered as Markdown).

## Not done yet
1. **Run on a real Android phone** (typing with the Thai keyboard, `[[` autocomplete, file dialogs, back button, tap sizes).
2. **Try Wi-Fi sync between the PC and the phone** (Windows Firewall prompt, Android networking).
3. Automatic sync from a cloud folder (OneDrive / Drive) — possible later on top of the same engine.
4. Plan phase 3: map pins, consistency checker, manuscript links, version history, wiki export.
5. **Round-2 plan (UI redesign, maps, event timeline, export): see `plan.md`** — 8 phases, grouped by dependency and balanced by difficulty. Phases 1–2 are partly done; 3–8 are not started.

## How to run
```
cd D:\nsl_writer_tools
flutter run -d windows        # PC
flutter run                   # a connected Android phone / emulator
flutter test                  # 139 tests
flutter build apk --debug     # Android APK
flutter build apk --release   # build\app\outputs\flutter-apk\app-release.apk
flutter build windows --release
```

## Round 2, phase 2 (event ordering) — mostly done
- `lib/core/event_order.dart`: pure solver (`solveOrder`) — year ranges from "before/after other event (+min/max gap years)", cycle detection (Tarjan), contradictions with dated events. 12 tests.
- Schema v4: `event_constraints` table + migration, tombstone kind `constraint`, `Repository.setOrdering/constraintsOfWorld/deleteConstraint`, sync (merge + tombstones + activity), backup JSON v3 (`constraints`; v2 files still import). Tests in sync_test, backup_test.
- UI: editor section "ลำดับเทียบเหตุการณ์อื่น" (ก่อน/หลัง + ปีอย่างน้อย/อย่างมาก); timeline view lists undated-but-ordered events with "ประมาณ a–b" and a conflict banner.
- T6 done: timeline cards expand on tap (body + "เปิดรายการ"); Markdown export (entry and world) includes the timeline date (`date:` front matter / `เวลา:`).
- Not done: dedicated conflict screen / mobile polish, interleaving relative events into the year groups (currently a separate section). Not looked at by eye.
- Phase 1 leftovers (T4/T5 reskin) still deferred pending visual review.

## 2026-12-08 — Round 2, phase 2: เก็บงานที่ค้าง
- **บั๊กที่เจอและแก้:** ตัวติดตามข้อมูล (ไทม์ไลน์ / ความสัมพันธ์ / เงื่อนไขลำดับ) ใช้ SQL `SELECT 1` เหมือนกัน drift จึงใช้สตรีมร่วมกัน ทำให้เพิ่ม/ลบเงื่อนไขลำดับแล้วหน้าไทม์ไลน์ไม่อัปเดต → แยก SQL แต่ละตัว + เทสต์ `test/watch_streams_test.dart`
- เหตุการณ์ที่รู้แค่ลำดับแทรกอยู่ในไทม์ไลน์ตามกลุ่มปีแล้ว (`mergeOrder`: เงื่อนไขก่อน/หลังชนะการเรียงตามช่วงปี) · ตัวกรองมีผลกับเหตุการณ์เหล่านี้ด้วย
- ส่วนท้ายไทม์ไลน์: "ลำดับขัดกัน (ยังไม่มีวันที่)" และ "ยังไม่มีวันที่" (รวมรายการประเภทเหตุการณ์ที่ยังไม่ได้ตั้งเวลา ซึ่งเดิมไม่แสดง)
- หน้า "ลำดับขัดกัน" (`lib/ui/order_conflicts.dart`): เอาเงื่อนไขออกเมื่อผู้ใช้กดเอง หรือเปิดรายการไปแก้ ; จอแคบเป็นเต็มจอ · เทสต์ 320px ×1.5 ผ่าน
- เหตุการณ์ที่มีวันที่แต่ขัดกันยังอยู่ตำแหน่งตามวันที่ พร้อมไอคอนเตือน (ดีไซน์ให้ย้ายไปท้ายไทม์ไลน์ — ทำเฉพาะเหตุการณ์ที่ไม่มีวันที่)
- แก้เทสต์ที่ `tap()` ไม่โดนเป้า
- **ยังไม่ได้ทำในเฟส 2:** แผงตั้งเวลา 3 โหมด (วันที่แน่นอน / ช่วงปี / เทียบเหตุการณ์อื่น) — ตัวแก้ไขยังเป็นสวิตช์ + ช่องวันสิ้นสุด + ส่วนลำดับ ; ปุ่มแนะนำวิธีแก้อัตโนมัติตามดีไซน์ ; ยังไม่ได้ดูด้วยตา
- **ข้อสังเกตจากการอ่านโค้ด (ยังไม่ได้ทดสอบ):** ถ้าเปิดตัวแก้ไขค้างไว้ขณะซิงก์ การบันทึกครั้งถัดไปอาจเขียนทับเงื่อนไขลำดับที่ซิงก์เข้ามา
- **แก้หลังรันจริงบน Windows:** ลากเลือกสีแล้วเกิด `PathAccessException` ที่ `ui-settings.json.tmp` → แก้ใน `../NSL-UI` (`theme_store.dart`, ดู CHANGELOG ที่นั่น) · Lyra 203 เทสต์ผ่าน · ย้าย `build/windows` เก่า (ผูกกับ `D:`) ไป `build/windows_old_D_drive`
- 2026-12-08: พักงานไว้ตรงนี้ · commit + push แล้ว (NSL-UI push ก่อน เพราะ Lyra อ้าง `../NSL-UI`) · ถัดไป: ตัดสินใจเรื่องแผงตั้งเวลา 3 โหมด, ดูหน้าจอด้วยตา (T4/T5), ตรวจเรื่องตัวแก้ไขเปิดค้างขณะซิงก์

## 2026-12-09 — Round 2, phase 2: open editor overwrote synced timeline data (fixed)
- **Bug (confirmed by tests):** with an entry open in the editor, the next autosave wrote the editor's old copy back. Ordering conditions added by a sync were deleted (with a tombstone, so the deletion would spread); the date and participants went through the same unguarded path.
- **Fix** (`lib/ui/entry_editor.dart`): the editor remembers the date, participants and ordering it loaded, and applies only the user's own changes on top of what is stored. If both sides change the same date or the same condition, the editor's value wins (no conflict copy for these).
- Still open: the editor does not refresh its timeline / ordering fields while open; synced values show after reopening it.
- 205 tests (2 new in `editor_conflict_test.dart`). Intermittent failures under the parallel full run: `image_ui_test` "add, change and remove a picture" (also seen before this change), and once each `nsl_ui_theme_test` (.nslt import) and `ui_smoke_test` (phone list → detail). All pass when those files run alone, and the last full run passed 205/205.
- Test note: calling `repo.createEntry` inside `runAsync` after the editor is pumped hangs the test; create entries before pumping.

## 2026-12-09 — Round 2, phase 1: list rows and reading header (redesign step 1)
Compared with the "NSL Lyra — UI Redesign" canvas. Agreed order: (1) list rows + reading header, (2) dashboard, (3) timeline + three-mode time panel, (4) editor, settings, graph, dialogs, phone screens.
- **List rows** (PC and phone): 38 px glyph, title, summary, status pill; the open row has an accent bar. Edit time and the type prefix are gone.
- **Top bar** (PC): "แก้ไข" and a ⋯ menu (duplicate, export .md, delete) replace the row of buttons inside the content; "เสร็จ" sits there while editing; the saved indicator shows only while editing or saving.
- **Reading header:** type dot, status pill, "แก้ไขล่าสุด …", aliases, tag pills, summary as a quote block, 17 px body, dashed link underline.
- Fixed: short pages were centred vertically in the content column; the date symbol `◷` is now a calendar icon.
- Checked with rendered screenshots (test renderer, not the real Windows app).
- **Seen, not fixed:** at the narrowest desktop width (900 px) the fixed 320 px right column leaves the reading column about 150 px wide (predates this change). Right column (cover, date block, "ลิงก์เข้า"), type chips and filter bar are still the old design.
- `image_ui_test` "add, change and remove a picture" fails now and then even on its own (1 of 3 runs): it waits a fixed ~0.5 s for the picture to be processed.

## 2026-12-09 — Round 2, phase 1: dashboard (redesign step 2)
- `world_dashboard.dart` rebuilt after the canvas: four number cards (items + added in 7 days, relations, timeline events + year span, needs checking), "แยกตามประเภท" bars, "สถานะ" split bar, one "ต้องตรวจสอบ" box (orphans → list dialog; each broken link → create entry), "แก้ไขล่าสุด" (4 rows).
- Cards for relations and events open the graph and timeline. PC top bar has "สำรองตอนนี้" on this page. Switch world / new world are buttons; rename and delete moved into a ⋯ menu. The old timeline / graph pill buttons are gone (the rail and bottom bar cover them).
- Layout: four cards in a row and two columns from about 640 px of content width; otherwise 2×2 cards and one column. **Phone differs from the design:** 2×2 cards instead of three (three across broke Thai words mid-line).
- `computeStats` gained `addedThisWeek`. "Orphan" keeps the app's meaning (no other entry links to it); the design says "no links in or out".
- Checked with rendered screenshots (desktop, 900 px, phone) — not the real Windows app. 210 tests pass, analyze clean.
- **Not done / open:** the canvas shows no list column on this page (it hides it on dashboard, timeline and graph, with a "รายการ" rail item). The app keeps the list column always visible (decision of 2026-12-06). Not changed; needs the user's decision.
- Test note: creating entries after the app is on screen stalls a widget test — use the `prepare` argument of `start()`.

## 2026-12-09 — Round 2, phase 1: timeline view (redesign step 3, part 1)
- `timeline_view.dart` rows redone after the canvas: date column on the left (date + "วันที่แน่นอน"), dot on a line (dashed line and hollow dot for events placed only by conditions), card with type glyph, title and summary. Tapping a card opens it: bigger title, status, body, who took part (chips with glyphs), "เปิดรายการ". Conflict rows get an accent border and warning icon; the "after / before …" conditions show as a chip in the card.
- Year headings removed (the design shows the date on each row). Undated placements now read "≈ …" instead of "ประมาณ …". Date column is 132 px wide on desktop, 84 px on phone; long dates wrap.
- **Not done yet (step 3, part 2):** the three-mode time panel (exact date / year range / relative to another event, with the estimate bar) and auto-fix suggestions for conflicts; the "ยังไม่มีวันที่" page on phone; top-bar filter/new-event buttons. The editor's time section is unchanged.
- Verified with rendered screenshots (desktop, phone); analyze clean; full tests pass apart from known flaky ones.

## 2026-12-09 — Round 2, phase 1/2: three-mode time panel (redesign step 3, part 2)
- Editor time section: the on/off switch and "has an end" checkbox are replaced by three tabs — วันที่แน่นอน (one date), ช่วงปี (start and end), เทียบเหตุการณ์อื่น (no date of its own; before/after conditions). Same stored data as before: no end → exact, end → range, timeline off → relative. Dates typed in a tab come back if you switch back.
- In the relative tab the panel shows "ระบบประมาณช่วงเวลาให้" with the year range the current conditions give (worked out from stored data plus the unsaved form; one-shot queries, not live providers — watching the order providers from the editor made `editor_conflict_test` hang).
- Not built from the design: the estimate bar graphic, pickers that show the other event's glyph and year, and auto-fix suggestions for conflicts (T8 stays open for those). Phone "no date yet" page and top-bar filter/new-event buttons also still open.
- 211 tests; only the known flaky picture test failed in the last full run. Analyze clean.

## 2026-12-09 — Round 2, phase 1: editor form (redesign step 4, part 1)
- Editor top rebuilt after the canvas: a toolbar bar (B, I, [[ลิงก์]], live "N อักษร · ลิงก์ M"), then one row with ประเภท and สถานะ dropdowns and the ชื่อ box. On a narrow width the name goes first and the two dropdowns share the next row. Fields are boxed (radius 8, accent border on focus) with 12 px bold labels; the title is no longer big serif.
- The toolbar is now above the form, so it scrolls away while typing in a long body (tests scroll it into view). A sticky toolbar is not done.
- Not done: cover-image button in the toolbar, the "[[" highlight inside the body, the two-column layout of the design, the "กำลังแก้ไข" top bar wording. Settings, graph, dialogs and phone screens still to do.
- Full tests: 211; only the known flaky ones fail under load (theme test passed alone).

## 2026-12-09 — Round 2, phase 1: settings (redesign step 4, part 2)
- PC settings dialog rebuilt after the canvas: 1100 px wide (fits the window), a title bar, a left menu (ธีมและสีเน้น, สำรองข้อมูล, ซิงก์ระหว่างเครื่อง, ส่งออกเพื่อเผยแพร่, เกี่ยวกับ) and the chosen group on the right. Below 760 px wide the menu becomes a row of tabs on top. Phone keeps one scrolling page with every group.
- "เกี่ยวกับ" is new but thin: current world name + item count and one sentence. No version number (would need a new package).
- Nothing in the settings actions changed. Checked with screenshots (1440 and 900 px), not the real app.
- Still open in step 4: graph, dialogs, phone screens.

## 2026-12-09 — Round 2, phase 1: graph (redesign step 4, part 3)
- Graph on a wide window (900 px and up): left panel (280 px) with relation-type chips, switches for "รวมลิงก์ [[ ]]" and "แสดงที่ไม่มีเส้น", a short focus hint and the fit / re-arrange buttons; the node card floats top-right; a type legend sits bottom-left; faint dot grid behind the canvas. Narrow windows and phones keep the old top toolbar and bottom card.
- Not done: zoom and fit buttons are still on the canvas rather than in the top bar; the dot grid is very faint in the test renderer (not checked in the real app).
- Still open in step 4: dialogs, phone screens.

## 2026-12-09 — Round 2, phase 1: dialogs (redesign step 4, part 4)
- All dialogs share one look through the theme: title 19 bold, border and radius 16 when the app runs without the `nsl_ui` theme (with it, the package's own radius 28 is kept).
- World switcher is now "โลกของฉัน": each world a row with globe icon, name, item count, tick on the open one; "ปิด" and "สร้างโลกใหม่" at the bottom. The "create from a broken link" dialog shows the types as a two-column grid of glyph + name.
- Not restyled one by one: the sync host / connect dialogs (no big code box with the 6-digit code), the relation dialog, delete / rename confirmations, calendar — they only get the theme changes. The grey footer bar of the design is not used.
- Still open in step 4: phone screens.

## 2026-12-09 — Round 2, phase 1: phone screens and type chips (redesign step 4, part 5)
- Type chips (PC list column and phone) now match the canvas: 32 px pills, tinted when chosen, a colour square per type and the count on both layouts.
- Phone timeline and graph pages: app bar title 19 bold with the world name under it; the timeline's own big heading is hidden there (`TimelineView(compact: true)`).
- Checked the other phone screens against the canvas by screenshot (list, detail, dashboard, settings, editor): already close after the earlier steps. Settings stays one scrolling list with every group, as agreed.
- Not done: the phone page for events with no date; sync dialogs' big code box; moving the PC list column away on dashboard / timeline / graph (decision pending); narrow-window right column (decision pending).
- Redesign step 4 is done apart from the items above. Phase 1 can be closed once the two pending decisions are made.

- 2026-12-09: Decisions: the list column stays visible on dashboard, timeline and graph (2026-12-06 decision kept). The entry view right column is 260px below 1100px window width, 320px above (hiding it would remove relations/backlinks on narrow windows).
