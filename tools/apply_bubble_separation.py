"""Apply the Godot-generated bubble migration plan without rewriting other nodes."""
from pathlib import Path
from hashlib import sha256
import json
import re

ROOT = Path(__file__).resolve().parents[1]
SCENE = ROOT / "scenes/levels/main/main_levels.tscn"


def main():
    plan = json.loads((ROOT/"docs/bubble_separation_plan.json").read_text(encoding="utf-8"))
    raw = SCENE.read_bytes()
    if sha256(raw).hexdigest() != plan["scene_sha256"]:
        raise SystemExit("Scene changed after snapshot; regenerate the plan before applying")
    text = raw.decode("utf-8")
    newline = '\r\n' if '\r\n' in text else '\n'
    if '[node name="35_Bubbles_泡泡"' in text:
        raise SystemExit("Bubble layer already exists")
    old_path = plan["previous_platform_palette"]
    ext = re.compile(r'^\[ext_resource type="TileSet"[^\r\n]*path="'+re.escape(old_path)+r'"[^\r\n]*\]',re.M)
    match = ext.search(text)
    if not match:
        raise SystemExit("Expected platform palette reference missing")
    replacement = re.sub(r' uid="[^"]+"', '', match[0]).replace(old_path,plan["platform_palette"])
    text = text[:match.start()] + replacement + text[match.end():]
    node = re.compile(r'(\[node name="30_OneWay_单向平台"[^\r\n]*\][\s\S]*?)(?=\r?\n\[node |\Z)')
    match = node.search(text)
    if not match:
        raise SystemExit("Expected platform layer missing")
    block, count = re.subn(r'^tile_map_data = PackedByteArray\([^\r\n]*\)',
                          'tile_map_data = PackedByteArray("'+plan["platform_data"]+'")', match[0], flags=re.M)
    if count != 1:
        raise SystemExit("Expected exactly one platform cell-data block")
    text = text[:match.start()] + block + text[match.end():]
    ext_line = f'[ext_resource type="TileSet" path="{plan["bubble_palette"]}" id="bubbles_compact"]'
    root_start = text.index('[node ')
    text = text[:root_start] + ext_line + newline*2 + text[root_start:]
    lines = ['[node name="35_Bubbles_泡泡" type="TileMapLayer" parent="."]',
             f'z_index = {plan["bubble_z_index"]}', f'position = {plan["bubble_position"]}',
             f'rotation = {plan["bubble_rotation"]}', f'scale = {plan["bubble_scale"]}',
             f'skew = {plan["bubble_skew"]}', f'modulate = {plan["bubble_modulate"]}',
             f'self_modulate = {plan["bubble_self_modulate"]}',
             'visible = '+str(plan['bubble_visible']).lower(),
             'tile_map_data = PackedByteArray("'+plan['bubble_data']+'")',
             'tile_set = ExtResource("bubbles_compact")', '']
    insert = text.index('[node name="50_Liquids_液体"')
    text = text[:insert] + newline.join(lines) + newline + text[insert:]
    SCENE.write_bytes(text.encode('utf-8'))
    print(f'Moved {len(plan["moved"])} bubbles to 35_Bubbles_泡泡; all other scene text retained')


if __name__ == "__main__":
    main()
