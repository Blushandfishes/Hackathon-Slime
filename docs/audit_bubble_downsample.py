from pathlib import Path
from PIL import Image, ImageDraw
import json

root = Path(r'D:\Hackathon Slime')
blue = Image.open(root/'assets/bubbles/blue_water01/spritesheet.png').convert('RGBA').crop((120,0,144,24))
pearl = Image.open(root/'assets/bubbles/slowdevelopment/bubble.png').convert('RGBA')
canvas = Image.new('RGB',(800,420),(10,14,20))
d = ImageDraw.Draw(canvas)
variants = [('native',24,None),('nearest 8',8,Image.Resampling.NEAREST),('nearest 6',6,Image.Resampling.NEAREST),('box 6',6,Image.Resampling.BOX),('lanczos 6',6,Image.Resampling.LANCZOS)]
report = {}
for row,(name,im) in enumerate([('blue',blue),('pearl',pearl)]):
    report[name] = {'bbox':im.getbbox(),'unique_alpha':sorted(set(im.getchannel('A').getdata()))}
    for col,(label,size,filter) in enumerate(variants):
        small = im if filter is None else im.resize((size,size),filter)
        large = small.resize((144,144),Image.Resampling.NEAREST)
        canvas.paste(large,(col*160+8,row*210+32),large)
        d.text((col*160+8,row*210+8),name+' '+label,fill='white')
canvas.save(root/'docs/bubble_downsample_audit.png')
print(json.dumps(report))
