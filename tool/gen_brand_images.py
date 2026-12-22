#!/usr/bin/env python3
"""Generates the app's PNG brand images from assets/brand/mobile-splash-01.svg.

    python3 tool/gen_brand_images.py

Needs ImageMagick 7 (`magick`, its built-in MSVG renderer is enough) and
Pillow. Writes:

- assets/icon/app_icon.png: the 1024 px iOS / legacy Android launcher icon,
  opaque navy with the symbol centred.
- assets/icon/app_icon_foreground.png: the Android adaptive foreground, the
  symbol on transparent inside the 66 dp safe circle (of 108 dp).
- assets/icon/app_icon_monochrome.png: the Android 13+ themed icon layer,
  the symbol's white silhouette at the same size and place as the
  foreground (Android only reads its alpha).
- assets/icon/splash_symbol.png: the native splash image for iOS and Android
  before 12: the symbol's 400-unit box at 120 dp (480 px, read as 4x).
- assets/icon/splash_android12.png: the Android 12+ splash icon, 288 dp
  (1152 px) with the same 120 dp symbol inside the 192 dp safe circle.
- android/app/src/main/res/drawable-*/ic_stat_notification.png: the status
  bar icon, a white silhouette of the symbol at every density, inside
  a 2 dp margin.

The splash symbol's 120 dp must match `_Splash.nativeSymbolSize` in
lib/features/splash/presentation/splash_screen.dart, so that the Flutter
splash starts exactly where the native one ends.

Then regenerate the launcher icons and the native splash (README, "App icons
and native splash").
"""
import subprocess
from io import BytesIO
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
SYMBOL = ROOT / "assets" / "brand" / "mobile-splash-01.svg"
ICON = ROOT / "assets" / "icon"
RES = ROOT / "android" / "app" / "src" / "main" / "res"

NAVY = (0x0B, 0x32, 0x5E)
TEAL = "#15a3a7"
VIEWBOX = 400  # The symbol SVG's viewBox is 0 0 400 400.
MASTER = 4800  # Render once at this size, then box-filter down.

# Native splash: the 400-unit box at 120 dp, read as xxxhdpi (4x).
SPLASH_SYMBOL_DP = 120


def render(svg: str) -> Image.Image:
    """The SVG's whole viewBox as a MASTER-pixel RGBA image."""
    density = MASTER / VIEWBOX * 96  # MSVG maps 96 dpi to one unit a pixel.
    png = subprocess.run(
        ["magick", "-background", "none", "-density", str(density),
         "MSVG:-", "png:-"],
        input=svg.encode(), capture_output=True, check=True,
    ).stdout
    image = Image.open(BytesIO(png)).convert("RGBA")
    assert image.size == (MASTER, MASTER), image.size
    return image


def max_radius(image: Image.Image) -> float:
    """The farthest drawn pixel from the centre, as a share of the width."""
    alpha = image.getchannel("A").reduce(8)  # Plenty for a radius.
    w, h = alpha.size
    cx, cy = w / 2, h / 2
    px = alpha.load()
    r2 = max(
        (x + 0.5 - cx) ** 2 + (y + 0.5 - cy) ** 2
        for y in range(h) for x in range(w) if px[x, y] > 0
    )
    return r2 ** 0.5 / w


def scaled(image: Image.Image, size: int) -> Image.Image:
    return image.resize((size, size), Image.Resampling.BOX)


def on_canvas(symbol: Image.Image, box: int, canvas: int, background=None):
    """[symbol]'s box at [box] px, centred on a [canvas] px square."""
    out = Image.new("RGBA", (canvas, canvas), background or (0, 0, 0, 0))
    offset = (canvas - box) // 2
    small = scaled(symbol, box)
    out.alpha_composite(small, (offset, offset))
    return out


def save(image: Image.Image, path: Path) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    image.save(path, optimize=True)
    print(f"{path.relative_to(ROOT)}  {image.size[0]}x{image.size[1]}")


def main() -> None:
    svg = SYMBOL.read_text()
    assert TEAL in svg, "expected the teal plane in the symbol"
    symbol = render(svg)
    silhouette = render(svg.replace(TEAL, "#ffffff"))
    r = max_radius(symbol)  # About 0.47 of the box.

    # iOS / legacy launcher icon: opaque navy, symbol box 66 % of the icon.
    icon = on_canvas(symbol, round(1024 * 0.66), 1024, NAVY + (255,))
    save(icon.convert("RGB"), ICON / "app_icon.png")

    # Adaptive foreground: 108 dp canvas, safe circle 66 dp. Keep the
    # farthest point at 92 % of the safe radius.
    safe = 1024 * 33 / 108
    adaptive = round(safe * 0.92 / r)
    save(on_canvas(symbol, adaptive, 1024), ICON / "app_icon_foreground.png")
    save(on_canvas(silhouette, adaptive, 1024),
         ICON / "app_icon_monochrome.png")

    # Native splash, iOS and Android before 12.
    box = SPLASH_SYMBOL_DP * 4
    save(on_canvas(symbol, box, box), ICON / "splash_symbol.png")

    # Android 12+: 288 dp icon, no icon background, safe circle 192 dp.
    assert r * box <= 96 * 4, "symbol leaves the Android 12 safe circle"
    save(on_canvas(symbol, box, 288 * 4), ICON / "splash_android12.png")

    # Status bar icon: 24 dp, the silhouette's bounds fitted into the
    # 20 dp live area (Android's 2 dp margin on every side).
    bounds = silhouette.getchannel("A").getbbox()
    crop = silhouette.crop(bounds)
    for name, scale in [("mdpi", 1), ("hdpi", 1.5), ("xhdpi", 2),
                        ("xxhdpi", 3), ("xxxhdpi", 4)]:
        canvas, live = round(24 * scale), 20 * scale
        k = live / max(crop.size)
        size = (round(crop.width * k), round(crop.height * k))
        small = crop.resize(size, Image.Resampling.BOX)
        out = Image.new("RGBA", (canvas, canvas), (0, 0, 0, 0))
        out.alpha_composite(
            small, ((canvas - size[0]) // 2, (canvas - size[1]) // 2))
        save(out, RES / f"drawable-{name}" / "ic_stat_notification.png")


if __name__ == "__main__":
    main()
