from pathlib import Path

from PIL import Image, ImageFile


ROOT = Path(__file__).resolve().parents[2]
ICON = ROOT / "src" / "assets" / "images" / "AppIcon.png"

# The checked-in source has a damaged IDAT stream. Pillow can recover the
# decoded rows for a test build; save a clean RGBA PNG for the launcher tool.
ImageFile.LOAD_TRUNCATED_IMAGES = True

with Image.open(ICON) as source:
    source.load()
    normalized = source.convert("RGBA")
    if normalized.width < 128 or normalized.height < 128:
        raise RuntimeError("Recovered launcher icon is unexpectedly small.")
    normalized.save(ICON, format="PNG", optimize=True)
    print(
        "Recovered and normalized launcher icon: "
        f"{normalized.width}x{normalized.height} RGBA"
    )
