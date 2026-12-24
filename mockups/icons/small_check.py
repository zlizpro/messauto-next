from PIL import Image

# B vs B2 small-size comparison: light + dark rows, 64 & 32 px
names = ["B_warm_envelope", "B2_warm_next"]
W = 2 * 170 + 20
sheet = Image.new("RGB", (W, 230), (255, 255, 255))
for ri, bg in enumerate([(245, 245, 245), (30, 30, 30)]):
    row = Image.new("RGB", (W, 110), bg)
    for ci, n in enumerate(names):
        im = Image.open(f"candidate_{n}.png").convert("RGBA")
        x = ci * 170 + 10
        for s in (64, 32):
            t = im.resize((s, s), Image.LANCZOS)
            b = Image.new("RGB", (s, s), bg)
            b.paste(t, (0, 0), t)
            row.paste(b, (x, 22))
            x += s + 14
    sheet.paste(row, (0, ri * 110 + 5))
sheet.save("b_compare_small.png")
im = Image.open("candidate_B2_warm_next.png").convert("RGBA")
im.resize((512, 512), Image.LANCZOS).save("preview_B2_warm_next_512a.png")
bg = Image.new("RGB", im.size, (245, 245, 245))
bg.paste(im, (0, 0), im)
bg.resize((200, 200), Image.LANCZOS).save("qc_B2_warm_next_200.jpg", quality=55)
print("ok")
