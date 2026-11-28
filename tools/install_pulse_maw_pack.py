#!/usr/bin/env python3
"""Verify the approved Assets Creator artifact, then install only its four files."""

import argparse
import hashlib
import io
import json
import re
import stat
import struct
import wave
import zipfile
from pathlib import Path

PREFIX = "assets/genesis/pulse_maw/"
FILES = {
    PREFIX + "telegraph.png": "telegraph",
    PREFIX + "telegraph.tres": "telegraph_frames",
    PREFIX + "beat.wav": "beat",
}
VISUAL = {
    "frame_width": 256, "frame_height": 256, "frames": 8,
    "fps": 12, "loop": False, "anchor": [128, 128],
}
AUDIO = {"channels": 1, "sample_rate": 44100}


def require(condition, message):
    if not condition:
        raise ValueError(message)


def sha256(data):
    return hashlib.sha256(data).hexdigest()


def unique_keys(pairs):
    result = {}
    for key, value in pairs:
        require(key not in result, f"duplicate JSON key: {key}")
        result[key] = value
    return result


def read_json(data):
    result = json.loads(data, object_pairs_hook=unique_keys)
    require(isinstance(result, dict), "expected a JSON object")
    return result


def exact_hex(value, length):
    return isinstance(value, str) and re.fullmatch(rf"[0-9a-f]{{{length}}}", value)


def verify(pack, lock):
    require(exact_hex(lock.get("archive_sha256"), 64), "invalid locked archive SHA256")
    require(exact_hex(lock.get("generator_commit"), 40), "invalid locked source commit")
    require(type(lock.get("source_run_id")) is int and lock["source_run_id"] > 0, "invalid locked source run ID")
    require(0 < pack.stat().st_size <= 3_000_000, "unexpected archive size")
    archive = pack.read_bytes()
    require(sha256(archive) == lock["archive_sha256"], "outer archive SHA256 mismatch")
    with zipfile.ZipFile(io.BytesIO(archive)) as zipped:
        members = zipped.infolist()
        allowed = {*FILES, "manifest.json"}
        require(len(members) == len(allowed) and set(zipped.namelist()) == allowed,
                "missing, duplicate or unexpected archive entry")
        for member in members:
            mode = member.external_attr >> 16
            require(not stat.S_ISLNK(mode) and 0 < member.file_size <= 3_000_000,
                    "unsafe archive entry or size")
        files = {name: zipped.read(name) for name in allowed}

    manifest = read_json(files["manifest.json"])
    require(type(manifest.get("schema_version")) is int and manifest["schema_version"] == 1,
            "unsupported manifest version")
    require(manifest.get("pack_id") == "pulse_maw_pilot", "wrong pack ID")
    require(manifest.get("generator_commit") == lock["generator_commit"], "generator commit mismatch")
    require(type(manifest.get("seed")) is int and manifest["seed"] == 1, "expected pinned seed 1")
    require(manifest.get("visual") == VISUAL and manifest.get("audio") == AUDIO,
            "unexpected visual or audio metadata")
    require(manifest["visual"]["loop"] is False, "telegraph must be one-shot")
    entries = manifest.get("files")
    require(isinstance(entries, list) and len(entries) == len(FILES), "unexpected manifest file list")
    seen = set()
    for entry in entries:
        require(isinstance(entry, dict), "invalid manifest file record")
        path = entry.get("path")
        require(isinstance(path, str) and path in FILES and path not in seen and entry.get("id") == FILES[path],
                "unexpected or duplicate manifest path/ID")
        require(entry.get("sha256") == sha256(files[path]), f"payload SHA256 mismatch: {path}")
        seen.add(path)

    png = files[PREFIX + "telegraph.png"]
    require(png[:16] == b"\x89PNG\r\n\x1a\n\x00\x00\x00\rIHDR"
            and png[16:26] == struct.pack(">IIBB", 2048, 256, 8, 6),
            "expected a 2048x256 RGBA8 telegraph strip")
    tres = files[PREFIX + "telegraph.tres"].decode("utf-8")
    require('path="res://' + PREFIX + 'telegraph.png"' in tres and '"loop": false' in tres,
            "unexpected Godot texture reference or animation loop")
    with wave.open(io.BytesIO(files[PREFIX + "beat.wav"]), "rb") as wav:
        require((wav.getnchannels(), wav.getsampwidth(), wav.getframerate()) == (1, 2, 44100)
                and 4410 <= wav.getnframes() <= 22050, "expected a mono 44100 Hz 16-bit one-shot WAV")
        raw_pcm = wav.readframes(wav.getnframes())
        require(len(raw_pcm) == 2 * wav.getnframes(), "truncated PCM data")
        peak = max(abs(sample) for (sample,) in struct.iter_unpack("<h", raw_pcm))
        require(0 < peak < 32767, "silent or clipped one-shot WAV")
    return files


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("zip", type=Path)
    parser.add_argument("lock", type=Path)
    parser.add_argument("--project", type=Path, help="install into a fresh Godot project")
    args = parser.parse_args()
    try:
        lock = read_json(args.lock.read_bytes())
        files = verify(args.zip, lock)
        if args.project:
            project = args.project.resolve(strict=True)
            require((project / "project.godot").is_file(), "expected a Godot project root")
            dest = project / PREFIX
            require(dest.resolve().is_relative_to(project), "pack path escapes project root")
            dest.mkdir(parents=True, exist_ok=False)
            for path, data in files.items():
                (dest / Path(path).name).write_bytes(data)
        print(f"PULSE_ARCHIVE_OK: sha256={lock['archive_sha256']} "
              f"generator={lock['generator_commit']} source_run={lock['source_run_id']}")
    except (OSError, ValueError, zipfile.BadZipFile, wave.Error, EOFError) as error:
        parser.exit(1, f"PULSE_ARCHIVE_FAIL: {error}\n")


if __name__ == "__main__":
    main()
