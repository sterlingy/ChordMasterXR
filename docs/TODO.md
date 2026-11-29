# To do

Open bugs and requested changes. Longer-term limits are under "Known gaps" in
[README.md](../README.md).

## Open

All three need the hardware, so they're for you to try and report back.

- [ ] **Keyboard overlay on the Aura (build 3, `Y:\temp\ChordMasterXR-v0.2.0-build3.apk`):**
  calibrate by pressing two white keys, then play for a minute with "Self-correct
  the overlay while I play" on (Settings → Display). Does it land on the real
  keys and stay there, including at the far ends? `KeyboardFit.KEY_DIP` (7 mm)
  may need tuning if the overlay sits above or inside the keys.
- [ ] **Chord Defense inversion numbers on the headsets:** with build 3
  installed, check the pins show 1, 2, 3. They show in the desktop build and
  use the same 3D labels in XR, so the missing numbers were most likely an
  older build.
- [ ] **Web MIDI on a desktop browser:** with a MIDI keyboard plugged in,
  check the top bar names it and Rescan lists it.

## Done (v0.2.0 build 3, 2026-11-29)

- [x] **Grand staff engraving:** brace, 3.5-space gap, clefs sized and placed
  from their outlines (treble round G, bass arc on the top line, dots round F),
  both clefs aligned after the barline. Confirmed on the live web build.
- [x] **MIDI-assisted overlay calibration** (press two keys) and
  **self-correction while playing** (`scripts/xr/keyboard_fit.gd`). Needs the
  headset check above.
- [x] **Web builds load reliably after an update:** game files get per-build
  names (`tools/web/version_files.sh`).

## Done (v0.2.0 build 2, 2026-11-29)

- [x] **Web MIDI status (desktop browser):** the browser opens MIDI inputs
  asynchronously, but the app read the device list straight away (empty), so
  the status never showed the keyboard and the hot-plug check kept reopening.
  It now waits for the browser before reading the list (also on Rescan).
- [x] **Manual button:** **Manual ↗** on the right opens the user manual
  (`web/manual.html`, published with the web build).
- [x] **MIDI status always on the right**, in every mode.
- [x] **Version number in the interface:** next to the title on every
  platform, from `scripts/core/app_version.gd`.
- [x] **Inversions in Name It:** an **Inversions** toggle under the Mode
  dropdown.
- [x] **Song chords list** under the Mode dropdown.
- [x] **Song mode 3-way switch:** Timed / Wait for me / Play along.
- [x] **Always grand staff in Song mode (toggle).**
