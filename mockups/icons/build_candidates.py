#!/usr/bin/env python3
"""码上 / MessAuto Next 主图标候选草图（PIL 1024 squircle 容器）
运行：env -u PYTHONPATH /usr/bin/python3 build_candidates.py
"""
from PIL import Image, ImageDraw, ImageFont, ImageFilter
import os

S, SS = 1024, 2
W = S * SS
MARGIN, RAD = 84, 188
OUT = os.path.dirname(os.path.abspath(__file__))

ARIAL_R = "/System/Library/Fonts/Supplemental/Arial Rounded Bold.ttf"
SONGTI = "/System/Library/Fonts/Supplemental/Songti.ttc"


def vgrad(top, bottom):
    strip = Image.new("RGB", (1, W))
    for y in range(W):
        t = y / (W - 1)
        strip.putpixel((0, y), tuple(round(a + (b - a) * t) for a, b in zip(top, bottom)))
    return strip.resize((W, W), Image.LANCZOS).convert("RGBA")


def container(bg):
    canvas = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    sh = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    ImageDraw.Draw(sh).rounded_rectangle(
        [MARGIN * SS, (MARGIN + 14) * SS, (S - MARGIN) * SS, (S - MARGIN + 14) * SS],
        radius=RAD * SS, fill=(0, 0, 0, 70))
    canvas = Image.alpha_composite(canvas, sh.filter(ImageFilter.GaussianBlur(16 * SS)))
    mask = Image.new("L", (W, W), 0)
    ImageDraw.Draw(mask).rounded_rectangle(
        [MARGIN * SS, MARGIN * SS, (S - MARGIN) * SS, (S - MARGIN) * SS],
        radius=RAD * SS, fill=255)
    canvas.paste(bg, (0, 0), mask)
    rim = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    ImageDraw.Draw(rim).rounded_rectangle(
        [MARGIN * SS + 3, MARGIN * SS + 3, (S - MARGIN) * SS - 3, (S - MARGIN) * SS - 3],
        radius=(RAD - 3) * SS, outline=(255, 255, 255, 46), width=3 * SS)
    return Image.alpha_composite(canvas, rim)


def P(v):
    return round(v * SS)


def centered_text(layer, text, font_path, size, color, cx, cy, max_w=None, index=0):
    size_px = size * SS
    tmp_d = ImageDraw.Draw(Image.new("L", (8, 8)))
    while True:
        f = ImageFont.truetype(font_path, size_px, index=index)
        bb = tmp_d.textbbox((0, 0), text, font=f)
        w, h = bb[2] - bb[0], bb[3] - bb[1]
        if max_w is None or w <= max_w * SS or size_px <= 40:
            break
        size_px -= 4 * SS
    x = cx * SS - w / 2 - bb[0]
    y = cy * SS - h / 2 - bb[1]
    ImageDraw.Draw(layer).text((x, y), text, font=f, fill=color)
    return w / SS, h / SS


def candidate_a():
    """蓝 · 气泡码：蓝色渐变容器 + 白色气泡 + 123"""
    layer = container(vgrad((72, 150, 255), (23, 84, 214)))
    d = ImageDraw.Draw(layer)
    d.rounded_rectangle([P(212), P(258), P(812), P(718)], radius=P(112), fill=(255, 255, 255, 255))
    d.polygon([(P(340), P(700)), (P(272), P(822)), (P(442), P(712))], fill=(255, 255, 255, 255))
    centered_text(layer, "123", ARIAL_R, 300, (27, 86, 214, 255), 512, 488, max_w=490)
    return layer.resize((S, S), Image.LANCZOS)


def candidate_b():
    """暖 · 信封码：琥珀橙渐变 + 白色信封 + 橙色折线 + 123"""
    layer = container(vgrad((255, 183, 77), (240, 116, 20)))
    d = ImageDraw.Draw(layer)
    d.rounded_rectangle([P(232), P(330), P(792), P(730)], radius=P(72), fill=(255, 255, 255, 255))
    d.line([(P(284), P(374)), (P(512), P(556)), (P(740), P(374))],
           fill=(240, 122, 22, 255), width=P(34), joint="curve")
    centered_text(layer, "123", ARIAL_R, 170, (31, 41, 55, 255), 512, 638, max_w=340)
    return layer.resize((S, S), Image.LANCZOS)


def candidate_b_next():
    """暖 · 信封 NEXT：B 改版，去掉数字改 NEXT 字样"""
    layer = container(vgrad((255, 183, 77), (240, 116, 20)))
    d = ImageDraw.Draw(layer)
    d.rounded_rectangle([P(232), P(330), P(792), P(730)], radius=P(72), fill=(255, 255, 255, 255))
    d.line([(P(284), P(374)), (P(512), P(548)), (P(740), P(374))],
           fill=(240, 122, 22, 255), width=P(34), joint="curve")
    centered_text(layer, "NEXT", ARIAL_R, 200, (31, 41, 55, 255), 512, 636, max_w=410)
    return layer.resize((S, S), Image.LANCZOS)


def candidate_c():
    """印 · 码：纸色容器 + 墨绿印章 + 宋体「码」"""
    layer = container(vgrad((252, 248, 240), (236, 227, 210)))
    d = ImageDraw.Draw(layer)
    d.rounded_rectangle([P(282), P(250), P(742), P(710)], radius=P(84), fill=(29, 91, 76, 255))
    centered_text(layer, "码", SONGTI, 320, (250, 246, 238, 255), 512, 478, max_w=370, index=0)
    return layer.resize((S, S), Image.LANCZOS)


def flat(im, bg=(245, 245, 245)):
    out = Image.new("RGB", im.size, bg)
    out.paste(im, (0, 0), im)
    return out


def main():
    cands = {
        "A_blue_bubble": candidate_a(),
        "B_warm_envelope": candidate_b(),
        "B2_warm_next": candidate_b_next(),
        "C_seal_code": candidate_c(),
    }
    for name, im in cands.items():
        im.save(os.path.join(OUT, f"candidate_{name}.png"))
        flat(im).resize((512, 512), Image.LANCZOS).save(
            os.path.join(OUT, f"preview_{name}_512.png"))
        flat(im).resize((200, 200), Image.LANCZOS).save(
            os.path.join(OUT, f"qc_{name}_200.jpg"), quality=55)

    # contact sheet: light + dark strips, 200 preview + 128/64/32 thumbs
    cols = list(cands.values())
    colw, sheet_pad = 460, 24
    sw = colw * len(cols) + sheet_pad * 2
    row_h = 360
    sheet = Image.new("RGB", (sw, row_h * 2), (255, 255, 255))
    for ri, bg in enumerate([(245, 245, 245), (30, 30, 30)]):
        strip = Image.new("RGB", (sw, row_h), bg)
        for ci, im in enumerate(cols):
            x0 = ci * colw + sheet_pad
            prev = flat(im, bg).resize((200, 200), Image.LANCZOS)
            strip.paste(prev, (x0, 24))
            x = x0
            for size in (128, 64, 32):
                th = im.resize((size, size), Image.LANCZOS)
                bgim = Image.new("RGB", (size, size), bg)
                bgim.paste(th, (0, 0), th)
                strip.paste(bgim, (x + (0 if size == 128 else 0), 250))
                x += size + 24
        sheet.paste(strip, (0, ri * row_h))
    sheet.save(os.path.join(OUT, "contact_sheet.png"))
    print("done:", list(cands.keys()))


if __name__ == "__main__":
    main()
