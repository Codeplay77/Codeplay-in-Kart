"""Gera o ícone do jogo a partir das artes de docs/brand/ (ver CREDITS.md):
- assets/ui/app_icon.png (512: ícone do projeto e da loja) e app_icon.ico (Windows);
- assets/ui/android/: ícone legado e camadas do ícone adaptativo, usados pelos presets do Android.
Requer Pillow.
"""
from pathlib import Path
from PIL import Image, ImageFilter

root = Path(__file__).resolve().parents[2]
ui = root / "assets/ui"
android = ui / "android"
android.mkdir(exist_ok=True)
LANCZOS = Image.Resampling.LANCZOS
art = Image.open(root / "docs/brand/icone-kart-3d.png").convert("RGBA")

icon = art.resize((512, 512), LANCZOS)
icon.save(ui / "app_icon.png")
icon.save(ui / "app_icon.ico", sizes=[(n, n) for n in (16, 24, 32, 48, 64, 128, 256)])
art.resize((192, 192), LANCZOS).save(android / "icon_192.png")

# Ícone adaptativo: das camadas de 432, o aparelho mostra o centro de 288, recortado em círculo ou outra
# forma. A arte ocupa um pouco mais que esse centro; o resto da camada (visto só em animações) é ela borrada.
bg = art.resize((432, 432), LANCZOS).filter(ImageFilter.GaussianBlur(16))
bg.paste(art.resize((296, 296), LANCZOS), (68, 68))
bg.save(android / "icon_background_432.png")
Image.new("RGBA", (432, 432)).save(android / "icon_foreground_432.png")  # vazia: a arte está no fundo

# Monocromático (ícones temáticos do Android 13+): o branco da silhueta vira opaco e o preto, transparente.
# Largura 220 deixa o ponto mais distante a ~133 px do centro, a zona segura (círculo de 264).
mono = Image.open(root / "docs/brand/icone-kart-mono.png").convert("L")
mono = mono.point(lambda v: max(0, min(255, (v - 24) * 255 // 208)))  # tira o ruído do preto
mono = mono.crop(mono.getbbox())
mono.thumbnail((220, 220), LANCZOS)
silhouette = Image.new("RGBA", mono.size, "white")
silhouette.putalpha(mono)
layer = Image.new("RGBA", (432, 432))
layer.paste(silhouette, ((432 - mono.width) // 2, (432 - mono.height) // 2))
layer.save(android / "icon_monochrome_432.png")
print("Ícones gerados.")
