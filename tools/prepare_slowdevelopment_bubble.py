"""Import SlowDevelopment Bubble without changing the supplied pixels."""
from __future__ import annotations

from hashlib import sha256
import json
from pathlib import Path
import shutil

from PIL import Image

PROJECT = Path(__file__).resolve().parents[1]
SOURCE = Path(r"C:\Users\24569\Desktop\黑客松Jam\01_SlowDevelopment_Bubble\Bubble")
DEST = PROJECT / "assets/platforms/bubbles/slowdevelopment"
MANIFEST = PROJECT / "data/slowdevelopment_bubble_manifest.json"


def copy_exact(source: Path, target: Path) -> str:
    target.parent.mkdir(parents=True, exist_ok=True)
    shutil.copy2(source, target)
    digest = sha256(source.read_bytes()).hexdigest()
    assert sha256(target.read_bytes()).hexdigest() == digest
    return digest


def main():
    DEST.mkdir(parents=True, exist_ok=True)
    originals = DEST / "source"
    originals.mkdir(exist_ok=True)
    (originals / ".gdignore").write_text("", encoding="utf-8")
    hashes = {}
    for filename in ("bubble_sheet.png", "bubble.png"):
        hashes[filename] = copy_exact(SOURCE / filename, DEST / filename)
        assert copy_exact(SOURCE / filename, originals / filename) == hashes[filename]
    # Retain any accompanying author notes if the supplied directory later adds them.
    author_files = []
    for folder in (SOURCE, SOURCE.parent):
        for source_file in folder.iterdir():
            if source_file.is_file() and source_file.suffix.lower() in (".txt", ".md", ".pdf"):
                if any(key in source_file.stem.lower() for key in ("read", "license", "licence", "credit", "author")):
                    author_files.append(source_file.name)
                    hashes[source_file.name] = copy_exact(source_file, originals / source_file.name)
    sheet = Image.open(DEST / "bubble_sheet.png").convert("RGBA")
    static = Image.open(DEST / "bubble.png").convert("RGBA")
    assert sheet.size == (480, 28) and static.size == (24, 24)
    assert sheet.tobytes() == Image.open(SOURCE / "bubble_sheet.png").convert("RGBA").tobytes()
    assert static.tobytes() == Image.open(SOURCE / "bubble.png").convert("RGBA").tobytes()
    records = []
    for index in range(20):
        region = [index * 24, 0, 24, 28]
        frame = sheet.crop((region[0], 0, region[0] + 24, 28))
        bounds = frame.getchannel("A").getbbox()
        assert bounds is not None
        records.append({"index": index, "region": region,
                        "duration_seconds": 1 / 12 if index >= 14 else 0.1,
                        "source_frame": index, "alpha_bounds": list(bounds)})
    records.append({"index": 20, "region": [0, 0, 24, 24],
                    "texture": "res://assets/platforms/bubbles/slowdevelopment/bubble.png",
                    "duration_seconds": 0.1, "source_frame": "static_idle",
                    "alpha_bounds": list(static.getchannel("A").getbbox())})
    animations = [
        {"name": "spawn", "start": 0, "end": 13, "frames": list(range(14)),
         "loop": False, "fps": 10.0, "duration_seconds": 1.4},
        {"name": "idle", "start": 20, "end": 20, "frames": [20],
         "loop": True, "fps": 10.0, "duration_seconds": 0.1},
        {"name": "pop", "start": 14, "end": 19, "frames": list(range(14, 20)),
         "loop": False, "fps": 12.0, "duration_seconds": 0.5},
    ]
    manifest = {
        "schema_version": 1, "pack": "SlowDevelopment Bubble", "variant": "Bubble",
        "source_root": str(SOURCE),
        "texture": "res://assets/platforms/bubbles/slowdevelopment/bubble_sheet.png",
        "idle_texture": "res://assets/platforms/bubbles/slowdevelopment/bubble.png",
        "original_source_copy": "res://assets/platforms/bubbles/slowdevelopment/source/",
        "native_frame_size": [24, 24], "sheet_frame_size": [24, 28],
        "spritesheet_size": [480, 28], "spritesheet_grid": [20, 1],
        "frame_count": len(records), "sheet_frame_count": 20, "static_idle_frame_count": 1,
        "fps": 10.0, "frames": records, "animations": animations,
        "animation_classification": "Static bubble.png is the intact idle. Sheet frames 0-13 show inflation and deformation; 14-19 show rupture and dispersal, determined by visual inspection. No source animation metadata was supplied.",
        "original_file_sha256": hashes, "all_copies_byte_identical": True,
        "native_pixels_resized": False, "has_native_pop_animation": True,
        "author_instruction_files_preserved": author_files,
        "intended_category": "30_OneWay_单向平台",
        "intended_world_size": [8, 8], "step_pop_delay_seconds": 2.0,
        "pop_animation_duration_seconds": 0.5,
        "working_scene_sprite_scale": [2/3, 2/3], "tile_layer_scale": [0.5, 0.5],
        "notes": "Idle uses a per-frame texture override. The native pop canvas is 24x28; it intentionally retains burst particles outside the 24x24 intact bubble frame.",
    }
    MANIFEST.parent.mkdir(parents=True, exist_ok=True)
    MANIFEST.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(json.dumps({"frames": len(records), "sheet_frames": 20, "native_idle_size": [24,24], "native_sheet_frame_size": [24,28], "idle": 1, "pop": 6, "pop_seconds": 0.5, "copied_exactly": True}, ensure_ascii=False))


if __name__ == "__main__":
    main()
