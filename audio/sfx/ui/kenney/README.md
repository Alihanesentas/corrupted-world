# Kenney set (12.18)

Kenney's CC0 versions of the teaching chapter interface sounds go here, renamed to the same role
names as `../gen/` so `audio/ui_sfx.gd` can switch between the two sets
(`UiSfx.use_set(&"kenney")`, or change `DEFAULT_SET`). A role missing here plays the gen sound.

| Role file | Kenney pack | Planned source file |
|---|---|---|
| `key_1.ogg` … `key_3.ogg` | Interface Sounds | `click_001` … `click_003` |
| `ok.ogg` | Interface Sounds | `confirmation_001` |
| `error.ogg` | Interface Sounds | `error_001` |
| `open.ogg` / `close.ogg` | Interface Sounds | `open_001` / `close_001` |
| `toggle_1.ogg`, `toggle_2.ogg` | Interface Sounds | `toggle_001`, `switch_001` |
| `ping.ogg` | Digital Audio | `pepSound1` |
| `glitch.ogg` | Interface Sounds | `glitch_001` |

Source names are checked when the packs are opened; a renamed file is swapped for its nearest
match. Every file added here gets a row in `assets/CREDITS.md` (Kenney, CC0 1.0).
