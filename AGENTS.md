# Heliopolis

A Connect IQ watch face for the fenix 9 Pro 51mm, built and checked with mj (monkeyjump), a headless watch simulator. Before changing it, read the monkeyjump skill: `skills/monkeyjump/SKILL.md` in the folder `mj version` prints.

Read the installed SDK's watch face guidelines and AMOLED FAQ before changing the dial or diagnosing display behaviour. Find the SDK with `mj doctor`. Start at `doc/docs/User_Experience_Guidelines/Watch_Faces.html` and `doc/docs/Connect_IQ_FAQ/How_Do_I_Make_a_Watch_Face_for_AMOLED_Products.html`.

Garmin calls `onEnterSleep()` when the face enters low power. It does not signal bedtime. Check the fēnix 9 manual for Sleep Focus settings and `doc/Toybox/UserProfile/Profile.html` for scheduled sleep and wake times.

A black AMOLED dial with an engraved gold chapter ring and Roman numerals, ivory hands with an open hour hand that lets the city show through, a seconds needle, day and date, and the battery percentage. A golden city sits in the upper third:

- Turquoise windows go dark in groups of 10% as the battery drains, from the outer walls in to the pyramid door.
- A turquoise spiral winds up the pyramid as far as the charge goes. A star lights the apex at 100%.
- Below 10% the door holds a pulsing red ember.
- While charging, three lights climb the spiral.
- At night, stars come out. While a reply is pending, lightning arcs between the spires and the apex.
- A running timer shows as a receding arc on the rim, with the time left above the date.
- In 12-hour mode, AM or PM follows the date while awake and sits above the filament digits in sleep.
- An unread companion complication push may carry a one-line preview under the hub while awake. A running timer takes its place.
- Touch and hold opens the companion app through its `Companion Inbox` complication.
- In low power and during scheduled sleep hours, display amber filament digits above the date and battery. Run the preview with --sweep to check both clock formats and OLED pixel coverage across a full day.

## Code

- `source/HeliopolisView.mc`: the only view. The ring and numerals bake once into a BufferedBitmap in `onLayout`. The city bakes into the same buffer when the battery percentage or night changes. Charging lights, the ember, lightning, the timer, the text and the hands are drawn every update.
- `source/CityStatus.mc`: what the city shows besides the battery: `reply`, `preview`, `night`, `remainingSeconds`, `durationSeconds`. `update()` runs each update. It reads the four optional companion complications and sunrise and sunset. `preview` is null unless `reply` is set and the text is non-empty. Keep the labels stable.
- Diagnostics (`println`, counters) go inside `if (DIAGNOSTICS)`, which the release build compiles out.

## Build and look

- Debug build: `mj build . --typecheck 3`. Release build: `mj build . --release --typecheck 3` (uses `release.jungle`, writes `bin/release/Heliopolis.prg`).
- Use the Bun preview commands in README.md for both PRGs. They supply the companion complications and sleep schedules, and drive sleep and wake explicitly. Plain `mj run` also works and shows the face without a companion app.

## Limits

- A watch face gets 128 KB of memory on this watch. mj applies the watch-app limit instead, so read the memory estimate from `tools/preview.ts` and keep it well under 128 KB.
- The watchdog stops a callback at 240,000 bytecodes. The ring bake and the city bake each stay well under it. Together they come close, so after the graphics pool purges the buffer the ring rebakes in one update and the city in the next. Check both callbacks after changing the drawing code.
- The launcher icon is a crop of the pyramid at full charge.
