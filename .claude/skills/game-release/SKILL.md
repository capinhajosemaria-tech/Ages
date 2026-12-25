---
name: game-release
description: Finish a round of STRATA and ship it as a Windows .exe. Use at the end of a round, or when José asks for a new version, build or zip.
---
STRATA's own steps, gathered from past rounds.

1. **Version** `0.<milestone>.<round>` in three places: `config/version` in `game/project.godot` (with "Alpha "), `file_version` and `product_version` in `game/export_presets.cfg`.
2. **Documents**: an entry on top of `CHANGELOG.md` in plain words for a player (say if old saves don't open), ticks in `BACKLOG.md`, `DESIGN.md` and the base document if a rule changed, `CLAUDE.md` only if the layout or a tool changed.
3. **Check**: skill `godot-test`, everything, ending in ALL PASS. Interface or 3D changed: look at the pictures too.
4. **Export** (the `tester` agent can do it). It needs the 4.7.2 export templates; only `windows_debug_x86_64.exe` and `windows_release_x86_64.exe` have to be in `~/.local/share/godot/export_templates/4.7.2.stable/`.
   ```
   mkdir -p build/windows
   godot --headless --path game --export-release "Windows Desktop" ../build/windows/Strata.exe
   ```
   Read the log: the export can print errors and still leave a file.
5. **The .exe is not the project.** `DirAccess` finds nothing inside it and `tests/` is left out: in 0.1 to 0.2.9 no sound was ever heard for that reason. New folders of resources are listed with `ResourceLoader.list_directory`. Say plainly that Windows itself was not tried here.
6. **Zip** holding only `Strata.exe`, named `Strata-Alpha-<version>-windows.zip`, into `/mnt/project-files/builds/`. Never write over an older version. Compare the size with the last one: much smaller means something was left out.
7. **Pull request**, then tell José in Portuguese: what is new in 3–5 lines, the zip, and what to try first.
