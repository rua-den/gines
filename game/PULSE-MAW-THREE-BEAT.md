# Pulse Maw three-beat prototype

Independent dev scene. It doesn't enter or update the canonical campaign or the approved one-cycle demo. This changes the boss shell silhouette, not the player's evolution.

- **Crested → Forked → Trident:** three numbered warnings, each with its own position lock. The forms have one tall fin, two angled vanes, then three square tips. Every warning uses the existing native strip and the same persistent 120 px danger outline.
- **Inhale:** after the third impact, the shell opens and the core becomes vulnerable for 1.40 s. The existing Burst uses its stock energy, cooldown, and range. The core accepts one hit per window.

## Play

Install the unchanged Assets Creator archive into a fresh Godot project checkout, then launch the scene:

```sh
pack=docs/pulse-maw-evidence/pulse_maw_pilot
python3 tools/install_pulse_maw_pack.py "$pack.zip" "$pack.lock.json" --project game
godot --headless --audio-driver Dummy --path game --import
godot --path game res://scenes/pulse_maw_three_beat.tscn
```

Swim with WASD/arrows, burst with **J**, pause with **P** or **Esc**, retry with **R**. If the verified pack is already installed, do not reinstall over it. Test the actual current scene headlessly using `godot --headless --audio-driver Dummy --path game --fixed-fps 60 --script res://tests/pulse_maw_three_check.gd`.

## Full verification and visual-only reruns

Run on Linux with Godot 4.7.2 and Xvfb from the exact committed Gines revision. Use a fresh checkout for the command; it installs the verified archive into a temporary copy and does not download or regenerate it. The output folder must be empty:

```sh
bash tools/verify_pulse_maw_three.sh full /path/to/godot /tmp/three-beat-evidence
bash tools/verify_pulse_maw_three.sh render-only /path/to/godot /tmp/three-beat-visual <full-reviewed-and-verified-SHA>
```

- **Full** verifies the pinned ZIP and manifest, imports in Godot, runs the three-beat, one-cycle, Map04, M5 verdict and campaign regressions, then renders both real scenes. The branch workflow runs this mode.
- **Render-only** reuses the exact reviewed game revision and approved pack. It skips the gameplay suite but still validates and imports the assets and executes the actual capture route. It reports visual evidence only. Changed game logic or assets need the full gate.
- The raw captures are 960×540. The contextual one-cycle baseline runs its unchanged harness. The three-beat demo actually swims right/down/left, dodges all three impacts and lands one stock Burst. Late warning screenshots (~0.75 s) require the generated strip to have stopped before impact. The inhale comparison shows equivalent vulnerable states at different elapsed times (no fake image replacement). When ffmpeg is available, the output also includes side-by-side comparisons (left is one-cycle), a grayscale form sheet and a silent clip.
- No capture or passing CI here is human feel, a Windows build, canonical Map04 integration, or wider production rollout.
