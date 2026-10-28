"""Apply the prepared palette migration without rewriting unrelated scene data."""
from hashlib import sha256
import json
from pathlib import Path
import re

ROOT = Path(__file__).resolve().parents[1]
SCENE = ROOT / "scenes/levels/main/main_levels.tscn"
PLAN = ROOT / "docs/animals_caves_plan.json"


def main():
    plan = json.loads(PLAN.read_text(encoding="utf-8"))
    original = SCENE.read_bytes()
    if plan["status"] != "passed" or plan["errors"]:
        raise RuntimeError("Palette preparation did not pass")
    if sha256(original).hexdigest() != plan["scene_sha256"]:
        raise RuntimeError("Scene has changed since preparation; regenerate the plan")
    text = original.decode("utf-8")
    newline = "\r\n" if "\r\n" in text else "\n"
    outputs = plan["outputs"]
    for name, output in outputs.items():
        match = re.search(r'^\[node name="' + re.escape(name) + r'"[^\r\n]*\]\r?\n(?P<body>.*?)(?=^\[|\Z)', text, re.M | re.S)
        if not match:
            raise RuntimeError(f"Missing layer: {name}")
        body = match["body"]
        reference = re.search(r'^tile_set = ExtResource\("([^"]+)"\)', body, re.M)
        if reference:
            resource_id = reference[1]
            ext = re.compile(r'^\[ext_resource type="TileSet"[^\r\n]* id="' + re.escape(resource_id) + r'"\]\r?$', re.M)
            text, count = ext.subn(f'[ext_resource type="TileSet" path="{output["path"]}" id="{resource_id}"]', text)
            if count != 1:
                raise RuntimeError(f"Missing external TileSet for {name}")
        else:
            if name != "40_animals_动物" or body.strip():
                raise RuntimeError("Expected an empty animal layer")
            resource_id = "animals_palette"
            insert = text.index("[node ")
            text = text[:insert] + f'[ext_resource type="TileSet" path="{output["path"]}" id="{resource_id}"]{newline}{newline}' + text[insert:]
            count = re.search(r'^\[gd_scene load_steps=(\d+)', text)
            if count:
                text = text[:count.start(1)] + str(int(count[1]) + 1) + text[count.end(1):]
        # Refind after changes to the scene header.
        match = re.search(r'^\[node name="' + re.escape(name) + r'"[^\r\n]*\]\r?\n(?P<body>.*?)(?=^\[|\Z)', text, re.M | re.S)
        body = match["body"]
        data = f'tile_map_data = PackedByteArray("{output["data"]}")'
        if name == "40_animals_动物":
            body = newline.join(["z_index = 10", "scale = Vector2(0.5, 0.5)", data, f'tile_set = ExtResource("{resource_id}")', "", ""])
        else:
            body, count = re.subn(r'^tile_map_data = [^\r\n]*', lambda _: data, body, flags=re.M)
            if count != 1:
                raise RuntimeError(f"Expected tile map data on {name}")
        text = text[:match.start("body")] + body + text[match.end("body"):]
    SCENE.write_bytes(text.encode("utf-8"))
    print(f"Applied animal and Caves palettes; moved {len(plan['moved'])} animal cells")


if __name__ == "__main__":
    main()
