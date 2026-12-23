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

## What to do

1. Fully quit Ghostty (Cmd+Q, not just closing windows) and reopen it.
2. Only if it recurs soon after a restart, consider adding an explicit CJK
   fallback such as `font-family = PingFang SC` after the primary font. That
   font exists only on macOS, and this config is shared with Linux and
   Windows, so check how Ghostty handles a missing family there before adding it.

Revisit after upgrading Ghostty: if the problem stops recurring, remove this note.
