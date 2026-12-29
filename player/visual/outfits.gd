class_name Outfits
extends RefCounted
## Colour palettes and headgear. Slots: 0 jacket 1 jacket accent 2 pants 3 pants accent 4 gloves 5 boots 6 hat
## 7 hat accent 8 goggle frame 9 lens 10 skin 11 ski/board 12 ski accent 13 metal 14 black 15 white

const HATS := ["hat_helmet", "hat_beanie", "hat_cap", "hat_fox", "hat_horns", "hat_crown"]
const HAT_NAMES := ["Helmet", "Pom beanie", "Cap", "Fox", "Horns", "Crown"]

## name, unlock text (empty = free), 13 colours for slots 0..12
const LIST := [
	{"id": "sunset", "name": "Sunset", "need": 0, "c": ["ff5a4e", "ffb347", "2b3a67", "3c4f8a", "1d2440", "f4f6fb", "2b3a67", "ffb347", "20263d", "ffcf5c", "e8b08d", "ffb347", "ff5a4e"]},
	{"id": "glacier", "name": "Glacier", "need": 0, "c": ["1fb7b0", "eafcff", "24405c", "1fb7b0", "14263a", "24405c", "eafcff", "1fb7b0", "14263a", "7ce7ff", "c98a66", "eafcff", "1fb7b0"]},
	{"id": "mustard", "name": "Mustard", "need": 0, "c": ["f2b632", "3a3550", "5a5276", "f2b632", "3a3550", "3a3550", "f2b632", "ffffff", "3a3550", "ff8f5a", "8d5a40", "5a5276", "f2b632"]},
	{"id": "berry", "name": "Berry", "need": 3, "c": ["c2347f", "ff9ec7", "35205a", "c2347f", "35205a", "ff9ec7", "35205a", "ff9ec7", "1d1233", "b7f0ff", "f0c3a3", "ff9ec7", "7a2fd0"]},
	{"id": "forest", "name": "Backcountry", "need": 6, "c": ["3f7d5a", "e6c57f", "4a3b32", "2e2621", "2e2621", "6d5545", "e6c57f", "3f7d5a", "2e2621", "ffd98a", "a86f4e", "e6c57f", "3f7d5a"]},
	{"id": "neon", "name": "Neon Nights", "need": 10, "c": ["20242f", "39ffb6", "20242f", "ff3fa4", "39ffb6", "20242f", "ff3fa4", "39ffb6", "0c0e14", "39ffb6", "d99a78", "ff3fa4", "39ffb6"]},
	{"id": "patrol", "name": "Patrol", "need": 14, "c": ["d92f2f", "ffffff", "1c1f2a", "d92f2f", "1c1f2a", "1c1f2a", "ffffff", "d92f2f", "1c1f2a", "ffdd66", "e8b08d", "ffffff", "d92f2f"]},
	{"id": "retro", "name": "Retro '86", "need": 18, "c": ["7a4dff", "ffe14d", "ff4d8d", "4de1ff", "ffe14d", "ffffff", "4de1ff", "ff4d8d", "ffffff", "ff9f43", "f0c3a3", "ff4d8d", "4de1ff"]},
	{"id": "gold", "name": "Golden Reel", "need": 26, "c": ["f5c542", "fff3c4", "3b2f1c", "f5c542", "3b2f1c", "fff3c4", "f5c542", "ffffff", "3b2f1c", "ff7a3c", "8d5a40", "fff3c4", "f5c542"]},
]
const BASE := ["b9c3d3", "1a1d27", "ffffff"]   ## slots 13..15


static func palette(index: int) -> PackedColorArray:
	var p := PackedColorArray()
	for h: String in LIST[clampi(index, 0, LIST.size() - 1)].c:
		p.append(Color(h))
	for h: String in BASE:
		p.append(Color(h))
	return p
