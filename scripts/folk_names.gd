extends RefCounted

enum Kind { FRUIT, SOUR_FRUIT, MUSHROOM, SICKENING_MUSHROOM, SHELLED_FRUIT, SHORE_GREENS, DRIED_GREENS, ROOT,
	LOG, FIRE, DRY_STICKS, DAMP_STICKS, BRANCHES, STONES, OPEN_PILE, ROCK_SHELTER, SHELL_WORK, FIBERS, DRYING_ROCK,
	TIDE_POOL, SLEEPING_MAT, HANDLED_SCRAPER, TUBER, CLEARING, WOODLAND, COAST, RIDGE }

# Each entry has things people can notice, words for the shape or use, and nicknames that fit the subject.
const PROFILES := {
	Kind.FRUIT: [["Rosy", "Round", "Red", "Sweet", "Juicy", "Bright", "Finger-Red"], ["Bites", "Drops", "Pops", "Fruit", "Beads"], ["Slurp Slurp", "Red Fingers", "Mouth Stains", "Sweet Pops"]],
	Kind.SOUR_FRUIT: [["Bitter", "Sour", "Puckered", "Belly-Twisting", "Tricky"], ["Drops", "Bites", "Fruit", "Mouthfuls"], ["Yuck Yuck", "Sour Pants", "Belly Knots", "Never Again", "Spit Spit"]],
	Kind.MUSHROOM: [["Soft", "Low", "Stubby", "Amber", "Spongy", "Squat"], ["Caps", "Tops", "Buttons", "Hats"], ["Dirt Hats", "Little Umbrellas", "Squish Squish"]],
	Kind.SICKENING_MUSHROOM: [["Spotted", "Speckled", "Bitter", "Belly-Twisting"], ["Caps", "Buttons", "Tops", "Hats"], ["Bad Hats", "Yuck Yuck", "Belly Knots", "Speckled Trouble"]],
	Kind.SHELLED_FRUIT: [["Hard", "Hairy", "Rough", "Round", "Hollow", "Thick"], ["Shells", "Knockers", "Balls", "Fruit"], ["Bonk Bonk", "Hairy Balls", "Thirst Balls", "Crack and Drink"]],
	Kind.SHORE_GREENS: [["Salt", "Wet", "Slippery", "Tide-Washed", "Water"], ["Greens", "Leaves", "Ribbons", "Bites"], ["Slurp Slurp", "Sea Tongues", "Salt Slips"]],
	Kind.DRIED_GREENS: [["Sun-Dried", "Papery", "Crisp", "Wrinkled", "Salt-Dry"], ["Strips", "Leaves", "Flakes", "Ribbons"], ["Crunch Crunch", "Sun Ribbons", "Dry Slurps"]],
	Kind.ROOT: [["Tough", "Dirt-Covered", "Pale", "Crooked", "Hidden", "Rough"], ["Roots", "Knobs", "Peels", "Bites"], ["Dirt Fingers", "Scrape Bites", "Underfoot Food"]],
	Kind.LOG: [["Long", "Heavy", "Fallen", "Old", "Barky", "Sleeping", "Hollow"], ["Trunk", "Timber", "Log", "Wood"], ["Long Sleeper", "Fallen Giant", "Big Dead Branch", "Wood That Won't Move"]],
	Kind.FIRE: [["Hot", "Red", "Spitting", "Crackling", "Dancing", "Hungry"], ["Flame", "Tongues", "Glow", "Light"], ["Ouch Ouch", "No Touchy Touchy", "Red Licker", "Wood Eater", "Hiss Hiss"]],
	Kind.DRY_STICKS: [["Dry", "Brittle", "Thin", "Snappy", "Crackly", "Small"], ["Twigs", "Sticks", "Splinters", "Wood"], ["Snap Snaps", "Crack Crack", "Little Snappers", "Fire Fingers"]],
	Kind.DAMP_STICKS: [["Damp", "Wet", "Bendy", "Rain-Soaked", "Soggy"], ["Twigs", "Sticks", "Wood", "Branches"], ["Wet Benders", "Rain Sticks", "Soggy Snappers"]],
	Kind.BRANCHES: [["Forked", "Crooked", "Long", "Broken", "Fallen", "Barky"], ["Branches", "Limbs", "Poles", "Wood"], ["Tree Arms", "Bark Bones", "Bent Wood"]],
	Kind.STONES: [["Hard", "Cold", "Grey", "Round", "Heavy", "Chipped", "Loose"], ["Stones", "Rocks", "Lumps", "Knockers"], ["Clack Clack", "Hard Knocks", "Ground Teeth"]],
	Kind.OPEN_PILE: [["Open", "Shared", "Ground", "Common", "Uncovered"], ["Pile", "Heap", "Store", "Stash"], ["Dinner Heap", "Grab Pile", "Where Food Sits"]],
	Kind.ROCK_SHELTER: [["Dry", "Shady", "Low", "Stone", "Cool", "Covered"], ["Shelf", "Nook", "Ledge", "Hollow"], ["Stone Roof", "Rain Stop", "Dry Hideaway"]],
	Kind.SHELL_WORK: [["Cracking", "Pounding", "Hard", "Flat", "Shell-Covered"], ["Spot", "Stone", "Patch", "Place"], ["Bonk Spot", "Shell Breaker", "Crack Place"]],
	Kind.FIBERS: [["Stringy", "Tough", "Fine", "Long", "Pliable"], ["Threads", "Strands", "Stems", "Fibers"], ["Plant Hair", "Pull Threads", "Grass Strings"]],
	Kind.DRYING_ROCK: [["Flat", "Warm", "Sunny", "Dry", "Sun-Baked"], ["Rock", "Slab", "Ledge", "Stone"], ["Sun Bed", "Warm Shelf", "Leaf Dryer"]],
	Kind.TIDE_POOL: [["Low", "Shallow", "Salty", "Rocky", "Pooled"], ["Water", "Pools", "Hollows", "Pockets"], ["Sea Puddles", "Moving Pools", "Water That Leaves"]],
	Kind.SLEEPING_MAT: [["Soft", "Flat", "Woven", "Warm", "Low"], ["Mat", "Bed", "Weave", "Pad"], ["Nap Patch", "Back Rest", "Soft Floor"]],
	Kind.HANDLED_SCRAPER: [["Handheld", "Steady", "Short", "Sharp", "Lashed"], ["Scraper", "Edge", "Peeler", "Tool"], ["Rind Shaver", "Peel Stick", "Root Shaver"]],
	Kind.TUBER: [["Knobby", "Dirt-Covered", "Tough", "Thick-Skinned", "Woodland"], ["Tubers", "Roots", "Lumps", "Knobs"], ["Dirt Lumps", "Hide Roots", "Rind Bites"]],
	Kind.CLEARING: [["Open", "Quiet", "Grassy", "First", "Wide"], ["Clearing", "Meadow", "Shade", "Ground"], ["Open Sky", "Tree Gap", "First Hearth"]],
	Kind.WOODLAND: [["Birch", "Shaded", "South", "Narrow", "Leafy"], ["Grove", "Woods", "Hollow", "Shade"], ["White Trunks", "Fallen Birch", "Branch Hollow"]],
	Kind.COAST: [["Salt", "Windy", "Sandy", "Low", "Tide"], ["Shore", "Beach", "Pools", "Rocks"], ["Where Water Leaves", "Sea Puddles", "Salt Edge"]],
	Kind.RIDGE: [["High", "Rocky", "West", "Windy", "Sheltered"], ["Ridge", "Ledge", "Slope", "Crest"], ["High Back", "Wind Shelf", "Root Ridge"]],
}

static func coin(seed_value: int, kind: Kind) -> String:
	var random := RandomNumberGenerator.new()
	random.seed = seed_value
	var profile: Array = PROFILES[kind]
	if random.randf() < 0.3:
		return _sample(random, profile[2])
	return "%s %s" % [_sample(random, profile[0]), _sample(random, profile[1])]

static func _sample(random: RandomNumberGenerator, items: Array) -> String:
	return items[random.randi_range(0, items.size() - 1)]
