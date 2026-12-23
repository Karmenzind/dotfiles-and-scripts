# Ghostty: wrong CJK glyphs after a long-running session

Version-scoped finding: Ghostty 1.4.0 on macOS, 2026-12-23.

## Symptom

Chinese text in Ghostty rendered as valid but wrong Han characters (for
example, a correct character followed by unrelated ones). It was not a byte
encoding problem: other terminals showed the same program output correctly,
and some characters in the same line were still right.

## Cause (inferred, not proven)

- `home_k/.config/ghostty/config.ghostty` sets only `font-family = Monaco Nerd Font`.
  That font has no CJK codepoints (checked with fontTools: 0 in U+4E00–U+9FFF),
  so every Han character comes from macOS system font fallback.
- The Ghostty process had been running for about a week. Fully quitting
  (Cmd+Q) and reopening fixed the rendering without any config change.
- This points to a corrupted glyph cache/atlas or a glyph-ID/font mismatch in
  the fallback path of a long-lived process. The unified log had no Ghostty
  font entries to confirm it.

## Recurrence and current fix

The problem came back within hours of the restart (same day, 2026-12-23), so
the config now lists an explicit CJK fallback after the primary font:

```
font-family = Monaco Nerd Font
font-family = PingFang SC
```

- PingFang SC is the family macOS CoreText itself picks for Han characters
  when the base font is Monaco (checked with `CTFontCreateForString`). iTerm2
  sets no separate non-ASCII font here, so it renders the same PingFang SC
  glyphs; the explicit entry keeps Ghostty's appearance unchanged.
- The config is also deployed on Linux and Windows, where PingFang SC does not
  exist. Ghostty 1.4.0 handles a missing family by logging
  `font-family ... not found` and skipping it (`src/font/SharedGridSet.zig`),
  so it is safe to keep in the shared file.
- After changing fonts, fully quit Ghostty (Cmd+Q) and reopen it, so no corrupted
  glyph cache from the old process survives (whether a config reload alone
  rebuilds it was not tested).

If wrong glyphs still appear with the explicit fallback, the cause is not the
automatic fallback path; collect the Ghostty version and a reproduction before
changing anything else.

Revisit after upgrading Ghostty: if automatic fallback becomes reliable, the
explicit entry can stay (it matches the system choice) but this note should be
trimmed.
