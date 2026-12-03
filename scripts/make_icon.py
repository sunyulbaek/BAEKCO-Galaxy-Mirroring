"""BAEKCO Galaxy Mirroring 앱 아이콘 생성 (1024x1024 PNG)."""
import sys, math
from PIL import Image, ImageDraw, ImageFilter, ImageFont

S = 1024
out = sys.argv[1]

def lerp(a, b, t): return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(len(a)))

# 1) 배경: 딥 네이비 → 인디고 → 일렉트릭 블루 대각 그라데이션
bg = Image.new("RGBA", (S, S))
px = bg.load()
c1, c2, c3 = (10, 14, 40), (52, 32, 140), (20, 140, 255)
for y in range(S):
    for x in range(S):
        t = (x * 0.45 + y * 0.55) / S
        px[x, y] = (*(lerp(c1, c2, t / 0.6) if t < 0.6 else lerp(c2, c3, (t - 0.6) / 0.4)), 255)

# 은은한 광원
glow = Image.new("RGBA", (S, S), (0, 0, 0, 0))
ImageDraw.Draw(glow).ellipse((560, 80, 1100, 620), fill=(90, 200, 255, 90))
bg = Image.alpha_composite(bg, glow.filter(ImageFilter.GaussianBlur(120)))

layer = Image.new("RGBA", (S, S), (0, 0, 0, 0))
d = ImageDraw.Draw(layer)

# 2) 맥북 화면 (오른쪽 뒤) — 미러링 대상
lx0, ly0, lx1, ly1 = 330, 170, 880, 520
d.rounded_rectangle((lx0, ly0, lx1, ly1), 34, fill=(255, 255, 255, 40), outline=(255, 255, 255, 210), width=14)
d.rounded_rectangle((280, 520, 930, 558), 18, fill=(255, 255, 255, 200))
# 화면 속 미러링된 폰
d.rounded_rectangle((640, 215, 770, 475), 22, fill=(120, 220, 255, 120), outline=(200, 240, 255, 230), width=6)

# 3) 갤럭시 폰 (왼쪽 앞)
phone = Image.new("RGBA", (S, S), (0, 0, 0, 0))
pd = ImageDraw.Draw(phone)
px0, py0, px1, py1 = 170, 260, 410, 690
shadow = Image.new("RGBA", (S, S), (0, 0, 0, 0))
ImageDraw.Draw(shadow).rounded_rectangle((px0 + 18, py0 + 30, px1 + 18, py1 + 30), 46, fill=(0, 0, 0, 140))
shadow = shadow.filter(ImageFilter.GaussianBlur(26))
pd.rounded_rectangle((px0, py0, px1, py1), 46, fill=(250, 252, 255, 255))
scr = Image.new("RGBA", (S, S), (0, 0, 0, 0))
sp = scr.load()
for y in range(py0 + 22, py1 - 22):
    for x in range(px0 + 16, px1 - 16):
        t = (y - py0) / (py1 - py0)
        sp[x, y] = (*lerp((40, 120, 255), (120, 60, 230), t), 255)
mask = Image.new("L", (S, S), 0)
ImageDraw.Draw(mask).rounded_rectangle((px0 + 16, py0 + 22, px1 - 16, py1 - 22), 32, fill=255)
phone.paste(scr, (0, 0), mask)
pd.ellipse(((px0 + px1) // 2 - 8, py0 + 36, (px0 + px1) // 2 + 8, py0 + 52), fill=(15, 20, 40, 255))

# 4) 무선 신호 (폰 → 맥)
wifi = Image.new("RGBA", (S, S), (0, 0, 0, 0))
wd = ImageDraw.Draw(wifi)
cx, cy = 455, 380
for i, r in enumerate((55, 100, 145)):
    wd.arc((cx - r, cy - r, cx + r, cy + r), -55, 55, fill=(130, 235, 255, 255 - i * 45), width=20)
wd.ellipse((cx - 16, cy - 16, cx + 16, cy + 16), fill=(130, 235, 255, 255))

bg = Image.alpha_composite(bg, layer)
bg = Image.alpha_composite(bg, shadow)
bg = Image.alpha_composite(bg, phone)
bg = Image.alpha_composite(bg, wifi.filter(ImageFilter.GaussianBlur(1)))

# 5) 워드마크
f_brand = ImageFont.truetype("/System/Library/Fonts/Avenir Next.ttc", 120, index=8)   # Heavy
f_sub = ImageFont.truetype("/System/Library/Fonts/Avenir Next.ttc", 50, index=2)     # Medium
td = ImageDraw.Draw(bg)
td.text((512, 785), "BAEKCO", font=f_brand, fill=(255, 255, 255, 255), anchor="mm")
td.text((512, 875), "GALAXY MIRRORING", font=f_sub, fill=(190, 225, 255, 235), anchor="mm")

# 6) macOS 스쿼클 마스크 (824 그리드, 여백 포함)
icon = Image.new("RGBA", (S, S), (0, 0, 0, 0))
m = Image.new("L", (S, S), 0)
pad = 100
ImageDraw.Draw(m).rounded_rectangle((pad, pad, S - pad, S - pad), 185, fill=255)
content = bg.resize((S - 2 * pad, S - 2 * pad), Image.LANCZOS)
full = Image.new("RGBA", (S, S), (0, 0, 0, 0)); full.paste(content, (pad, pad))
sh = Image.new("RGBA", (S, S), (0, 0, 0, 0))
ImageDraw.Draw(sh).rounded_rectangle((pad, pad + 12, S - pad, S - pad + 12), 185, fill=(0, 0, 0, 110))
icon = Image.alpha_composite(icon, sh.filter(ImageFilter.GaussianBlur(18)))
icon.paste(full, (0, 0), m)
# 상단 하이라이트 테두리
hl = Image.new("RGBA", (S, S), (0, 0, 0, 0))
ImageDraw.Draw(hl).rounded_rectangle((pad, pad, S - pad, S - pad), 185, outline=(255, 255, 255, 60), width=4)
icon = Image.alpha_composite(icon, hl)
icon.save(out)
print("saved", out)
