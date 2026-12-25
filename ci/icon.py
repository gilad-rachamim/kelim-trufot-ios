from PIL import Image, ImageDraw
S = 2048
im = Image.new("RGB", (S, S), (199, 226, 244))
d = ImageDraw.Draw(im)
for y in range(S):
    t = y / S
    d.line([(0, y), (S, y)], fill=(int(224 - 90 * t), int(242 - 62 * t), int(252 - 24 * t)))
rr = d.rounded_rectangle
# the organizer box: four compartments, the second one from the right is open
rr([150, 760, 1898, 1600], 130, fill=(18, 62, 92))
w, gap, x0 = 390, 36, 190
for i in range(4):
    x = x0 + i * (w + gap)
    if i == 2:
        rr([x, 820, x + w, 1540], 80, fill=(240, 249, 255))
        # lid raised
        d.polygon([(x + 10, 790), (x + 60, 300), (x + w - 60, 300), (x + w - 10, 790)], fill=(217, 119, 6))
        rr([x + 60, 250, x + w - 60, 370], 56, fill=(245, 158, 11))
        for cx, cy, a in ((x + 140, 1360, 0), (x + 265, 1190, 1)):
            d.ellipse([cx - 90, cy - 90, cx + 90, cy + 90], fill=(245, 158, 11))
            d.line([cx - 62, cy, cx + 62, cy], fill=(146, 64, 14), width=20)
    else:
        rr([x, 820, x + w, 1540], 80, fill=(251, 191, 36))
        rr([x + 40, 860, x + w - 40, 1500], 55, fill=(245, 158, 11))
        d.line([(x + 110, 1185), (x + 175, 1260), (x + 290, 1090)], fill=(80, 34, 4), width=52, joint="curve")
im.resize((1024, 1024), Image.LANCZOS).save("Assets.xcassets/AppIcon.appiconset/icon.png")
