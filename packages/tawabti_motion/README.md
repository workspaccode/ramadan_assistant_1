# tawabti_motion

Follows a pilgrim's Sa'i from the phone's step counter, without maps, GPS
or location permission. It works indoors in the Mas'a and offline. It is
pure Dart, so the logic is tested without a device.

It never counts a lap by itself. It suggests one, and the pilgrim confirms.
In worship, a doubtful count is built on the lesser, so a wrong automatic
count is worse than none.

## How it works

- **Distance:** every step adds its length at the pace it was taken. The
  harwala (men jog between the green markers) takes longer steps than a
  walk, and a tired or crowded walk takes shorter ones.
- **Calibration:** a confirmed lap fits the generic stride to the
  pilgrim, and each later lap refines it, using the median. A lap teaches
  only if the tracker saw it start, that is, it began when the previous lap
  was confirmed. Lap 1 never teaches: the walk from the Maqam to Safa counts
  into it. So lap 2 calibrates and cues begin on lap 3. A lap confirmed far
  too early or late (outside 0.6–1.6× the generic model) is left out.
- **Cues:**
  - `LapCue.arrived`: at least 90 % of a lap (394.5 m), then standing still
    for 6 s, as people do on Safa and Marwa for dua. A crowd halt mid-way is
    too short a distance to cue.
  - `LapCue.passed`: 120 % of a lap without stopping (they turned straight
    back). Confirming carries the extra into the next lap.
  - "Not yet" (`dismissCue`) holds cues back for another tenth of a lap.
- **Restarts:** the counter keeps counting while the app is closed, so after
  `SaiTracker.fromJson` the next reading picks up the gap, at a typical pace.
  A reboot restarts the counter; that is handled too.

```dart
final tracker = SaiTracker();
stepCounter.listen((r) => tracker.add(StepReading(r.at, r.total)));
Timer.periodic(const Duration(seconds: 1), (_) => tracker.tick(clock()));

if (tracker.cue == LapCue.arrived) askToConfirmLap();
// On "yes": tracker.confirmLap(); on "not yet": tracker.dismissCue().
```

## Limits

- **Stride in crowds.** A crowd can shorten steps without slowing them.
  The step count then overstates the distance, so a cue can come early. The
  pilgrim's confirmation covers this.
- **No steps, no tracking:** wheelchairs, carts, or a phone left in a bag
  that doesn't swing. Manual counting stays the main way.
- **Phones without a step counter** need an accelerometer step detector in
  the adapter. The core only needs readings.
- **Tuning:** the thresholds are reasoned, not yet measured in the Haram.
  `StepTrace` saves real walks as `milliseconds,total` lines; replay them in
  tests to tune `SaiConfig`.
- **Tawaf** isn't covered: a lap's length depends on how far the pilgrim
  walks from the Kaaba.

## Source of the lap length

The General Presidency for the Affairs of the Two Holy Mosques: 394 m
between the hills, 2,761.5 m for the seven laps (394.5 m a lap).
https://pep.gov.sa/en/news/555
