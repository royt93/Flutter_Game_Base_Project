New widgets + Thai in games, device check, 2026-12-08, TECNO KJ7 (Android 14, 1080x2436).
Build: example debug APK from commit afbc39b4 (tag v0.12.0). App language was Thai (saved from the earlier locale check).
Another project's app was on screen first; it was only sent to the background.

Checked and looked right:
- Home, Mini-games hub and Match-3 Lite in Thai: all labels render with the system fallback font, no missing-glyph boxes, no overflow (screens 11, 13, 14).
- FeedbackSheet (Widget Kit): opens with the attach-diagnostics switch OFF and Send disabled while empty; with the soft keyboard open the whole form, including Send, stays visible (41); the demo's first send fails with a retry message and keeps the typed text (42); the second send succeeds, the sheet closes and "Last: bug: Love the game" is shown (43).
- DialogueBox: typed line, tap advances to the question, two choices appear, tapping "River road" records "Chosen: River road" (50, 52, 55, 56).
- StepProgressIndicator and PodiumWidget render correctly (podium 2-1-3 with glow on first place).

Found and fixed: in the PodiumWidget demo the avatar letters (M/N/O) sat in the top-left corner of the circle because the demo passed a bare Text; the demo now centres it (example only, the widget is unchanged).

Not checked (by owner decision or not reached): TalkBack / screen reader (owner said skip, defer); Thai/Japanese inside the Flame game screens (Classic Flame demo and Sprite Arena were not opened, only Match-3); the S24U (not connected); translation quality (machine-written).
