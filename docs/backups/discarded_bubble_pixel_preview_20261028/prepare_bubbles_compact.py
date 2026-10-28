"""Bake both original animations to a pixel-aligned 6px bubble in an 8px cell.

Area-average premultiplied colors, retaining the strongest source alpha in each
covered pixel. This preserves the thin translucent rim that nearest minification
can skip entirely. Original art and original SpriteFrames remain unchanged.
"""
from pathlib import Path
from math import ceil, floor
import hashlib
import json
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "assets/bubbles/compact"
PACKS = [("graksyn_blue", "blue_water_bubble_manifest.json"),
         ("slowdevelopment_pearl", "slowdevelopment_bubble_manifest.json")]


def local(path):
    return ROOT / path.removeprefix("res://")


def compact(original, extent, intact=False):
    padded = Image.new("RGBA", (extent, extent))
    padded.paste(original, ((extent - original.width)//2, (extent - original.height)//2))
    reduced = padded.convert("RGBa").resize((6, 6), Image.Resampling.BOX).convert("RGBA")
    coverage = padded.getchannel("A").point(lambda a: 255 if a > 4 else 0).resize((6,6), Image.Resampling.BOX)
    mask = {(x,y) for y in range(6) for x in range(6) if coverage.getpixel((x,y)) >= 32}
    # A 6px intact bubble uses rounded corners; max-alpha must not square them off.
    mask.difference_update({(0,0),(5,0),(0,5),(5,5)})
    for y in range(6):
        for x in range(6):
            area = padded.crop((floor(x*extent/6), floor(y*extent/6),
                                ceil((x+1)*extent/6), ceil((y+1)*extent/6)))
            alpha = area.getchannel("A").getextrema()[1]
            rgb = reduced.getpixel((x,y))[:3]
            if intact and (x,y) not in mask:
                reduced.putpixel((x,y), (0,0,0,0))
                continue
            boundary = intact and any((x+dx,y+dy) not in mask for dx,dy in [(1,0),(-1,0),(0,1),(0,-1)])
            # A sliver can round to zero coverage; keep its source rim color.
            if boundary or (alpha and not reduced.getpixel((x,y))[3]):
                rgb = max(area.get_flattened_data(), key=lambda pixel: pixel[3])[:3]
            reduced.putpixel((x,y), (*rgb, alpha))
    cell = Image.new("RGBA", (8, 8))
    cell.paste(reduced, (1,1))
    return cell


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    report = {"frame_canvas": [8,8], "visible_maximum": [6,6],
              "padding_pixels": 1, "method": "premultiplied area colors with conservative alpha", "packs": []}
    preview = Image.new("RGBA", (384,192), (12,16,22,255))
    draw = ImageDraw.Draw(preview)
    for pack_index, (name, manifest_name) in enumerate(PACKS):
        manifest = json.loads((ROOT/"data"/manifest_name).read_text(encoding="utf-8"))
        originals = []
        hashes = {}
        for frame in manifest["frames"]:
            path = local(frame.get("texture", manifest["texture"]))
            hashes[str(path.relative_to(ROOT))] = hashlib.sha256(path.read_bytes()).hexdigest()
            x,y,w,h = frame["region"]
            originals.append(Image.open(path).convert("RGBA").crop((x,y,x+w,y+h)))
        extent = max(max(im.size) for im in originals)
        idle_indices = set(next(a for a in manifest["animations"] if a["name"] == "idle")["frames"])
        frames = [compact(im, max(im.size) if index in idle_indices else extent, index in idle_indices)
                  for index,im in enumerate(originals)]
        sheet = Image.new("RGBA", (80, ceil(len(frames)/10)*8))
        for index, image in enumerate(frames):
            sheet.paste(image, ((index%10)*8, (index//10)*8))
        sheet.save(OUT/f"{name}.png")
        lines = ['[gd_resource type="SpriteFrames" format=3]', '',
                 f'[ext_resource type="Texture2D" path="res://assets/bubbles/compact/{name}.png" id="1_sheet"]', '']
        for index in range(len(frames)):
            lines += [f'[sub_resource type="AtlasTexture" id="Frame_{index}"]',
                      'atlas = ExtResource("1_sheet")',
                      f'region = Rect2({index%10*8}, {index//10*8}, 8, 8)',
                      'filter_clip = true', '']
        animations = []
        for animation in manifest["animations"]:
            entries = []
            for index in animation["frames"]:
                duration = manifest["frames"][index]["duration_seconds"] * animation["fps"]
                entries.append('{"duration": %s, "texture": SubResource("Frame_%d")}' % (duration,index))
            animations.append('{"frames": [%s], "loop": %s, "name": &"%s", "speed": %s}' %
                              (', '.join(entries), str(animation["loop"]).lower(), animation["name"], animation["fps"]))
        lines += ['[resource]', 'animations = [%s]' % ',\n'.join(animations), '']
        (OUT/f"{name}_frames.tres").write_text('\n'.join(lines),encoding="utf-8")
        idle = next(a for a in manifest["animations"] if a["name"] == "idle")["frames"][0]
        original = originals[idle]
        # Compare the old direct 24px->8px nearest result with native compact art.
        old = original.resize((8,8), Image.Resampling.NEAREST)
        left = (32, 48 + pack_index*80)
        right = (240, 48 + pack_index*80)
        preview.alpha_composite(old.resize((64,64),Image.Resampling.NEAREST),left)
        preview.alpha_composite(frames[idle].resize((64,64),Image.Resampling.NEAREST),right)
        for px,py in [left,right]:
            draw.rectangle((px,py,px+63,py+63),outline=(48,165,135))
        report["packs"].append({"name": name, "frames": len(frames), "source_sha256": hashes,
                                "idle_alpha_bounds": frames[idle].getbbox(), "source_extent": extent})
    draw.text((22,12), "OLD 8px nearest", fill="white")
    draw.text((218,12), "NEW 6px / 8px cell", fill="white")
    preview.save(ROOT/"docs/bubble_compact_comparison.png")
    (ROOT/"data/bubbles_compact_manifest.json").write_text(json.dumps(report,ensure_ascii=False,indent=2)+'\n',encoding="utf-8")
    print(json.dumps({"frames": sum(p["frames"] for p in report["packs"]), "output": str(OUT)}))


if __name__ == "__main__":
    main()
