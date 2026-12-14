from pathlib import Path
from PIL import Image
from rembg import remove

SPRITE_DIR = Path(__file__).resolve().parents[2] / "assets" / "sprites"


def process_sprites() -> None:
    if not SPRITE_DIR.exists():
        print(f"Sprite directory not found: {SPRITE_DIR}")
        return

    for ext in ("*.png", "*.jpg", "*.jpeg"):
        for file_path in SPRITE_DIR.rglob(ext):
            with open(file_path, "rb") as input_file:
                input_bytes = input_file.read()
                output_bytes = remove(input_bytes)

            output_path = file_path.with_suffix(".png")
            with open(output_path, "wb") as output_file:
                output_file.write(output_bytes)

            # Trim bounding transparent edges
            with Image.open(output_path) as img:
                rgba = img.convert("RGBA")
                bbox = rgba.getbbox()
                if bbox:
                    trimmed = rgba.crop(bbox)
                    trimmed.save(output_path, optimize=True)
            print(f"Processed: {output_path.relative_to(SPRITE_DIR)}")


if __name__ == "__main__":
    process_sprites()
