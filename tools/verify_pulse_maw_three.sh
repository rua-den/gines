#!/usr/bin/env bash
# Gines three-beat evidence. Original one-cycle proof and pack stay unchanged.
set -euo pipefail

die() { echo "PULSE_THREE_VERIFY_FAIL: $*" >&2; exit 1; }
usage() { die 'usage: verify_pulse_maw_three.sh full GODOT OUTPUT or render-only GODOT OUTPUT PREVIOUSLY_TESTED_FULL_SHA'; }
[[ $# -ge 3 && $# -le 4 ]] || usage
mode=$1
godot=$(command -v "$2") || die "Godot not found: $2"
[[ "$godot" = /* ]] || godot=$(realpath "$godot")
root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
cd "$root"
rev=$(git rev-parse HEAD)
baseline=ff43d90bb3b3860e0fd208ef1f106c2993052b89
case "$mode" in
  full) [[ $# == 3 ]] || usage ;;
  render-only)
    [[ $# == 4 && "$4" == "$rev" ]] || die 'visual review requires the exact previously checked game revision'
    ;;
  *) usage ;;
esac
git diff --quiet HEAD -- game docs/maps docs/pulse-maw-evidence tools .github/workflows ||
  die 'evidence must describe the exact committed game, map, pack and verification files'
[[ -z "$(git ls-files --others --exclude-standard -- game docs/maps docs/pulse-maw-evidence tools .github/workflows)" ]] ||
  die 'evidence cannot include untracked game, map, pack or verification files'
git merge-base --is-ancestor "$baseline" "$rev" || die 'fetch the exact reviewed one-cycle baseline'
git diff --quiet "$baseline" "$rev" -- docs/pulse-maw-evidence game/scenes/pulse_maw_pilot.tscn \
  game/scripts/pulse_maw_pilot.gd game/scripts/pulse_maw_target.gd game/tests/pulse_maw_capture.gd ||
  die 'one-cycle comparison sources and native pack must be byte-identical to the reviewed baseline'
command -v xvfb-run >/dev/null || die 'xvfb-run is required for actual rendered evidence'
mkdir -p "$3"
out=$(realpath "$3")
[[ -z "$(find "$out" -mindepth 1 -maxdepth 1 -print -quit)" ]] || die 'output folder must be empty'
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
mkdir -p "$scratch/game" "$out/three-beat" "$out/one-cycle"
# Use the exact committed tree, with no editor state or locally installed pack.
git archive "$rev" game docs/maps | tar -C "$scratch" -xf -
pack=docs/pulse-maw-evidence/pulse_maw_pilot
python3 tools/install_pulse_maw_pack.py "$pack.zip" "$pack.lock.json" --project "$scratch/game" | tee "$out/archive.log"
cp "$pack.lock.json" "$out/source-pack.json"
printf '%s\n' "$rev" > "$out/gines-commit.txt"
printf '%s\n' "$baseline" > "$out/one-cycle-baseline.txt"
printf '%s\n' "$mode" > "$out/verification-mode.txt"
"$godot" --version | tee "$out/godot-version.txt"
grep -E '^4\.7\.2\.' "$out/godot-version.txt" >/dev/null || die 'expected Godot 4.7.2'
export LIBGL_ALWAYS_SOFTWARE=1
export XDG_CACHE_HOME="$scratch/cache" XDG_CONFIG_HOME="$scratch/config"
export XDG_DATA_HOME="$scratch/data"
mkdir -p "$XDG_CACHE_HOME" "$XDG_CONFIG_HOME" "$XDG_DATA_HOME"
"$godot" --headless --audio-driver Dummy --path "$scratch/game" --import >"$out/import.log" 2>&1 || { tail -60 "$out/import.log"; exit 1; }
if grep -qE '(SCRIPT ERROR|^ERROR:)' "$out/import.log"; then tail -60 "$out/import.log"; exit 1; fi

if [[ "$mode" == full ]]; then
  scripts=(pulse_maw_three_check pulse_maw_pilot_check map04_check m5_verdict_check campaign_check)
  pids=()
  for script in "${scripts[@]}"; do
    mkdir -p "$XDG_DATA_HOME/$script"
    flags=()
    if [[ "$script" == pulse_maw_three_check ]]; then flags+=(--fixed-fps 60); fi
    XDG_DATA_HOME="$XDG_DATA_HOME/$script" timeout 120s "$godot" --headless --audio-driver Dummy --path "$scratch/game" "${flags[@]}" \
      --script "res://tests/$script.gd" >"$out/$script.log" 2>&1 &
    pids+=("$!")
  done
  failed=0
  for i in "${!pids[@]}"; do
    if ! wait "${pids[$i]}"; then tail -60 "$out/${scripts[$i]}.log"; failed=1; fi
  done
  [[ "$failed" == 0 ]] || die 'Godot regressions failed'
  grep -F 'PULSE_THREE_RESULT: PASS' "$out/pulse_maw_three_check.log"
  grep -F 'PULSE_MAW_PILOT RESULT: PASS' "$out/pulse_maw_pilot_check.log"
  for script in map04_check m5_verdict_check campaign_check; do grep -F "$script: ALL PASS" "$out/$script.log"; done
else
  echo 'VISUAL REVIEW ONLY: this rerun does not issue a gameplay result.'
fi

render() {
  local script=$1 path=$2 data=$3
  mkdir -p "$XDG_DATA_HOME/$data"
  XDG_DATA_HOME="$XDG_DATA_HOME/$data" timeout 300s xvfb-run -a -s '-screen 0 1280x720x24 -nolisten tcp' "$godot" \
    --audio-driver Dummy --rendering-method gl_compatibility --resolution 960x540 \
    --fixed-fps 60 --disable-vsync --path "$scratch/game" \
    --script "res://tests/$script.gd" -- --pulse-evidence-dir="$path" >"$path/render.log" 2>&1
}
render pulse_maw_three_capture "$out/three-beat" new & pid_new=$!
render pulse_maw_capture "$out/one-cycle" before & pid_before=$!
fail=0
if ! wait "$pid_new"; then tail -70 "$out/three-beat/render.log"; fail=1; fi
if ! wait "$pid_before"; then tail -70 "$out/one-cycle/render.log"; fail=1; fi
[[ "$fail" == 0 ]] || die 'graphical capture failed'
grep -F 'PULSE_THREE_RENDER_OK:' "$out/three-beat/render.log"
grep -F 'PULSE_RENDER_OK:' "$out/one-cycle/render.log"
if grep -E '(SCRIPT ERROR|^ERROR:|PULSE.*RENDER_FAIL)' "$out/"*/render.log; then die 'renderer reported an error'; fi

python3 - "$out" <<'PY'
import hashlib, struct, sys
from pathlib import Path

root = Path(sys.argv[1])
phases = {
    'one-cycle': ['01-warning.png', '02-beat.png', '03-inhale.png'],
    'three-beat': [
        '01-beat-1-late-warning.png', '02-beat-1-impact.png',
        '03-beat-2-late-warning.png', '04-beat-2-impact.png',
        '05-beat-3-late-warning.png', '06-beat-3-impact.png',
        '07-inhale-open-core.png',
    ]
}
digests = set()
for directory, names in phases.items():
    for name in names:
        raw = (root / directory / name).read_bytes()
        if len(raw) < 4096 or raw[:8] != b'\x89PNG\r\n\x1a\n' or struct.unpack('>II', raw[16:24]) != (960, 540):
            raise ValueError(f'incorrect rendered image: {directory}/{name}')
        dig = hashlib.sha256(raw).hexdigest()
        if dig in digests:
            raise ValueError(f'duplicate rendered image: {directory}/{name}')
        digests.add(dig)
print('VERIFIED 10 DISTINCT 960x540 GODOT FRAMES')
PY

if command -v ffmpeg >/dev/null; then
  if ! ffmpeg -hide_banner -loglevel error -y -framerate 30 -i "$out/three-beat/movie-frames/%04d.png" \
    -an -c:v libx264 -pix_fmt yuv420p -movflags +faststart "$out/three-beat.mp4"; then
    rm -f "$out/three-beat.mp4"
    echo 'Optional silent video encoding failed.' >&2
  fi
  for phase in warning inhale; do
    old=01-warning.png; new=01-beat-1-late-warning.png
    if [[ "$phase" == inhale ]]; then old=03-inhale.png; new=07-inhale-open-core.png; fi
    if ! ffmpeg -hide_banner -loglevel error -y -i "$out/one-cycle/$old" -i "$out/three-beat/$new" \
      -filter_complex 'hstack=inputs=2' -frames:v 1 -threads 1 -update 1 "$out/before-after-$phase.png"; then
      rm -f "$out/before-after-$phase.png"
      echo "Optional $phase comparison composition failed." >&2
    fi
  done
  if ! ffmpeg -hide_banner -loglevel error -y -filter_complex_threads 1 \
    -i "$out/three-beat/01-beat-1-late-warning.png" -i "$out/three-beat/03-beat-2-late-warning.png" \
    -i "$out/three-beat/05-beat-3-late-warning.png" -i "$out/three-beat/07-inhale-open-core.png" \
    -filter_complex '[0:v]scale=480:270,format=gray[a];[1:v]scale=480:270,format=gray[b];[2:v]scale=480:270,format=gray[c];[3:v]scale=480:270,format=gray[d];[a][b][c][d]xstack=inputs=4:layout=0_0|480_0|0_270|480_270' \
    -frames:v 1 -threads 1 -update 1 "$out/forms-grayscale.png"; then
    rm -f "$out/forms-grayscale.png"
    echo 'Optional grayscale form composition failed.' >&2
  fi
fi
rm -rf "$out/one-cycle/movie-frames" "$out/three-beat/movie-frames"
(
  cd "$out"
  find . -type f ! -name EVIDENCE.sha256 -print0 | sort -z | xargs -0 sha256sum > EVIDENCE.sha256
)
echo "PULSE_THREE_EVIDENCE_OK: mode=$mode head=$rev"
