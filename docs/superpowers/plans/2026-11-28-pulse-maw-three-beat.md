# Pulse Maw three-beat prototype — Gines

Status: PASS (isolated technical and rendered checkpoint only). The one-cycle technical checkpoint remains verified and unchanged. This next checkpoint is a separate, opt-in prototype, on `dot/pulse-maw-three-beat`. Do not touch either `main`, canonical Map 04, normal campaign routing, saves, progression, or the one-cycle scene/evidence. No promotion or wider boss/character evolution is implied.

## Contract
- The game clock owns READY (0.40 s) → [WARN (0.80 s) → BEAT (0.20 s)] ×3 → INHALE (1.40 s) → READY. Each WARN independently locks its center at entry and preserves it through its own BEAT. The 120 px danger radius and stock in-range/invulnerability/energy/cooldown behavior remain. Each BEAT evaluates exactly once and plays at most one cue; being outside or invulnerable is not a successful hit. Stock Burst can affect the target only during inhale and at most once per window.
- Make each step readable without color or audio: distinct silhouettes, ordinal marks and matching WARN/BEAT shapes that do not imply a different hitbox; an unmistakably exposed core for INHALE. Preserve the full 120 px outline even after the 0.667 s visual strip ends. Preserve pause/retry across intermediate beats, stop stale cues, and keep the demo route bounded.
- Reuse the genuine native pack first: source `259c4852a38607572d60a8c054b438804e4b50f7`, [CI artifact #15272624188](https://github.com/rua-den/assets-creator/actions/runs/46170672659/artifacts/15272624188), inner ZIP SHA-256 `3e7be948132afecb120e8eeb21454a008f3c46a44f569c31673d6603fc2ea47c`. Check provenance, exact pinned bytes/files and real Godot import; no runtime download, schema change or extra provider. New native art requires a demonstrated gap and separate regeneration/atomic updated pin.
- Output must include actual 960×540 Godot warning/impact/inhale frames, ideally short clip when available, showing the direction-changing input demo with three dodges and one accepted Burst. Provide meaningful one-cycle versus three-beat form comparison at the same capture scale. Render-only rerun may use unchanged, verified game logic and pinned pack; it must be marked visual review only, not a gameplay PASS. If gameplay or asset contract changes, rerun the named tests and windowed render.

## Gines work
1. Add an opt-in entry or mode for three beats. Preserve untouched one-cycle source and regress it alongside Map 04, M5 verdict and campaign. Isolate configuration, scene state, presentation and verification from canonical maps.
2. Assert chronological READY/WARN₁/BEAT₁/WARN₂/BEAT₂/WARN₃/BEAT₃/INHALE/READY, no early inhale, three independently sampled and then fixed centers, edge/outside and stock invulnerability behavior, per-beat plus aggregate evaluations/cues, stock Burst in-range/energy/cooldown rules, and retry/pause during intermediate beats. Deliberately reject a bad pack and run with real actors. Verify bounded demo movement with direction changes.
3. Keep a separate true-window render entry, reusable with unchanged logic and pack. Capture late WARN for each beat plus each impact and inhale; compare baseline form; reject empty/identical/wrong-provenance images. Independent Advisor signs off exact source and rendered output before the technical checkpoint can be marked PASS.

## Status gates
| Gate | State |
|---|---|
| Detailed scoped plan and pre-code Advisor review | PASS |
| Implementation and named Godot regressions | PASS |
| Genuine pack + real windowed visual evidence | PASS |
| Independent exact review | PASS |
| Human playability and production rollout | OUT OF SCOPE |

## Verified evidence (isolated technical scope)

- [Exact Gines Godot 4.7.2 run](https://github.com/rua-den/gines/actions/runs/46175275818) and [windowed artifact 15274984877](https://github.com/rua-den/gines/actions/runs/46175275818/artifacts/15274984877), implementation `921fbf75023495d2f8eab553c9a6aee3820c00bf`. Exact unchanged seed-1 Assets pin verifies and imports; no new asset generation or binary change required.
- Full check: 15/15 three-beat and 9/9 original, Map 04, M5 verdict and campaign regression. The deliberate extra cue mutation failed. Actual windowed Xvfb captures: three re-rendered one-cycle frames (byte identical to the older evidence) and seven new 960×540 frames. WARN at 0.750 s locks the same respective center through BEAT. Crested, Forked, Trident and exposed core readable in grayscale. Scripted normal controller inputs dodged all three and landed one stock Burst.
- Independent Advisor verified the exact SHA, PNG checksums/provenance, normal gates and visual readability. No runner MP4 available. The scene uses Dummy audio for automated verification, not a listening or human playtest. No canonical changes or merge, and no claim about the separate human-facing Campaign 01–09 test.
