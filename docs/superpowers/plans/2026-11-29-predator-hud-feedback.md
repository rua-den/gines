# Predator Range and Readiness Feedback

## Scope

For the campaign fallback Predator on Map01 and Map02 only, replace the vague
`J: Burst when close` hint with truthful, live HUD feedback. Derive the state
from the existing radial `PlayerController.BURST_RANGE` and `player.can_attack()`.
Leave the closed-gate/evolution guide first, so the burst hint does not appear
before the player has evolved. Leave every attack, cooldown, energy, damage,
enemy, save, and other-boss rule untouched.

## Implementation steps

1. Add a regression check that runs the real MapStage HUD update and demonstrates
   it currently fails to distinguish out-of-range, ready/in-range, and
   in-range/not-ready states. Include exactly-at-range, low-energy, and an
   out-of-scope non-early map case.
2. Add a small HUD-only status helper used only for campaign Map01/02 Predator
   encounters. State order: out of range; in range and `can_attack()`; in range
   but `can_attack()` false. Say `Press J` only in the ready state; use neutral
   recovery wording for other unavailable cases.
3. Run focused regression tests, then the project verifier and a real
   menu-to-Campaign HUD/keyboard replay if the installed platform permits.
4. Freeze the exact tested candidate and request independent review. Do not
   push, open a PR, or merge from this task.

## Acceptance criteria

- Map01 and Map02 campaign HUD says to close distance when outside the existing
  burst radius, says `Press J` when within range and `can_attack()` is true, and
  says burst is not ready when within range but `can_attack()` is false.
- At the exact 130 px boundary, status is in range (matching the attack rule).
- Low energy and cooldown both remain not-ready; feedback never claims readiness.
- Gate-closed/evolution text remains unchanged. No different map/boss status is
  changed.
- Focused and full supported automated checks pass. No mechanics or save edits.

## Engineering verification: PASS

- Exact gameplay candidate `b2d508a1985a916ab974113da945eb371853f9a5` (tree `023b8bc7cebf8e9b7fff39dbb2ae58163f8aeca5`). The old hint stayed static through all three live states. The new scoped regression and the full Godot suite (28/28) passed. Independent review checked inclusive range (including diagonal), out-of-range priority, real cooldown/energy refusal, unchanged non-campaign hint and later bosses.
- Two real Linux OpenGL window replays (960×540 and 1280×800) used ordinary keyboard events from title through Campaign Map01 and Map02. No injected positions, energy, evolution or enemy changes in these replays. Both maps showed outside range, ready and recharging, and took two actual J hits to defeat. Captured all three states at both sizes.
- The separate deterministic campaign demo passed all nine stages. These results do not establish a new blind human-style clear, Windows appearance, or owner balance. No enemy, input, attack timings, save or difficulty changes.
