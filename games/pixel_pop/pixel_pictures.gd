class_name PixelPictures
extends RefCounted
## Hand-drawn simple pixel pictures for Pixel Pop boards.
## Letters map to the shared palette: P pink, B blue, G green, Y yellow, V violet.
## Each picture uses exactly `size x size` pixels and the exact colour count of its
## difficulty bucket (3, 4 or 5 palette colours).

const LETTER_TO_INDEX := {"P": 0, "B": 1, "G": 2, "Y": 3, "V": 4}

const PICTURES := [
	# --- 4x4, 3 colours ---------------------------------------------------------
	{
		"name": "heart",
		"rows": [
			"PGGP",
			"PPPP",
			"PBPP",
			"GPPG",
		],
	},
	{
		"name": "tulip",
		"rows": [
			"BPPB",
			"PPPP",
			"BGGB",
			"BGGB",
		],
	},
	{
		"name": "tiny_house",
		"rows": [
			"BPPB",
			"PPPP",
			"GGGG",
			"GPPG",
		],
	},
	# --- 5x5, 4 colours ---------------------------------------------------------
	{
		"name": "house",
		"rows": [
			"BBPBB",
			"BPPPB",
			"PPPPP",
			"BYYYB",
			"GYPYG",
		],
	},
	{
		"name": "cat",
		"rows": [
			"PYYYP",
			"YYYYY",
			"YGYGY",
			"YYPYY",
			"BYYYB",
		],
	},
	{
		"name": "strawberry",
		"rows": [
			"BGGGB",
			"PPPPP",
			"PYPYP",
			"PPYPP",
			"BPPPB",
		],
	},
	# --- 6x6, 4 colours ---------------------------------------------------------
	{
		"name": "flower",
		"rows": [
			"BBPPBB",
			"BPPPPB",
			"BPYYPB",
			"BPPPPB",
			"BBGGBB",
			"BGGGGB",
		],
	},
	{
		"name": "smiley",
		"rows": [
			"GYYYYG",
			"YYYYYY",
			"YBYYBY",
			"YYYYYY",
			"YPPPPY",
			"GYYYYG",
		],
	},
	{
		"name": "mushroom",
		"rows": [
			"BBPPBB",
			"BPPPPB",
			"PYPPYP",
			"BBYYBB",
			"BBYYBB",
			"GGGGGG",
		],
	},
	# --- 6x6, 5 colours ---------------------------------------------------------
	{
		"name": "owl",
		"rows": [
			"BVVVVB",
			"YYVVYY",
			"YBVVBY",
			"VVPPVV",
			"VVVVVV",
			"GGGGGG",
		],
	},
	{
		"name": "rocket",
		"rows": [
			"GBVVBG",
			"BPPPPB",
			"BPYYPB",
			"BPPPPB",
			"VVPPVV",
			"BYYYYB",
		],
	},
	{
		"name": "cake",
		"rows": [
			"BYBBYB",
			"BYBBYB",
			"VVVVVV",
			"PPPPPP",
			"PGPPGP",
			"GGGGGG",
		],
	},
	# --- 7x7, 5 colours ---------------------------------------------------------
	{
		"name": "crown",
		"rows": [
			"BYBVBYB",
			"BYYVYYB",
			"BYPVPYB",
			"VYYYYYV",
			"VVVVVVV",
			"BGGGGGB",
			"BBBBBBB",
		],
	},
	{
		"name": "big_rocket",
		"rows": [
			"GBBVBBG",
			"BBVPVBB",
			"BBPYPBB",
			"BBPYPBB",
			"BVPPPVB",
			"VVPPPVV",
			"BBYYYBB",
		],
	},
	{
		"name": "butterfly",
		"rows": [
			"GVVYVVG",
			"VPBYBPV",
			"PPBYBPP",
			"GVVYVVG",
			"PPBYBPP",
			"VPBYBPV",
			"GPVYVPG",
		],
	},
]


static func size_of(picture: Dictionary) -> int:
	return (picture["rows"] as Array).size()


static func color_count_of(picture: Dictionary) -> int:
	var seen := {}
	for row in picture["rows"]:
		for ch in str(row):
			seen[ch] = true
	return seen.size()


static func cells_for(picture: Dictionary) -> Array:
	var out: Array = []
	for row in picture["rows"]:
		for ch in str(row):
			out.append(int(LETTER_TO_INDEX[str(ch)]))
	return out


static func by_name(picture_name: String) -> Dictionary:
	for picture in PICTURES:
		if str(picture["name"]) == picture_name:
			return picture
	return {}


static func for_bucket(size: int, colors: int) -> Array:
	var out: Array = []
	for picture in PICTURES:
		if size_of(picture) == size and color_count_of(picture) == colors:
			out.append(picture)
	return out


static func pick(seed: int, size: int, colors: int) -> Dictionary:
	var pool := for_bucket(size, colors)
	assert(not pool.is_empty(), "No Pixel Pop picture for %dx%d with %d colours" % [size, size, colors])
	var rng := RandomNumberGenerator.new()
	rng.seed = seed ^ 0x51f15e
	var idx := rng.randi_range(0, pool.size() - 1)
	return pool[idx]
