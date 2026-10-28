"""Import the selected Graksyn Blue Water 01 art without resizing its pixels."""
from __future__ import annotations

from hashlib import sha256
import json
from pathlib import Path
import re
import shutil

from PIL import Image


PROJECT = Path(__file__).resolve().parents[1]
SOURCE = Path(r"C:\Users\24569\Desktop\黑客松Jam\Pixel Bubbles by Graksyn - FREE VERSION\FREE VERSION")
VARIANT = "04-Blue_Water01"
SHEET_SOURCE = SOURCE / "24_Pixels/Spritesheet/Top_to_Bottom" / VARIANT
PNG_SOURCE = SOURCE / "24_Pixels/PNG/Top_to_Bottom" / VARIANT
DEST = PROJECT / "assets/platforms/bubbles/blue_water01"
MANIFEST = PROJECT / "data/blue_water_bubble_manifest.json"


def digest(path: Path) -> str:
    return sha256(path.read_bytes()).hexdigest()


def copy_exact(source: Path, target: Path) -> str:
    target.parent.mkdir(parents=True, exist_ok=True)
    shutil.copy2(source, target)
    expected = digest(source)
    assert digest(target) == expected, f"Copied file differs: {source}"
    return expected


def main() -> None:
    DEST.mkdir(parents=True, exist_ok=True)
    original_root = DEST / "source"
    original_root.mkdir(exist_ok=True)
    (original_root / ".gdignore").write_text("", encoding="utf-8")
    sheet_path = SHEET_SOURCE / "24_Pixels.png"
    frame_table_path = SHEET_SOURCE / "24_Pixels.txt"
    original_hashes = {
        "spritesheet.png": copy_exact(sheet_path, DEST / "spritesheet.png"),
        "frames.json": copy_exact(frame_table_path, DEST / "frames.json"),
        "READ ME.txt": copy_exact(SOURCE / "READ ME.txt", original_root / "READ ME.txt"),
    }
    frame_table = json.loads(frame_table_path.read_text(encoding="utf-8"))
    frames = sorted(frame_table["frames"].items(), key=lambda item: int(re.search(r" (\d+)\.aseprite$", item[0]).group(1)))
    assert len(frames) == 94
    sheet = Image.open(sheet_path).convert("RGBA")
    assert sheet.size == (240, 240)
    records = []
    for index, (label, spec) in enumerate(frames):
        assert label == f"24_Pixels {index}.aseprite"
        rect = spec["frame"]
        x, y, width, height = (int(rect[key]) for key in ("x", "y", "w", "h"))
        assert (width, height) == (24, 24)
        assert not spec["rotated"] and not spec["trimmed"]
        assert spec["duration"] == 100
        png_name = f"24_Pixels{index:03d}.png"
        png_path = PNG_SOURCE / png_name
        image = Image.open(png_path).convert("RGBA")
        assert image.size == (24, 24)
        assert image.tobytes() == sheet.crop((x, y, x + width, y + height)).tobytes()
        original_hashes[png_name] = copy_exact(png_path, original_root / png_name)
        alpha = image.getchannel("A").getbbox()
        records.append({
            "index": index,
            "label": label,
            "region": [x, y, width, height],
            "duration_seconds": 0.1,
            "duration_ms": 100,
            "source_png": png_name,
            "alpha_bounds": list(alpha) if alpha is not None else None,
            "png_sha256": original_hashes[png_name],
        })
    assert len(list(PNG_SOURCE.glob("*.png"))) == 94
    animations = [
        {"name": "spawn", "start": 0, "end": 4, "frames": list(range(0, 5)), "loop": False, "fps": 10.0, "duration_seconds": 0.5},
        {"name": "idle", "start": 5, "end": 88, "frames": list(range(5, 89)), "loop": True, "fps": 10.0, "duration_seconds": 8.4},
        {"name": "pop", "start": 89, "end": 93, "frames": list(range(89, 94)), "loop": False, "fps": 10.0, "duration_seconds": 0.5},
    ]
    manifest = {
        "schema_version": 1,
        "pack": "Pixel Bubbles by Graksyn - FREE VERSION",
        "variant": VARIANT,
        "source_root": str(SOURCE),
        "source_sequence_root": str(PNG_SOURCE),
        "source_spritesheet_root": str(SHEET_SOURCE),
        "texture": "res://assets/platforms/bubbles/blue_water01/spritesheet.png",
        "frames_metadata": "res://assets/platforms/bubbles/blue_water01/frames.json",
        "original_source_copy": "res://assets/platforms/bubbles/blue_water01/source/",
        "native_frame_size": [24, 24],
        "spritesheet_size": [240, 240],
        "spritesheet_grid": [10, 10],
        "frame_count": len(records),
        "fps": 10.0,
        "frame_duration_seconds": 0.1,
        "frames": records,
        "animations": animations,
        "original_file_sha256": original_hashes,
        "all_copies_byte_identical": True,
        "all_png_frames_match_spritesheet_pixels": True,
        "native_pixels_resized": False,
        "demo_gifs_imported": False,
        "author_instructions_preserved": "res://assets/platforms/bubbles/blue_water01/source/READ ME.txt",
        "intended_category": "30_OneWay_单向平台",
    }
    MANIFEST.parent.mkdir(parents=True, exist_ok=True)
    MANIFEST.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(json.dumps({"variant": VARIANT, "frames": len(records), "native_frame_size": [24, 24], "animations": {item["name"]: len(item["frames"]) for item in animations}, "all_copies_byte_identical": True, "all_png_frames_match_spritesheet_pixels": True}, ensure_ascii=False))


if __name__ == "__main__":
    main()
