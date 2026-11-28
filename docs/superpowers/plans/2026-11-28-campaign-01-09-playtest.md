# Gines Campaign 01–09: continuity and first-run playtest

Status: PASS for continuous progression and the verified ending layout. Scope approved for normal continuous play and a separate end-user playthrough. Base: asset refresh PR #7 exact `99d307004f0746428547003487cb7837dbb04fab`. Keep the Pulse Maw prototypes and both main branches unchanged.

## Baseline and product question

Default executable opens the stock title menu. Inspect what a player sees when starting, including Campaign, New Game, Continue, and Map Select. Existing source has a Campaign path; neither its existence in source nor an autoplay pass proves an uninterrupted first run. Do not silently rewire saving or use a destructive save reset outside an empty isolated profile.

## Work and verification

1. Open the normal menu in a clean isolated Godot profile. With standard UI and ordinary keyboard input, choose the visible continuous-campaign path. Aim to complete every existing boss or ordinary progression requirement in order, Maps 01–09, in a single process, with no dev menu, direct scene/map flags, test assertions as play controls, autoplay, save injections or restart between maps. Keep a checkpoint log of transitions reached and issues; do not infer unseen transitions.
2. Confirm one ordinary loss/shelter retry and pause/resume/restart safely in an engineering pass; these must not advance, clean-reset the whole campaign, or strand controls. After Map 09, confirm the visible ending/signpost and return-to-menu interaction. Report exact paths and any progression, balancing, or discoverability blockers separately.
3. Reproduce and fix only genuine continuity or discoverability problems. Prefer small non-destructive UI/UX or transition fixes, not core balance or save-format redesign. Rerun focused controls and existing Map 04/M5/campaign regressions as secondary evidence. Record exact tested commit/engine/input and genuine screenshots where useful.
4. After engineering candidate readiness, a fresh EndUser Advisor who did not write or inspect implementation does a blind pass from the title on the exact graphical build, using only controls and instructions available to a new player. Record furthest legitimately completed map, time/retries and ease of discovering entry/next steps; report partial play without labeling an autoplay/headless run as end-user completion.

| Gate | Status |
|---|---|
| Baseline audit and pre-code plan review | PASS |
| Engineering continuity through normal input | PASS |
| Evolution, menu and campaign objective fixes and source review | PASS |
| Independent fresh end-user play from the title | PASS (V2 gameplay) |
| Ending visibility and return-to-title retest | PASS (V3 layout only) |

## Verified results and limits

- **Baseline:** the default title previously highlighted a reset/Map Select route rather than the continuous Campaign. Under the real visible Campaign, collecting three motes and pressing E in the first alcove left evolution and its gate locked despite the hint. A normal, distinct E/Space press now uses the existing evolution rules; held absorption, costs, and outside/dead/pause guards remain. Independent old-code mutation reproduced the failure.
- **V2 `178faf7b5e3727d5cd6797e22e4566e0adaaf48e`:** Campaign (Maps 01–09) is highlighted from the title. The reset confirmation explicitly names what happens and other menu actions retain their routes. The first two campaign maps show actual Predator HP, J guidance, and a shelter notice only on death; no changes to damage, difficulty, progression or saves. All 25 Godot checks passed and a separate ordinary-key engineering probe finished all nine on a fresh and an unchanged preexisting save.
- **Fresh graphical EndUser V2:** a separate AI with no source/test access played through the visible menu and genuine boss wins 01→09 in order in one Godot process. Three normal shelter returns on Map 01, one on Map 02, no observed deaths 03–09, no debug, skips, assisted route, or process restart. Map 09's ending appears and E returns to title. The panel was genuinely clipped at 960×540; this issue was not marked pass at V2.
- **V3 `ae69cf605872dd46376a502a229ffb105bc7800a`:** ending-only centering and visible `E / Space — return to title`, without changing any campaign stage, transition timing, gameplay, saves or return bindings. Full 25 checks and two ordinary-key all-nine engineering runs passed again; independent source/engine tests and separate native rendered layout check verified the whole screen and actual E/Space return at 960×540 and 1280×800; J does not return. Native check deliberately isolated the actual ending scene rather than claiming a second V3 blind 9-map run.
- **Still open:** the fresh Advisor saw shared Bloom boss loops and explicitly provisional fallback bosses/skills in later maps. This verifies uninterrupted progression and the repaired first-run/ending UI, not nine unique finished encounters, human play balance, campaign save/resume, Windows, or a merge to `main`.
