class_name PixelPictures
extends RefCounted
## Hand-drawn simple pixel pictures for Pixel Pop boards.
## Letters map to the shared palette: P pink, B blue, G green, Y yellow,
## V violet, O orange, C cyan, W white, D dark, N brown, T tan, R red.
## Each picture uses exactly `size x size` pixels and the exact colour count of its
## difficulty bucket (3..12 palette colours).

const LETTER_TO_INDEX := {
	"P": 0, "B": 1, "G": 2, "Y": 3, "V": 4, "O": 5, "C": 6,
	"W": 7, "D": 8, "N": 9, "T": 10, "R": 11,
}

const PICTURES := [
	# --- 4x4, 3 colours ---------------------------------------------------------
	# --- 5x5, 4 colours ---------------------------------------------------------
	# --- 6x6, 4 colours ---------------------------------------------------------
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
	# --- 8x8, 5 colours ---------------------------------------------------------
	# --- 13x13, 6 colours -------------------------------------------------------
	{
		"name": "big_house",
		"rows": [
			"BBWWWBBBBBBBW",
			"BBWBPPPPPYWWB",
			"BBPPPPPPVWYYY",
			"BBPPPPPPVVPYB",
			"BPPPPPPPVVPPB",
			"PPPPPPPPPPPPP",
			"BBBOOOOOOOBBB",
			"BBBVCOOOCYBBB",
			"BBBYCVVVCYBBB",
			"BGBOOVVVOOBGB",
			"GPPOOVVVOOPPG",
			"PGGGGGGGGGGGP",
			"GGGGGGGGGGGGG",
		],
	},
	{
		"name": "sailboat",
		"rows": [
			"BBBBBBBBBBBBB",
			"BBBBBBOGGYYYB",
			"BBPWWBOGWWPPB",
			"BBPPYWOPPPPPB",
			"BBBYWYOPPPPBB",
			"BBYYYYOPPPBBB",
			"BYYYYYOPPBBBB",
			"BYYYYYOPBBBBB",
			"BBOOOOOOOOOBB",
			"VGOOOOOOOOCVV",
			"VGCOOOOOOGVVV",
			"VVVVVVCBVVVCV",
			"VVGCVVVVGVVVV",
		],
	},
	{
		"name": "fox_face",
		"rows": [
			"BBBBBBBBBBBBB",
			"BBCBBBBBBBCBB",
			"BBOOPBBBOOPBB",
			"BOOPPOOOPPOOB",
			"BOOOOOOOOOOOB",
			"BOOOVOOOVOOOB",
			"BOWWWOVOWWWOB",
			"BOWWWWWWWWWOB",
			"BBOWWWWWWWOBB",
			"BBBOOWWWOOBBB",
			"GGGGGYYYGGGGG",
			"GGGGGGGGGGGGG",
			"GGGGGGGGGGGGG",
		],
	},
	{
		"name": "space_rocket",
		"rows": [
			"VVVVVVVPPPVVVVVVV",
			"VVVVYVPPPPPVVCVVV",
			"VYVVVPPPPPPPVVVVV",
			"VVVVPPPPPPPPPVVVV",
			"VVVVVVBBCCCVVVVYV",
			"VVVVVVBBCCCVVVVVV",
			"VVCVVVBBYBCVVVVVV",
			"VVVVVVBYBYCVVVVVV",
			"VVVVVVBBYBCVVVVYV",
			"VVVVVVBBCCCVVVVVV",
			"VVVVVVPPPPPVVVVVV",
			"VVVVOOBOOOCOOOOOV",
			"VYVOOOBBCCCOOOBBB",
			"VVOOOOBBCCCOOOOOV",
			"VVVVVVYYYYYYVVVVV",
			"GGGGGGGOPOGGGGGGG",
			"GGGGGGGGGGGGGGGGG",
		],
	},
	{
		"name": "big_butterfly",
		"rows": [
			"BBBBBBBBBBBBBBBBB",
			"BYBBBBYBCBYBBBBYB",
			"BBBBBBBYBYBBBBBBB",
			"BBBPPPPPGBPPPPPBB",
			"BBCPPPPGGGPPPCPPB",
			"BBPPOOOPGPPOOOPPB",
			"BPPOYYOPGPPOYYOPB",
			"BBPPOOOGGGPOOOPPB",
			"BBPPPPPGGGPPPPPPB",
			"BBBCVVVGGGVVVVCBB",
			"BBBVVVVGGGVVVVVBB",
			"BBBVVCCVGVVCCVVBB",
			"BBBVVCCVGVVCCVVBB",
			"BBBVVVVVBBVVVVVBB",
			"BBBBVVVVBBVVVVBBB",
			"BYBBBBBBBBBBBBBYB",
			"BBBBBBBBBBBBBBBBB",
		],
	},
	{
		"name": "rocket_voyage",
		"rows": [
			"VVVVVVVVVVVVVVVVV",
			"VBGGBVVVVVVVBGGBV",
			"VBGGBVVVVPPVBGGBV",
			"VVVVVVVVPPPVVVVVV",
			"VVVVVVVCPPPVVVVVV",
			"VVVVVVVCCCCVVVVVV",
			"VVVVVVCCVCCVVVVVV",
			"VVVVVVCCCCCVVVVVV",
			"VVVVVVCCCCVVVVVVV",
			"VVVVVVCCCCVVVVVVV",
			"VVVVVPPCPCPVVVVVV",
			"VVVVVPPVPVPVVVVVV",
			"VVVVVPVYYVVVVVVVV",
			"VVVVVVVOYVVVVGGGV",
			"VVVVVVVVVVVVBGGGB",
			"VVVVVVVVVVVVVGGGV",
			"VVVVVVVVVVVVVVVVV",
		],
	},
	{
		"name": "meadow_fox",
		"rows": [
			"BBBBBBBBBBBBBBBBBBBBBBBBB",
			"BBBBBBBBBBBBBBBBBBBBBBBBB",
			"BBBBBBBBBBBBBBBBBBBBBBBBB",
			"BBBBBBBBBBBBBBBBBBBBBBBBB",
			"BBBBBBBDDDBBBBBDDBBBBBBBB",
			"BBBBBBBDPOBBBBOPPBBBBBBBB",
			"BBBBBBBDPPOOOOOPPBBBBBBBB",
			"BBBBBBBDPOOOOOOPPBBBBBBBB",
			"BBBBBBBCOOOOOOOODBBBBBBBB",
			"BBBBBBBDOODOODOODBBBBBBBB",
			"BBBBBBBOOOOOOOWOOBBBBBBBB",
			"BBBBDDCCWWWDDWWWDBBBBBBBB",
			"BBBDWWWBBDWWWWDBBBDWWDBBB",
			"BBBDWWWWBBOTTODBBWWWWDBBC",
			"BBCDWWWOODYTTTODDOWWWDCCC",
			"CCCCWWOOODYYYTODOOOWWDCCC",
			"GGGGOOOOOOOYTDOOOOOOOGGGG",
			"GGGGDOOOOOOTTOOOOOOODGGGG",
			"GGGGGOOOOOONNOOOOOOOGGGGG",
			"GGGGGGDODDYDNODOOOODGGGGG",
			"GGGGGDDDDDDDDDDDDDDDGGGGG",
			"GGGRGGGGGDDDDDDDGGGGGVGGG",
			"GGRVRGGGGGGGGGGGGGGGVYVGG",
			"GGGRGGGGGGGGGGGGGGGGGVGGG",
			"GGGGGGGGGGGGGGGGGGGGGGGGG",
		],
	},
	{
		"name": "sprinkle_donut",
		"rows": [
			"BBBBBBBBBBBBBBBBBBBBBBBBB",
			"BBBBBBBBBBBBBBBBBBBBBBBBB",
			"BBBBBBBBBBBBBBBBBBBBBBBBB",
			"BBBBBBBBBBBBBBBBBBBBBBBBB",
			"BBBBBBBBBDDDDDDBBBBBBBBBB",
			"BBBBBBBBDPOPPPCPDBBBBBBBB",
			"BBBBBBBPPOPPPPGRPPDBBBBBB",
			"BBBBBBPPCPPPTPPOPPWBBBBBB",
			"BBBBBDPRDPPPPPPPCPPPBBBBB",
			"BBBBDPPOPPPDDDPPPRPPDBBBB",
			"BBBBDPPCPPDYYYDPPTPPDBBBB",
			"BBBBDPPRPPDDDDDDPOPPDBBBB",
			"BBBBDPPCPPBBBBBDPRPPDBBBB",
			"BBBBDPPOPPDBBBDPPCPPDBBBB",
			"BBBBDDPPRPPDBDPPPPPDDBBBB",
			"BBBBDYDPPPPCPPOPPPDYYBBBB",
			"BBBBBYYYPRPPPVPPTDYYBBBBB",
			"BBBBBDYYYDPPPPPPDYYDBBBBB",
			"BBBBBBDYYNYPPPDNYYDBBBBBB",
			"BBBBBBBDTTYYTYYTYDBBBBBBB",
			"BBBBBBBBBDDDDDDDBBBBBBBBB",
			"BBBBBBBBBBBBBBBBBBBBBBBBB",
			"BBBBBBBBBBBBBBBBBBBBBBBBB",
			"BBBBBBBBBBBBBBBBBBBBBBBBB",
			"BBBBBBBBBBBBBBBBBBBBBBBBB",
		],
	},
	{
		"name": "puzzle_4",
		"rows": [
			"BBBB",
			"BPPB",
			"BPPG",
			"BBBG",
		],
	},
	{
		"name": "mandala_4",
		"rows": [
			"BPPB",
			"PGGP",
			"PGGP",
			"BPPB",
		],
	},
	{
		"name": "diamond_4",
		"rows": [
			"PBBG",
			"BPGB",
			"BGPB",
			"GBBP",
		],
	},
	{
		"name": "mandala_5",
		"rows": [
			"BPPPB",
			"PGGGP",
			"PGYGP",
			"PGGGP",
			"BPPPB",
		],
	},
	{
		"name": "puzzle_5",
		"rows": [
			"BBBBB",
			"BPPPB",
			"BPPPG",
			"BPYPB",
			"BBBBB",
		],
	},
	{
		"name": "star_5",
		"rows": [
			"BBGBB",
			"BPYBP",
			"GPPPG",
			"BPYPB",
			"BBGBB",
		],
	},
	{
		"name": "mandala_6",
		"rows": [
			"BBPPBB",
			"BPPPPB",
			"PPGGPP",
			"PPGYPP",
			"BPPPPB",
			"BBPPBB",
		],
	},
	{
		"name": "puzzle_6",
		"rows": [
			"BBBBBB",
			"BPPPPB",
			"BPPPGP",
			"BPPYPG",
			"BPPPPB",
			"BBBBBB",
		],
	},
	{
		"name": "flower_6",
		"rows": [
			"BBGGBB",
			"BPPYPB",
			"PPYYPP",
			"BPPYPB",
			"BBGGBB",
			"BBGBGB",
		],
	},
	{
		"name": "mandala_8",
		"rows": [
			"BBPPPPBB",
			"BPPVVPPB",
			"PPVGGVPP",
			"PVGYYGVP",
			"PVGYYGVP",
			"PPVGGVPP",
			"BPPVVPPB",
			"BBPPPPBB",
		],
	},
	{
		"name": "puzzle_8",
		"rows": [
			"BBBBBBBB",
			"BGPPPPGB",
			"BPPVVPPB",
			"BPPVVPPB",
			"BPPYPPPB",
			"BPPPPPPB",
			"BPPPPPPB",
			"BBBBBBBB",
		],
	},
	{
		"name": "star_8",
		"rows": [
			"BBGYYGBB",
			"BGPPPPGB",
			"GPPVVPPG",
			"YPVVVVPY",
			"YPVVVVPY",
			"GPPVVPPG",
			"BGPPPPGB",
			"BBGYYGBB",
		],
	},
	# --- extra fun pictures -----------------------------------------------------
	{
		"name": "beach_ball_4",
		"rows": [
			"GPPG",
			"PBBP",
			"PBBP",
			"GPPG",
		],
	},
	{
		"name": "ice_cream_5",
		"rows": [
			"BPPPB",
			"PGGGP",
			"BPPPB",
			"BYYYB",
			"BBYBB",
		],
	},
	{
		"name": "frog_6",
		"rows": [
			"BBBBBB",
			"BGGGGB",
			"GYGGYG",
			"BGGGGB",
			"BGPPGB",
			"BBBBBB",
		],
	},
	{
		"name": "beach_umbrella_8",
		"rows": [
			"BBBBBBBB",
			"BBPPPPBB",
			"BPPYYPPB",
			"PPYVVYPP",
			"BBBBVBBB",
			"YYYVYYYY",
			"YGGYYYYY",
			"YGGYYYYY",
		],
	},
	{
		"name": "crab_13",
		"rows": [
			"BBBBBBBBBBBBB",
			"BBBBBBCBBBBBB",
			"BBBCCBBBBBCBB",
			"BBBCBBBBBCBBB",
			"VVBBBBBBBBBVV",
			"VVBBWOVOWBBVV",
			"GGBVBOOOBVBGG",
			"GGOOOOOOOOOGG",
			"GOBOVOOOVOGOG",
			"GOBBOOOOOBBOG",
			"GGOYBOYOBYOGG",
			"YYPPYYYYYYYPY",
			"YPYYYYYYYYPYY",
		],
	},
	{
		"name": "beach_day_25",
		"rows": [
			"BBBBBBBBBBBBBBBBBBBOOOBBB",
			"BBBBBBBBBBBBBBBBBBOYYYOBB",
			"BBBBBBBBBBWWWBBBBOYYYYYOB",
			"BBBBWWWBBWWWWWBBOYYYYYYYO",
			"BBBWWWWWBBBBBBBBOYYYYYYYO",
			"BBBBBBBDBDBBBBBBOYYYYYYYO",
			"BBDGDGBBDBBBBBBBBOYYYYYOB",
			"BBGDGBGBBBBBBBBBBBOYYYOBB",
			"BBGGBGGBBBBBBBBBBBBOOOBBB",
			"BGBGBGBGBBBBBBBBBBBBBBBBB",
			"WCCCNWCCCWWCCCWWCCCWWCCCW",
			"CCCCNCCCCCCCCCCCCCCCCCCCC",
			"CCCNNCCCCCCCCCCCCCCCCCCCC",
			"CCCNNCCCCCCCCCCCCCCCCCCCC",
			"CCNCCNCCCCCCCCCCCCCCCCCCC",
			"CCNCCNCCCCCCCCCCCCCCCCCCC",
			"CNCCCNCCCCCCCCCCCCCCCCCCC",
			"CNCCCNCCCTCCCTCCCTCCCTCCC",
			"NTTTTTTTTTTTTTTWTTTTTTTTT",
			"NTTTTTTTTTTTTPWWVVTTTTTTT",
			"TTTTTTTWTWTTTPYYVVTTTTOTT",
			"TTPTTTTRRRTTPPYYVVRTTOOOT",
			"TTTTTTTRRRTTTPYYVVTTTOOOT",
			"TTPTTTTTTTTTPPYYVVTPTTTTT",
			"TTTTTTPTTTTTTTTYTTTTTTTTT",
		],
	},

	# --- extra 25x25 12-colour picture -------------------------------------------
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
