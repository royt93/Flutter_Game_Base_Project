FEAT-222 device check, 2026-12-08, TECNO KJ7 (Android 14, 1080x2436).
Build: example debug APK from commit afbc39b4 (tag v0.12.0), app data cleared first.
Steps: fresh launch (opens in English), Settings > Language shows EN VI ES PT ID TH JA,
selected TH then JA, then repeated both with system font_scale 2.0
(font_scale restored to its previous 1.15 afterwards).
Screens: 01 English default, 02 language picker, 03 Thai, 04 Japanese, 05 Japanese at 2x, 06 Thai at 2x.
Result: Thai and Japanese render with the system fallback font (Baloo2 has no such glyphs);
no missing-glyph boxes, no clipped Thai tone marks, no overflow on the Settings screen.
Long Thai labels at 2x are shortened with an ellipsis instead of overflowing.
Does NOT prove: Settings was the only screen checked (Home, hub, shop, games not reviewed),
translation quality (machine-written, no native review), the Thai/Japanese text inside Flame games.
Not run on the S24U (not connected). Another project's app was on screen; it was only sent to the background.
