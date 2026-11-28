# Pulse Maw three-beat prototype — Gines

Status: PLANNED. The one-cycle technical checkpoint remains verified and unchanged. This next checkpoint is a separate, opt-in prototype, on `dot/pulse-maw-three-beat`. Do not touch either `main`, canonical Map 04, normal campaign routing, saves, progression, or the one-cycle scene/evidence. No promotion or wider boss/character evolution is implied.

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
| Detailed scoped plan and pre-code Advisor review | READY |
| Implementation and named Godot regressions | NOT RUN |
| Genuine pack + real windowed visual evidence | NOT RUN |
| Independent exact review | NOT RUN |
| Human playability and production rollout | OUT OF SCOPE |
