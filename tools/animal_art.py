"""Generate high-craft pixel-art atlas for all 28 animals, 12 buildings, nest, and 95 distinct pasture items."""
import json
from pixel_art import ASSETS, write_atlas
from animal_sprites import build_all_animals
from animal_buildings import build_all_buildings
from animal_items import build_all_items


def main():
    data = json.loads((ASSETS.parent / "data" / "pasture.json").read_text(encoding="utf8"))
    build_all_animals()
    build_all_buildings()
    build_all_items(data["items"])
    write_atlas("animals", 512)


if __name__ == "__main__":
    main()
