"""The one palette every model uses (sRGB hex). Keeping it here is what keeps the art cohesive."""
SNOW, SNOW_SHADE, SNOW_BLUE = "f6f9ff", "e3ecfb", "c9dbf7"
PINE = ["1e4a50", "24595a", "2f6d66", "3d8375"]
TRUNK, TRUNK_D = "6a4b3c", "4c362f"
LARCH = ["d98a34", "e8a546", "c9772a", "f0b95c"]
DEAD = ["7b6a63", "685851"]
ROCK = ["565568", "656274", "77707f", "8a7d86"]
WOOD, WOOD_D, WOOD_L, WOOD_R = "a86a43", "7d4a33", "cf9560", "8f3f35"
STONE = ["767486", "8a8797", "9c97a3"]
METAL, METAL_D, METAL_L = "93a0b4", "3b4458", "c6d0de"
CORAL, ORANGE, TEAL, YELLOW, NAVY, PINK, BLUE = "ff5a4e", "ff9f43", "17b8b0", "ffd166", "22305c", "f0488d", "2f7df6"
WHITE, BLACK = "ffffff", "1b1f2b"
GLOW_WARM, GLOW_CYAN, GLOW_PINK, GLOW_LIME = "ffc56b", "4df3ff", "ff4fa3", "b6ff5c"
ICE = ["8fd0ea", "a9def2", "74bfe0", "c9eefb"]


def lin(hexs, a=1.0):
    """sRGB hex to linear RGBA (glTF stores vertex colours linearly)."""
    c = [int(hexs[i:i + 2], 16) / 255.0 for i in (0, 2, 4)]
    return tuple((v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4) for v in c) + (a,)
