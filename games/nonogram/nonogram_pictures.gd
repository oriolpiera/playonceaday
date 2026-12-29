class_name NonogramPictures
extends RefCounted
## Hand-drawn monochrome pixel pictures for Nonogram boards.
## Expands the Pixel Pop picture themes into binary masks at 5x5..12x12.
## Rows use '#' for filled and '.' for empty; every picture is square.

const PICTURES := [
	# --- 5x5 ------------------------------------------------------------------
	{
		"name": "heart",
		"size": 5,
		"rows": [
			".##..",
			"####.",
			"#####",
			".####",
			"..###",
		],
	},
	{
		"name": "house",
		"size": 5,
		"rows": [
			"..#..",
			".###.",
			"#####",
			"#.#.#",
			"#.#.#",
		],
	},
	{
		"name": "tree",
		"size": 5,
		"rows": [
			"..#..",
			".###.",
			"#####",
			"..#..",
			"..#..",
		],
	},
	{
		"name": "cat",
		"size": 5,
		"rows": [
			"#...#",
			"#####",
			"#.#.#",
			"#####",
			".#.#.",
		],
	},
	# --- 6x6 ------------------------------------------------------------------
	{
		"name": "flower",
		"size": 6,
		"rows": [
			"..##..",
			".####.",
			"#.##.#",
			".####.",
			"..##..",
			"..#...",
		],
	},
	{
		"name": "smiley",
		"size": 6,
		"rows": [
			".####.",
			"######",
			"#.##.#",
			"######",
			"#....#",
			".####.",
		],
	},
	{
		"name": "mushroom",
		"size": 6,
		"rows": [
			"..##..",
			".####.",
			"######",
			"..##..",
			".####.",
			"......",
		],
	},
	{
		"name": "pine",
		"size": 6,
		"rows": [
			"...#..",
			"..###.",
			".#####",
			"..###.",
			".#####",
			"...#..",
		],
	},
	# --- 7x7 ------------------------------------------------------------------
	{
		"name": "crown",
		"size": 7,
		"rows": [
			"#..#..#",
			"##.#.##",
			"#######",
			"#######",
			".#####.",
			"..###..",
			".......",
		],
	},
	{
		"name": "rocket",
		"size": 7,
		"rows": [
			"...#...",
			"..###..",
			"..#.#..",
			"..###..",
			".####..",
			".#.#...",
			"#......",
		],
	},
	{
		"name": "butterfly",
		"size": 7,
		"rows": [
			"##...##",
			"###.###",
			".#####.",
			"..###..",
			".#####.",
			"###.###",
			"##...##",
		],
	},
	{
		"name": "key",
		"size": 7,
		"rows": [
			"###....",
			"#.#....",
			"###....",
			".#.....",
			".#.....",
			".##....",
			"..#....",
		],
	},
	# --- 8x8 ------------------------------------------------------------------
	{
		"name": "sailboat",
		"size": 8,
		"rows": [
			"...#....",
			"..##....",
			"..###...",
			".####...",
			".#####..",
			"#######.",
			"...#....",
			"..###...",
		],
	},
	{
		"name": "fish",
		"size": 8,
		"rows": [
			"..##....",
			".####...",
			"#.##.#..",
			"######.#",
			"########",
			"#.##.#..",
			".####...",
			"..##....",
		],
	},
	{
		"name": "duck",
		"size": 8,
		"rows": [
			"..##....",
			".####...",
			"######..",
			"..####..",
			"...####.",
			"..######",
			"..#####.",
			"...###..",
		],
	},
	{
		"name": "note",
		"size": 8,
		"rows": [
			"....####",
			"....####",
			"....#..#",
			"....#...",
			"....#...",
			"..###...",
			".####...",
			".###....",
		],
	},
	# --- 10x10 ----------------------------------------------------------------
	{
		"name": "sailboat_large",
		"size": 10,
		"rows": [
			"....#.....",
			"....##....",
			"...###....",
			"..####....",
			".#####....",
			"#######...",
			"...#......",
			"...#......",
			"...#......",
			"..###.....",
		],
	},
	{
		"name": "penguin",
		"size": 10,
		"rows": [
			"...####...",
			"..######..",
			"..#.##.#..",
			"..######..",
			"...####...",
			"..######..",
			".########.",
			".#.####.#.",
			".#.####.#.",
			"..##..##..",
		],
	},
	{
		"name": "rocket_large",
		"size": 10,
		"rows": [
			"....##....",
			"...####...",
			"...####...",
			"...####...",
			"...####...",
			"..##..##..",
			"..#....#..",
			".#......#.",
			".#......#.",
			"..........",
		],
	},
	{
		"name": "tree_large",
		"size": 10,
		"rows": [
			"....#.....",
			"...###....",
			"..#####...",
			".#######..",
			"...###....",
			"...###....",
			"...###....",
			"...###....",
			"..#####...",
			"..........",
		],
	},
	# --- 12x12 ----------------------------------------------------------------
	{
		"name": "castle",
		"size": 12,
		"rows": [
			".#..#..#....",
			".###.###....",
			".########...",
			"#..#..#..#..",
			"#..#..#..#..",
			"#..#..#..#..",
			"############",
			"#..........#",
			"#..##..##..#",
			"#..........#",
			"#..........#",
			"############",
		],
	},
	{
		"name": "whale",
		"size": 12,
		"rows": [
			"............",
			"....##..#...",
			"...####.#...",
			"..######....",
			".########.#.",
			"##########..",
			"###########.",
			".##########.",
			"..########..",
			"...###.##...",
			"............",
			"............",
		],
	},
	{
		"name": "butterfly_large",
		"size": 12,
		"rows": [
			"##........##",
			"###......###",
			"####....####",
			".##########.",
			"..########..",
			"...######...",
			"...######...",
			"..########..",
			".##########.",
			"####....####",
			"###......###",
			"##........##",
		],
	},
	{
		"name": "gingerbread",
		"size": 12,
		"rows": [
			"...######...",
			"...######...",
			"..#.#..#.#..",
			"...######...",
			"....#..#....",
			"..########..",
			".##########.",
			"....####....",
			"....####....",
			"....#..#....",
			"...##..##...",
			"............",
		],
	},
]


static func by_name(picture_name: String) -> Dictionary:
	for picture in PICTURES:
		if str(picture["name"]) == picture_name:
			return picture
	return {}


static func for_size(size: int) -> Array:
	var out: Array = []
	for picture in PICTURES:
		if int(picture["size"]) == size:
			out.append(picture)
	return out


static func size_of(picture: Dictionary) -> int:
	return int(picture["size"])


static func mask_for(picture: Dictionary) -> PackedByteArray:
	var n := size_of(picture)
	var out := PackedByteArray()
	out.resize(n * n)
	var rows: Array = picture["rows"]
	for y in n:
		var row := str(rows[y])
		for x in n:
			out[y * n + x] = 1 if row.substr(x, 1) == "#" else 0
	return out


static func filled_count(picture: Dictionary) -> int:
	var mask := mask_for(picture)
	var count := 0
	for v in mask:
		count += int(v)
	return count


## Expected mask for a generator fallback name: `seed_bar_<n>` fills the middle
## row; `seed_bar_<n>_<y>` fills row y. Returns an empty array for invalid names.
static func fallback_mask(n: int, picture_name: String) -> PackedByteArray:
	var base := "seed_bar_%d" % n
	var bar_y := -1
	if picture_name == base:
		bar_y = n / 2
	elif picture_name.begins_with(base + "_"):
		var suffix := picture_name.substr(base.length() + 1)
		if suffix.is_empty() or not suffix.is_valid_int():
			return PackedByteArray()
		bar_y = int(suffix)
	else:
		return PackedByteArray()
	if bar_y < 0 or bar_y >= n:
		return PackedByteArray()
	var mask := PackedByteArray()
	mask.resize(n * n)
	for x in n:
		mask[bar_y * n + x] = 1
	return mask
