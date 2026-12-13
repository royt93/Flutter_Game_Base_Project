Thai and Japanese inside the Flame games, 2026-12-13, Pixel 7 Pro (Android, 1440x3120, system font scale 1.0).
Build: example debug APK built from commit 1fd70818 plus uncommitted work (before the XP-line fix below), app data cleared first.
Another project's app was on screen first; it was only sent to the background, not uninstalled.

Checked and looked right: Home in Japanese (03); Classic Flame demo in Japanese (05) and Thai (08), including the
label drawn by Flame itself on the circle; Sprite Arena in Japanese (06) and Thai (07): title, score, wave and attack
button. No missing-glyph boxes, no clipped Thai tone marks, no overflow.

Found: the score line of the Classic Flame demo reads "XP: 0/0ToNext" in every language (05, 08). Cause: the demo
filled '@xp' before '@xpToNext', and GetX replaces '@xp' as a plain prefix. Present before the new locales (the English
string has the same placeholders). Fixed in example/lib/screens/game_demo_screen.dart (xpToNext first) with a regression
test; the screenshots here predate the fix.

Not checked: font scale 2x on this device; TalkBack (owner deferred); S24U and TECNO (not connected).
