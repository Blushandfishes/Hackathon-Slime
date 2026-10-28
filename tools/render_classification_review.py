"""Create a numbered review sheet from existing 16px atlas cells."""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[1]
FONT = Path(r"C:\Windows\Fonts\msyh.ttc")


def main():
    font = ImageFont.truetype(str(FONT), 23)
    small = ImageFont.truetype(str(FONT), 19)
    heading = ImageFont.truetype(str(FONT), 30)
    board = Image.new("RGB", (1120, 820), (28, 32, 39))
    draw = ImageDraw.Draw(board)
    draw.text((24, 14), "素材用途确认（仅待确认项）", font=heading, fill="white")
    adve = Image.open(ROOT / "assets/tiles/adve/adve_objects_16.png").convert("RGBA")
    caves = Image.open(ROOT / "assets/tiles/cavesofgallet/objects_16.png").convert("RGBA")

    def stamp(atlas, coord, left, top, size=128):
        tile = atlas.crop((coord[0]*16, coord[1]*16, coord[0]*16+16, coord[1]*16+16))
        backing = Image.new("RGBA", (size, size))
        grid = ImageDraw.Draw(backing)
        for y in range(0, size, 16):
            for x in range(0, size, 16):
                shade = 67 if (x//16+y//16) % 2 else 53
                grid.rectangle((x, y, x+15, y+15), fill=(shade, shade, shade, 255))
        backing.alpha_composite(tile.resize((size, size), Image.Resampling.NEAREST))
        board.paste(backing.convert("RGB"), (left, top))

    panels = [(20, 68, 555, 382), (570, 68, 1100, 382),
              (20, 400, 555, 798), (570, 400, 1100, 798)]
    for rectangle in panels:
        draw.rounded_rectangle(rectangle, radius=12, fill=(37, 42, 51), outline=(85, 94, 107), width=2)
    draw.text((38, 84), "A  ADVE 红色人形", font=font, fill="white")
    stamp(adve, (23, 0), 54, 128)
    draw.text((210, 154), "角色 / 敌人？\n出生点标记？", font=font, fill=(221, 228, 237), spacing=12)
    draw.text((38, 292), "当前：混在普通装饰中", font=small, fill=(194, 203, 218))
    draw.text((38, 326), "原图坐标 (23,0)", font=small, fill=(154, 169, 191))

    draw.text((588, 84), "B  ADVE 绿色卷曲物", font=font, fill="white")
    stamp(adve, (23, 1), 604, 128)
    draw.text((760, 140), "植物装饰？\n可攀爬藤蔓？\n蛇类敌人？", font=font, fill=(221, 228, 237), spacing=7)
    draw.text((588, 292), "当前：混在普通装饰中", font=small, fill=(194, 203, 218))
    draw.text((588, 326), "原图坐标 (23,1)", font=small, fill=(154, 169, 191))

    draw.text((38, 418), "C  Caves 蓝色 / 橙色飞行生物", font=font, fill="white")
    for row, coords in enumerate([[(1, 5), (0, 6), (1, 6)], [(7, 3), (6, 4), (7, 4)]]):
        for column, coord in enumerate(coords):
            stamp(caves, coord, 46+column*145, 462+row*112, 96)
    draw.text((38, 700), "敌人 / 角色帧，还是环境装饰？", font=small, fill=(221, 228, 237))
    draw.text((38, 742), "当前：静态装饰；每色有三种姿态", font=small, fill=(194, 203, 218))

    draw.text((588, 418), "D  Caves 蓝色 / 绿色方块", font=font, fill="white")
    stamp(caves, (0, 7), 598, 488, 96)
    stamp(caves, (1, 7), 704, 488, 96)
    draw.text((832, 478), "实体箱体？\n交互机关？\n背景装饰？", font=font, fill=(221, 228, 237), spacing=10)
    draw.text((588, 658), "当前归入液体，画面用途不吻合", font=small, fill=(255, 201, 143))
    draw.text((588, 700), "需确认具体用途后修正分类", font=small, fill=(221, 228, 237))
    draw.text((588, 742), "原图坐标 (0,7)、(1,7)", font=small, fill=(154, 169, 191))
    output = ROOT / "docs/material_classification_questions.png"
    board.save(output)
    print(output)


if __name__ == "__main__":
    main()
