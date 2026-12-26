# Heliopolis

A black OLED analog face for the fēnix 9 Pro 51 mm. The golden city above the hands doubles as a power gauge.

**[Watch the city change with the battery and time of day (MP4)](docs/city.mp4)**

This recording from [monkeyjump](https://github.com/sbrown345/monkeyjump) cycles through simulated readings. Follow the charging lights up the pyramid, watch the red ember pulse at 7%, then look for lightning above the countdown before the face switches to amber digits.

![Daylight](docs/day.png) ![Low power](docs/low.png)

Both views show the number of alarms set on the watch beside a bell. The windows go dark as the battery drains. Below 10% a red ember remains. Charging sends light up the pyramid. Stars follow Garmin's sunrise and sunset times, with 18:00 to 06:00 local time as the fallback.

During scheduled sleep hours, waking the screen shows large amber filament digits above the weekday, date, month and battery percentage. The percentage turns red below 10%. The time follows the watch’s 12-hour or 24-hour setting and shifts position each minute. In 12-hour mode both views mark AM or PM: after the date on the analogue dial and above the filament digits. Midnight reads 12 AM and noon 12 PM. The 24-hour setting shows no marker. Fine dark scan lines move through the filaments to give each pixel a rest.

Leave Always On off if you prefer. Garmin controls when the screen lights up. If you enable Always On, the idle display also uses the filament digits.

Heliopolis uses the User Profile permission to compare Garmin’s next scheduled wake time and bedtime on the watch. It does not save or send the schedule. If either time is unavailable, the awake display stays analogue. Manually changing Sleep Focus does not change this schedule. If Sleep Focus selects a different face, Garmin displays that face instead.

![Charging](docs/charging.png) ![Full charge](docs/standalone.png)

![Notification and countdown](docs/night.png) ![Sleep](docs/sleep.png)

![Message preview in 12-hour mode](docs/message.png) ![Sleep at 12 AM](docs/sleep-am.png)

## Build and preview

Use Bun, the Connect IQ SDK with the target device installed, a developer key and [monkeyjump](https://github.com/sbrown345/monkeyjump). Set MJ_ROOT to the path of its checkout.

```sh
bun "$MJ_ROOT/src/cli.ts" build .
bun "$MJ_ROOT/src/cli.ts" build . --release
bun tools/preview.ts bin/Heliopolis.prg
bun tools/preview.ts bin/release/Heliopolis.prg
bun tools/preview.ts bin/release/Heliopolis.prg --sweep
```

The preview runs the compiled watch face in mj. It supplies test battery readings and stands in for the Garmin complication calls, so it can add the optional companion complications described below. It checks the state and writes images to `out/`. `--sweep` also runs a full day of the low power view in both clock formats. It checks that 12 AM and 12 PM differ, that only the 12-hour run marks AM or PM, and that no pixel stays lit longer than four minutes or the lit area passes 10%. The images above use simulated inputs. The preview supplies simulated sleep schedules and checks which dial appears on a wrist raise before bedtime, overnight and at wake time. This does not test the watch's always-on power budget or Garmin's delivery of private complications.

## See how it works

Run `bun "$MJ_ROOT/src/cli.ts" web . out/heliopolis.html --build --debug`, open the page and press **DevTools**. **City** pulls the picture apart into its layers and says what switches each one on. **Battery** shows the charge that lights each window and each turn of the coil. **Sleep** shows how the amber digits are drawn and why they move every minute.

## Optional companion complications

The face works by itself. It also polls every five minutes for four optional [private complications](https://developer.garmin.com/connect-iq/articles/core-topics/Complications.html) published by any companion app signed with the same Connect IQ developer key (`source/CityStatus.mc`):

| Label | Value |
| --- | --- |
| `Companion Inbox` | `1` for an unread notification (shows a lightning flash), `0` when cleared |
| `Companion Deadline` | Unix time in seconds for a visual countdown |
| `Companion Duration` | Original timer length in seconds |
| `Companion Preview` | Optional one-line preview (at most 48 characters, shown under the hub while awake when no timer is running) |

Touch and hold the face to open the companion app. Without one, a hold does nothing.

The face computes time left from the deadline and displays a visual countdown only; it cannot read Garmin's built-in timers or next alarm time.
