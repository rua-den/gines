# Campaign 01–09: distinct encounters and earned abilities

Status: IN PROGRESS (Map04–06 boss engineering gates PASS; later encounters and abilities remain open). Experimental runtime content on an isolated branch, not approved art, design promotion, a production milestone, or a main merge. Preserve the previously independently played 01→09 route and its centered ending. Base: 11364682caa1dd4f32bf42a9188a441564d93784.

## Runtime inventory
| Map | Boss now | Upgrade now | Work order |
| --- | --- | --- | --- |
| 01–02 | Predator stand-ins | Real movement/feeding | Follow-up: distinct Drifter/Splitter; keep onboarding |
| 03 | Rot Bloom, implemented | Spike burst, implemented | Regression only |
| 04 | Pulse Maw, integrated | Energy, implemented | A: runtime engineering PASS; owner feel OPEN |
| 05 | Vine Lash, integrated | Dash placeholder | B1: boss runtime engineering PASS; optional dash OPEN |
| 06 | Gnawer, integrated | Limbs placeholder | B2: boss runtime engineering PASS; optional limb actions OPEN |
| 07 | Sentinel, integrated | Coordination/veil placeholders | B3: boss runtime engineering PASS; optional upgrades OPEN |
| 08 | Bloom fallback | Mastery placeholder | B: Overgrowth constriction, then optional mastery |
| 09 | Distinct two-phase Convergence | Integration placeholder | Follow-up: validate integration, don't imply birth cinematic |

## Phase A: Map04 Pulse Maw
- [x] Add red regression at normal Map04 scene: boss has its own mode/identity, three independently locked zones, hit only inside the shown zone, damageable only in the inhale, reset repeats from beat one.
- [x] Use approved-for-experiment three-beat mechanics (0.40 s ready; three 0.80 s warnings / 0.20 s hits; 1.40 s inhale, radius 120). Render readable count, locked location, and open core in the actual arena; make the J prompt and energy meter truthful. Adapt rather than running a separate pilot scene. Show before/after with the native app when available.
- [x] Use real burst, real boss defeat signal and stock shelter/campaign path. An optional movement ability is never mandatory. Preserve Rot Bloom and Convergence. Keep canonical/runtime JSON mirrored and whitelist honest, only after executable runtime.
- [x] Run affected checks, all headless regressions, and a normal title→01…09 route without autoplay/warp. Independently replay actual keyboard events; distinguish exact scope from earlier blind campaign proof. Strong independent source review before marking any gate passed.

### Phase A observed results — engineering PASS
- Actual stage no longer relies on the physical-gate branch to bind its player. A genuine KO restores the evolved player and clears any pending hit. Focused regression brackets the radius at 119, 120, 120.5 and 155 px.
- Native Godot 4.7.2 (X11/OpenGL compatibility) verified 960×540 and 1280×800. Normal WASD/E/J play reached the real stage, escaped 9 locked impacts at full health, and hit the boss with six ordinary bursts. Captures include all three shells, a locked impact, inhale and completion. The on-screen cost/readiness copy no longer implies an out-of-range or uncharged J will hit.
- Strong independent source review approved engineering; separately replayed title→01–09→title with stock keyboard events and intact seeded save. Standalone Map04 and campaign demos PASS; the zero-energy case fails with the intended named reason. Earlier autoplay regression is fixed; demo steering is separate from live mechanics.

## Phase B: Map05–08
Each boss should demand a different readable dodge and still admit the earlier spike burst, without new skills becoming keys. Plan/red/test/review per boss before integration. Add earned abilities separately; no fictional grants or names in player UI, preserve documented fallbacks until proven real. No new currency, save schema, published art, or dependencies.

### Phase B1: Vine Lash — engineering PASS
- [x] Red stage identity test failed on Bloom; true Map05 spawns the bound Vine Lash. Canonical/runtime map data remain byte-identical. The boss is implemented while the stage is partial (dash remains planned).
- [x] Exact lane is 320×68 at the boss, clearly marked during 0.8 s windup and live for 0.2 s. Ordinary vertical swim escapes it; ordinary J works in 1.2 s recoil. The visible lane takes at most one hit even if the swimmer enters after onset; sheltered or unevolved players cannot be hit. Boss goes visually inert after defeat.
- [x] Red late-entry fixture failed before the fix, then independent exact fixture and 17/17 Vine checks passed, including lethal hit→shelter and no leftover lane. Best response remains earlier movement and J; no new input is required.
- [x] Exact combined tree `aa77943c0593c9a5e1423eb14afad76baa3e3b67`: 26/26 Godot checks. Independent fresh/seeded normal keyboard replays completed 01→09→title and left save bytes unchanged. Both standalone demos passed, with the expected negative zero-energy result. Real app window at 960×540 and 1280×800 shows the lane, then open core, then inert boss; the keyboard-driven playback actually dodged, hit with six Js and cleared the map for both.
- [ ] Blind end-user/owner feel and Windows windowed verification of this new content remain open; the earlier blind playthrough proved the preceding route build, not these two bosses. PowerShell is not installed on the verification host; the corresponding canonical/runtime byte-equality and runtime-status checks ran in Godot, not as a claim that the PowerShell validator ran.

### Phase B2: Gnawer — engineering PASS
- [x] Standalone experimental burrow, visible committed bite ellipse and 1.3 s exposed underside; standalone 18/18, standalone validated before wiring into the campaign.
- [x] Normal Map06 scene: RED on Bloom, then wire the Gnawer to the actual player and stock defeat/retry without relying on a physical gate. Match canonical/runtime JSON bytes and whitelist. Keep Map06 partial: run, jump and limb strike stay planned; no gate, save or input scheme changes.
- [x] Prove the 0.8 s burrow and committed bite with ellipse bounds, under/above ordinary movement escape, an honest recoil hint, and 1.3 s return-burst window. Confirm a genuinely fatal bite sends the player to shelter with evolution and no stale tell; finish only once after six real bursts.
- [x] Verify existing Map06 tests and standalone demo (including expected zero-energy failure), full Godot regression, normal scripted 01→09→title with untouched save, and exact desktop render/keyboard play in Map06. Seek independent source review. Keep blind player and Windows feel separate.
- Exact gameplay tree `a436908f3ab0e82260a86dac1ac9244be7b4400b` passed 27/27 Godot check scripts; focused Map06 19/19, standalone Gnawer 18/18, independent geometry/retry 19/19. Scripted user inputs cleared all nine maps from title and returned to title at 960×540 and 1280×800, using both empty and seeded saves with bytes unchanged. No debug warp or demo state in this playthrough. Normal native Map06 at both sizes captured the committed bite ellipse, visibly opened underside and defeat after six J inputs. Standalone demo PASS; zero-energy FAIL for expected named reason. Windows, blind player/owner playtest and PowerShell validator were not run.
- [ ] Follow with Overgrowth (Map08), then real optional abilities and a fresh blind 01→09 playthrough. Do not mark any upcoming phase passed on the standalone prototype.

### Phase B3: Sentinel (Map07) — engineering PASS
- Scope: replace only Map07's Bloom placeholder with a distinct lock-on beam enemy, keeping the existing Map07 route, slabs, inert `sensor_tripwire_band`, checkpoint, shelter retry, six-hit ordinary burst contract and placeholder upgrades. Do not implement glide, double jump or chemical veil, turn the sensor slab into a hazard, or alter other maps.
- Implemented prototype loop: outside its engagement radius the Sentinel remains idle; when the evolved player approaches it announces a warning and snapshots the player's position. The warning line and damaging beam use one bounded segment, clipped at the first real layer-2 obstacle. The warning does not retarget after lock. On fire the beam damages once only if the player's actual collision-circle extent intersects that clipped segment; then a 1.5 s exposed iris accepts ordinary J bursts. Keep a named phase hint for each state and a distinct procedural eye/antenna silhouette.
- TDD checks before production code: Map07 stage spawns Sentinel rather than Bloom placeholder; lock remains fixed after player movement; the `(1740,180)→(1600,720)` geometry clips at `Slab4`; the clear line around the slab can reach the target; exact segment-distance math clamps projection to the finite endpoints (no infinite-ray/backside hits); one fire can deal at most one hit; exposure accepts burst damage; shelter reset clears beam/lock/phase and restores health. Preserve route-evidence checks for the upper ledge and inert sensor band.
- [x] Exact gameplay tree `21944e2a76ddabffed05a65dbebfffb217995410`: independent source and 26/26 actual-stage geometry/retry checks; 257/257 exact beam endpoints hit and 257/257 just-beyond points missed. Focused Map07 21/21 (including charged and uncharged J cues); full 27/27 Godot scripts on gameplay and again after the test-only assertion update. Canonical and runtime JSON agree; optional skills stay placeholders.
- [x] Normal Map07 autopilot: six bursts, health zero and completion PASS. Zero-energy negative control reported the intended named `burst-inside` failure. The demo planner is separate from normal controls.
- [x] Ordinary `InputEventKey` from title through maps 01–09 and back to title, fresh 960×540 and seeded 1280×800, no warp/debug/demo flags and saved bytes unchanged. Actual OpenGL windows at both sizes captured the locked warning, fired segment cut short at Slab4, exposed iris and quiet defeat after six ordinary J hits. The route physically reaches cover; it verifies a hit would have occurred without the wall. Normal steering dodges the committed shot. Pause preserved the locked beam for 75 physics frames. Windows, the PowerShell validator and blind/owner feel were not verified.
- [ ] Map08 Overgrowth is next. Preserve the low route and its evolution-open membrane: boss x=1840 and membrane near face x=1700 make ordinary 130 px J unreachable if the gate only opens after victory. Verify by ordinary E, swimming through, J during exposed core, and transition to Map09. Keep the cinematic and mastery grants separate.

## Follow-up
Drifter/Splitter and Map09 integration remain explicit follow-up; no rework to Map03 or birth. Windows feel and player/owner gameplay approval are separate from engineering tests. No assumption that a pre-existing pilot or green test verifies campaign gameplay.
