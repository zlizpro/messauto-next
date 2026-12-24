#!/usr/bin/env python3
"""码上 最终图标资产：复制选定草图 B 为 1024 源图 + 生成菜单栏 template 图标
运行：env -u PYTHONPATH /usr/bin/python3 make_final_assets.py
"""
import os
from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.abspath(os.path.join(HERE, "..", "..", "assets"))
os.makedirs(OUT, exist_ok=True)

# 1) chosen candidate B2 (暖橙信封 NEXT) -> 1024 source
src = Image.open(os.path.join(HERE, "candidate_B2_warm_next.png")).convert("RGBA")
src.save(os.path.join(OUT, "AppIcon-1024.png"))

# 2) menu bar template icon (18pt + 36pt @2x), black + alpha only
def menubar_icon(px):
    ss = 8
    w = px * ss
    im = Image.new("RGBA", (w, w), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    u = w / 18.0
    lw = max(1, round(1.7 * u))
    # envelope outline
    d.rounded_rectangle([1.5 * u, 4.3 * u, 16.5 * u, 14.3 * u],
                        radius=2.2 * u, outline=(0, 0, 0, 255), width=lw)
    # flap V
    d.line([(3.4 * u, 6.3 * u), (9.0 * u, 10.4 * u), (14.6 * u, 6.3 * u)],
           fill=(0, 0, 0, 255), width=lw, joint="curve")
    return im.resize((px, px), Image.LANCZOS)

menubar_icon(18).save(os.path.join(OUT, "MenuBarIconTemplate.png"))
menubar_icon(36).save(os.path.join(OUT, "MenuBarIconTemplate@2x.png"))
print("assets written to", OUT)
