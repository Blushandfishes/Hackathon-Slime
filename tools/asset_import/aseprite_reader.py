"""Decode pixel-layer Aseprite inputs without requiring the authoring application.

Follows https://github.com/aseprite/aseprite/blob/main/docs/ase-file-specs.md.
Unsupported image-affecting features fail explicitly rather than flatten badly.
The original .aseprite remains the authoritative source; this is an export helper.
"""
from __future__ import annotations

import argparse
from hashlib import sha256
import json
from pathlib import Path
import re
import struct
import zlib

from PIL import Image


def _string(data: bytes, offset: int) -> tuple[str, int]:
    size = struct.unpack_from("<H", data, offset)[0]
    end = offset + 2 + size
    if end > len(data):
        raise ValueError("Truncated Aseprite string")
    return data[offset + 2:end].decode("utf-8"), end


def _name(value: str) -> str:
    return re.sub(r"[^a-zA-Z0-9_\-]+", "_", value).strip("_") or "layer"


class AsepriteDocument:
    def __init__(self, path: str | Path):
        self.path = Path(path)
        raw = self.path.read_bytes()
        self.sha256 = sha256(raw).hexdigest()
        length, magic, frames, width, height, self.depth, self.flags = struct.unpack_from("<IHHHHHI", raw)
        if magic != 0xA5E0 or length != len(raw):
            raise ValueError("Not a complete Aseprite document")
        if self.depth not in (8, 16, 32):
            raise ValueError(f"Unsupported Aseprite pixel depth: {self.depth}")
        self.size = (width, height)
        self.transparent_index = raw[28]
        self.grid_origin = struct.unpack_from("<hh", raw, 36)
        self.grid_size = struct.unpack_from("<HH", raw, 40)
        self.layers: list[dict] = []
        self.frames: list[dict] = []
        self.slices: list[dict] = []
        self.tags: list[dict] = []
        self.palette = [(0, 0, 0, 255)] * 256
        self._new_palette_seen = False
        self.chunks: dict[str, int] = {}
        cursor = 128
        for frame_index in range(frames):
            size, frame_magic, old_count, duration = struct.unpack_from("<IHHH", raw, cursor)
            new_count = struct.unpack_from("<I", raw, cursor + 12)[0]
            if frame_magic != 0xF1FA or size < 16 or cursor + size > len(raw):
                raise ValueError("Invalid Aseprite frame bounds")
            end, cursor = cursor + size, cursor + 16
            frame = {"duration_ms": duration, "cels": {}, "palette": None}
            for _ in range(new_count or old_count):
                chunk_size, kind = struct.unpack_from("<IH", raw, cursor)
                if chunk_size < 6 or cursor + chunk_size > end:
                    raise ValueError("Invalid Aseprite chunk bounds")
                data = raw[cursor + 6:cursor + chunk_size]
                self.chunks[hex(kind)] = self.chunks.get(hex(kind), 0) + 1
                if kind == 0x2004:
                    self._layer(data)
                elif kind == 0x2005:
                    layer, x, y, opacity, cel_type, z = struct.unpack_from("<HhhBHh", data)
                    cel = {"x": x, "y": y, "opacity": opacity, "z_index": z, "type": cel_type}
                    if cel_type in (0, 2):
                        w, h = struct.unpack_from("<HH", data, 16)
                        pixels = zlib.decompress(data[20:]) if cel_type == 2 else data[20:]
                        if len(pixels) != w * h * (self.depth // 8):
                            raise ValueError("Cel pixel count differs from declared bounds")
                        cel.update(size=(w, h), pixels=pixels)
                    elif cel_type == 1:
                        cel["linked_frame"] = struct.unpack_from("<H", data, 16)[0]
                        if cel["linked_frame"] >= frame_index:
                            raise ValueError("Forward or cyclic linked cel")
                    else:
                        raise ValueError("Tilemap cels require an Aseprite tileset renderer")
                    frame["cels"][layer] = cel
                elif kind == 0x2019:
                    self._new_palette_seen = True
                    count, first, last = struct.unpack_from("<III", data)
                    if count > len(self.palette):
                        self.palette.extend([(0, 0, 0, 255)] * (count - len(self.palette)))
                    offset = 20
                    for index in range(first, last + 1):
                        entry_flags, r, g, b, a = struct.unpack_from("<HBBBB", data, offset)
                        offset += 6
                        self.palette[index] = (r, g, b, a)
                        if entry_flags & 1:
                            _, offset = _string(data, offset)
                elif kind in (0x0004, 0x0011):
                    if self._new_palette_seen:
                        cursor += chunk_size
                        continue
                    count = struct.unpack_from("<H", data)[0]
                    offset, index = 2, 0
                    for _ in range(count):
                        skip, n = struct.unpack_from("<BB", data, offset)
                        offset += 2
                        index += skip
                        for _ in range(n or 256):
                            r, g, b = data[offset:offset + 3]
                            offset += 3
                            if kind == 0x0011:
                                r, g, b = (round(channel * 255 / 63) for channel in (r, g, b))
                            self.palette[index] = (r, g, b, 255)
                            index += 1
                elif kind == 0x2022:
                    count, slice_flags, _ = struct.unpack_from("<III", data)
                    name, offset = _string(data, 12)
                    keys = []
                    for _ in range(count):
                        start, x, y, w, h = struct.unpack_from("<IiiII", data, offset)
                        offset += 20
                        key = {"frame": start, "bounds": [x, y, w, h]}
                        if slice_flags & 1:
                            key["center"] = list(struct.unpack_from("<iiII", data, offset))
                            offset += 16
                        if slice_flags & 2:
                            key["pivot"] = list(struct.unpack_from("<ii", data, offset))
                            offset += 8
                        keys.append(key)
                    self.slices.append({"name": name, "flags": slice_flags, "keys": keys})
                elif kind == 0x2018:
                    count, offset = struct.unpack_from("<H", data)[0], 10
                    for _ in range(count):
                        first, last, direction, repeat = struct.unpack_from("<HHBH", data, offset)
                        name, offset = _string(data, offset + 17)
                        self.tags.append({"name": name, "from": first, "to": last, "direction": direction, "repeat": repeat})
                elif kind in (0x2006, 0x2023):
                    raise ValueError(f"Unsupported image-affecting chunk {hex(kind)}")
                cursor += chunk_size
            if cursor != end:
                raise ValueError("Frame byte count mismatch")
            frame["palette"] = list(self.palette)
            self.frames.append(frame)
        if cursor != len(raw):
            raise ValueError("Trailing Aseprite frame data")
        self._parents()

    def _layer(self, data: bytes) -> None:
        flags, kind, level, _, _, blend, opacity = struct.unpack_from("<HHHHHHB", data)
        name, _ = _string(data, 16)
        if kind not in (0, 1) or blend != 0:
            raise ValueError(f"Unsupported layer rendering: {name}, type={kind}, blend={blend}")
        if kind == 1 and opacity != 255:
            raise ValueError("Group opacity must be rendered separately")
        self.layers.append({"name": name, "flags": flags, "type": kind, "level": level,
                            "opacity": opacity if self.flags & 1 else 255, "blend_mode": blend})

    def _parents(self):
        stack = []
        for index, layer in enumerate(self.layers):
            while stack and self.layers[stack[-1]]["level"] >= layer["level"]:
                stack.pop()
            layer["parents"] = list(stack)
            layer["visible"] = bool(layer["flags"] & 1) and all(self.layers[parent]["flags"] & 1 for parent in stack)
            if layer["type"] == 1:
                stack.append(index)

    def _pixels(self, frame_index: int, layer_index: int) -> Image.Image | None:
        frame, layer = self.frames[frame_index], self.layers[layer_index]
        cel = frame["cels"].get(layer_index)
        if cel is None:
            return None
        original = cel
        while cel["type"] == 1:
            cel = self.frames[cel["linked_frame"]]["cels"].get(layer_index)
            if cel is None:
                return None
        if self.depth == 32:
            image = Image.frombytes("RGBA", cel["size"], cel["pixels"])
        elif self.depth == 16:
            image = Image.frombytes("LA", cel["size"], cel["pixels"]).convert("RGBA")
        else:
            palette = list(frame["palette"])
            if not layer["flags"] & 8:
                palette[self.transparent_index] = (0, 0, 0, 0)
            image = Image.frombytes("RGBA", cel["size"], bytes(channel for pixel in cel["pixels"] for channel in palette[pixel]))
        opacity = (original["opacity"] * layer["opacity"] + 127) // 255
        if opacity != 255:
            image.putalpha(image.getchannel("A").point(lambda a: (a * opacity + 127) // 255))
        canvas = Image.new("RGBA", self.size)
        # paste preserves hidden RGB and exact raw cel bytes; no blending at this step.
        canvas.paste(image, (original["x"], original["y"]))
        return canvas

    def layer_image(self, frame_index: int, layer_index: int) -> Image.Image:
        return self._pixels(frame_index, layer_index) or Image.new("RGBA", self.size)

    def composite(self, frame_index: int) -> Image.Image:
        image = Image.new("RGBA", self.size)
        frame = self.frames[frame_index]
        ordering = sorted(frame["cels"], key=lambda i: (i + frame["cels"][i]["z_index"], i))
        for index in ordering:
            if self.layers[index]["visible"]:
                cel = self._pixels(frame_index, index)
                if cel is not None:
                    image.alpha_composite(cel)
        return image

    def metadata(self) -> dict:
        return {"source_file": self.path.name, "source_sha256": self.sha256,
                "canvas_size": list(self.size), "color_depth": self.depth,
                "grid_origin": list(self.grid_origin), "grid_size": list(self.grid_size),
                "frame_count": len(self.frames), "durations_ms": [f["duration_ms"] for f in self.frames],
                "layers": self.layers, "tags": self.tags, "slices": self.slices,
                "palette": [list(color) for color in self.palette], "chunk_counts": self.chunks}


def export_aseprite(source: str | Path, output: str | Path) -> dict:
    document, output = AsepriteDocument(source), Path(output)
    output.mkdir(parents=True, exist_ok=True)
    for index in range(len(document.frames)):
        document.composite(index).save(output / f"frame_{index:03d}.png")
        for layer_index, layer in enumerate(document.layers):
            if layer["type"] != 0:
                continue
            target = output / "layers" / f"{layer_index:02d}_{_name(layer['name'])}"
            target.mkdir(parents=True, exist_ok=True)
            document.layer_image(index, layer_index).save(target / f"frame_{index:03d}.png")
    metadata = document.metadata()
    (output / "metadata.json").write_text(json.dumps(metadata, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    return metadata


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    result = export_aseprite(args.source, args.output)
    print(json.dumps({key: result[key] for key in ["canvas_size", "frame_count", "durations_ms", "layers"]}, ensure_ascii=False))
