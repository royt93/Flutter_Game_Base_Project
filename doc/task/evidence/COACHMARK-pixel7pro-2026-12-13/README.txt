CoachMark on a real device, 2026-12-13, Pixel 7 Pro (1440x3120, font scale 1.0).
Build: example debug APK from commit 053472d6 (includes CoachMark and the Material/underline fix). App language Thai (saved earlier).
Another project's app was only sent to the background.

Observed:
- 03: "Show hint" shows the bubble above the "Count a tap" button, arrow pointing down at it, text without underline.
- 04: tapping the target button while the hint is open counts the tap ("Counted: 1") AND the hint closes in the same tap.
- 05: starting a drag with the hint open closes it (any touch closes it, by design); the list scrolled normally.
- 06: a tap elsewhere went through to the app (the dialogue box under the finger advanced to its question).

Not checked: font scale 2x, RTL, rotation, TalkBack (owner deferred), S24U/TECNO (not connected).
