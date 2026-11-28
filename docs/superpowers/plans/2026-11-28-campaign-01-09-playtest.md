# Gines Campaign 01–09: continuity and first-run playtest

Status: WORKING. Scope approved for normal continuous play and a separate end-user playthrough. Base: asset refresh PR #7 exact `99d307004f0746428547003487cb7837dbb04fab`. Keep the Pulse Maw prototypes and both main branches unchanged.

## Baseline and product question

Default executable opens the stock title menu. Inspect what a player sees when starting, including Campaign, New Game, Continue, and Map Select. Existing source has a Campaign path; neither its existence in source nor an autoplay pass proves an uninterrupted first run. Do not silently rewire saving or use a destructive save reset outside an empty isolated profile.

## Work and verification

1. Open the normal menu in a clean isolated Godot profile. With standard UI and ordinary keyboard input, choose the visible continuous-campaign path. Aim to complete every existing boss or ordinary progression requirement in order, Maps 01–09, in a single process, with no dev menu, direct scene/map flags, test assertions as play controls, autoplay, save injections or restart between maps. Keep a checkpoint log of transitions reached and issues; do not infer unseen transitions.
2. Confirm one ordinary loss/shelter retry and pause/resume/restart safely in an engineering pass; these must not advance, clean-reset the whole campaign, or strand controls. After Map 09, confirm the visible ending/signpost and return-to-menu interaction. Report exact paths and any progression, balancing, or discoverability blockers separately.
3. Reproduce and fix only genuine continuity or discoverability problems. Prefer small non-destructive UI/UX or transition fixes, not core balance or save-format redesign. Rerun focused controls and existing Map 04/M5/campaign regressions as secondary evidence. Record exact tested commit/engine/input and genuine screenshots where useful.
4. After engineering candidate readiness, a fresh EndUser Advisor who did not write or inspect implementation does a blind pass from the title on the exact graphical build, using only controls and instructions available to a new player. Record furthest legitimately completed map, time/retries and ease of discovering entry/next steps; report partial play without labeling an autoplay/headless run as end-user completion.

| Gate | Status |
|---|---|
| Baseline audit and pre-code plan review | READY |
| Demonstrated engineering continuity through normal UI | IN PROGRESS |
| Focused changes and regression review, if needed | NOT RUN |
| Independent fresh end-user play from the title | NOT RUN |
