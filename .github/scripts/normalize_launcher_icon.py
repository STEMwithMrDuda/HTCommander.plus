from pathlib import Path

from PIL import Image


ROOT = Path(__file__).resolve().parents[2]
ICON = ROOT / "src" / "assets" / "images" / "AppIcon.png"

with Image.open(ICON) as source:
    source.load()
    normalized = source.convert("RGBA")
    normalized.save(ICON, format="PNG", optimize=True)
    print(f"Normalized launcher icon: {normalized.width}x{normalized.height} RGBA")
