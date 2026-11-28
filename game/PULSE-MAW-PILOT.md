# Pulse Maw one-cycle pilot

This is an opt-in gameplay proof, not a campaign scene. It does not alter Map 04, the JSON map definition, saves, or the campaign route. The pilot requires the authentic `pulse_maw_pilot` Rust-generated asset bundle and rejects missing or modified files.

Install the verified archive without nesting its paths: extract `manifest.json` from the ZIP root to `game/assets/genesis/pulse_maw/manifest.json`; extract the three `assets/genesis/pulse_maw/...` entries relative to `game/`, so the final `.png`, `.tres`, and `.wav` sit beside that copied manifest. Then open/import the Godot project once so texture/audio import metadata is generated.

## Run

From repository root, after importing the genuine bundle into `game/assets/genesis/pulse_maw/` (including `manifest.json`):

```sh
godot --path game res://scenes/pulse_maw_pilot.tscn
```

Move with WASD/arrows inside the pilot's camera-safe bounds, press **J** for the existing spike burst, **P** to pause, and **R** to retry. Dodge the locked amber ring before the BEAT; the target accepts one hit during the green INHALE window. The warning remains legible without audio or color perception: its text, crosshair and ring outline carry the state. The pilot-only soft bounds do not affect Map 04 geometry.

## Focused gate

```sh
godot --headless --audio-driver Dummy --path game \
  --script res://tests/pulse_maw_pilot_check.gd
```

The result must include `PULSE_MAW_PILOT RESULT: PASS`. It covers strict pack import and a deliberate missing-pack negative, center locking, the outside-radius negative, one beat evaluation, damage gating and retry/pause state. Test output’s `[PULSE_MAW][PHASE]` markers are stable hooks for rendered frame/clip capture.

Defaults are proposed pilot values: 0.80 s WARN, 0.20 s BEAT, 1.40 s INHALE, 0.40 s READY and 120 px hit radius. A successful code/test gate is not a human-feel or production-completion claim.

## Hosted render evidence

The dedicated push-triggered workflow runs only on `dot/pulse-maw-pilot`. After the exact native Assets Creator run is independently verified, place the unchanged archive at `docs/pulse-maw-evidence/pulse_maw_pilot.zip`. Beside it, create `pulse_maw_pilot.lock.json` with the real run's `source_run_id` (integer), `generator_commit` (40 hex), and independently verified `archive_sha256` (64 hex). Do not create a lock from a synthetic fixture. The locked archive is the provenance input; the workflow does not need cross-repo credentials.

The runner checks the pinned archive and exact manifest/file bytes before import, then runs the pilot, Map04, M5 verdict, and campaign checks in parallel. Only after those pass does Godot render the same scene with the existing demo-input interface under Xvfb at 960×540. The evidence artifact contains WARN after its strip has finished (at about 0.75 s, before BEAT), BEAT, and INHALE, the exact source lock and Gines/engine revisions, and a short silent clip when encoding is available. This is automated evidence of one dodge and one accepted burst, not a human playtest, Windows proof, or a comparison against the unfinished canonical Map04 boss.
