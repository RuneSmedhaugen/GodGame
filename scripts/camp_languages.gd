extends RefCounted

enum SoundPattern { TRIM_FINAL_A, BREAK_INITIAL_CLUSTERS, ADD_FINAL_A }

const STARTING_ASSIGNMENTS: Array[String] = ["home", "birch", "tidepool"]
const PROFILES := {
	"home": {
		"name": "Home speech", "family": "Starting-island speech",
		"pattern": SoundPattern.TRIM_FINAL_A, "discoverer_last": false,
		"description": "Borrowed words can lose a trailing a after a hard consonant.",
	},
	"birch": {
		"name": "Birch speech", "family": "Starting-island speech",
		"pattern": SoundPattern.BREAK_INITIAL_CLUSTERS, "discoverer_last": false,
		"description": "Speakers often put an e between consonants at the start of a borrowed word.",
	},
	"tidepool": {
		"name": "Tidepool speech", "family": "Starting-island speech",
		"pattern": SoundPattern.ADD_FINAL_A, "discoverer_last": true,
		"description": "Borrowed words can gain a final a. New food names can put the discoverer last.",
	},
}
const INITIAL_CLUSTERS: Array[String] = ["bl", "br", "dr", "gl", "gr", "kl", "kr", "pl", "pr", "tr"]
const STOP_CONSONANTS: String = "bdgkpt"
const CONTACT_HALF_LIFE: float = 210.0
const CONTACT_CAPACITY: float = 5.0
const ISOLATION_SECONDS: float = 420.0
const OPENING_VOWELS: Array[String] = ["e", "i", "u", "a", "o"]
const ENDING_VOWELS: Array[String] = ["a", "o", "u", "e", "i"]
const EARLY_SOUNDS: Array[String] = ["UG", "BU", "GA", "UM", "BO", "GU", "AK", "DU", "OG", "KA"]
const LATER_SOUNDS: Array[String] = ["an", "va", "esh", "ra", "in", "lo", "en", "sa", "or", "tal"]

class Contact:
	var meetings: int = 0
	var strength: float = 0.0
	var last_meeting: float = 0.0

var assignments: Array[String] = STARTING_ASSIGNMENTS.duplicate()
var routes: Dictionary[int, Contact] = {}
var sound_shifts: Array[int] = [0, 0, 0]
var inherited_shifts: Array[int] = [0, 0, 0]
var last_shift: Array[float] = [0.0, 0.0, 0.0]
var tracking_started: float = 0.0
var time: float = 0.0
var speech_seed: int = 0
var speaking: Array[bool] = [false, false, false]

func start_tracking_at(elapsed: float) -> void:
	tracking_started = elapsed
	time = elapsed

func found_offshoot(parent: int) -> void:
	assignments.append(assignments[parent])
	sound_shifts.append(sound_shifts[parent])
	inherited_shifts.append(sound_shifts[parent])
	last_shift.append(time)
	speaking.append(speaking[parent])

func inherit_speech(parent: int, camp: int) -> void:
	assignments[camp] = assignments[parent]
	sound_shifts[camp] = sound_shifts[parent]
	inherited_shifts[camp] = sound_shifts[parent]
	last_shift[camp] = time
	speaking[camp] = speaking[parent]

func start_speaking(camp: int) -> bool:
	if speaking[camp]:
		return false
	speaking[camp] = true
	last_shift[camp] = time
	return true

func advance(elapsed: float) -> PackedInt32Array:
	var shifted := PackedInt32Array()
	var review: bool = floori(elapsed / 5.0) > floori(time / 5.0)
	time = elapsed
	if not review:
		return shifted
	for camp: int in range(assignments.size()):
		if not speaking[camp]:
			continue
		var last_exposure: float = maxf(tracking_started, last_shift[camp])
		for other: int in range(assignments.size()):
			if other == camp:
				continue
			var route: Contact = contact_between(camp, other)
			if route != null:
				last_exposure = maxf(last_exposure, route.last_meeting)
		var separated: bool = time - last_exposure >= ISOLATION_SECONDS
		if separated or time - last_shift[camp] >= ISOLATION_SECONDS * 2.0:
			sound_shifts[camp] += 1
			last_shift[camp] = time
			shifted.append(camp)
	return shifted

func _route_key(first: int, second: int) -> int:
	var upper: int = maxi(first, second)
	return ((upper * (upper - 1)) >> 1) + mini(first, second)

func contact_between(first: int, second: int) -> Contact:
	return routes.get(_route_key(first, second))

func record_contact(first: int, second: int) -> void:
	if first == second:
		return
	var key: int = _route_key(first, second)
	var route: Contact = routes.get(key)
	if route == null:
		route = Contact.new()
		routes[key] = route
	route.strength = minf(CONTACT_CAPACITY, _current_strength(route) + 1.0)
	route.meetings += 1
	route.last_meeting = time

func _current_strength(route: Contact) -> float:
	return route.strength * pow(0.5, (time - route.last_meeting) / CONTACT_HALF_LIFE)

func familiarity(first: int, second: int) -> float:
	var route: Contact = contact_between(first, second)
	return 0.0 if route == null else _current_strength(route) / CONTACT_CAPACITY

func profile(camp: int) -> Dictionary:
	return PROFILES[assignments[camp]]

func profile_name(id: String) -> String:
	return PROFILES[id]["name"]

func pronunciation_note(camp: int) -> String:
	var stage: int = sound_shifts[camp] % OPENING_VOWELS.size()
	if sound_shifts[camp] == 0:
		return profile(camp)["description"]
	match profile(camp)["pattern"]:
		SoundPattern.BREAK_INITIAL_CLUSTERS:
			return "After a period of isolation, speakers can insert %s between opening consonants." % OPENING_VOWELS[stage]
		SoundPattern.ADD_FINAL_A:
			return "After a period of isolation, borrowed words can gain a final %s after a hard consonant." % ENDING_VOWELS[stage]
	return "After isolation, speakers can drop more final vowels or shorten an ending like -ies to -is."

func word_for(camp: int, meaning: String, stage: int = -1) -> String:
	if stage < 0:
		stage = sound_shifts[camp]
	var random := RandomNumberGenerator.new()
	random.seed = hash([speech_seed, assignments[camp], meaning])
	var first: int = random.randi_range(0, EARLY_SOUNDS.size() - 1)
	var second: int = random.randi_range(0, EARLY_SOUNDS.size() - 1)
	var last: int = random.randi_range(0, EARLY_SOUNDS.size() - 1)
	if stage >= 3:
		var ending: int = (last + stage + camp) % LATER_SOUNDS.size()
		var middle: int = (second + floori(float(stage) / LATER_SOUNDS.size())) % LATER_SOUNDS.size()
		return (LATER_SOUNDS[first] + LATER_SOUNDS[middle] + LATER_SOUNDS[ending]).capitalize()
	var tail: int = (last + stage) % EARLY_SOUNDS.size()
	if meaning == "farewell":
		return "%s%s %s%s%s" % [EARLY_SOUNDS[first].left(1).repeat(3), EARLY_SOUNDS[first], EARLY_SOUNDS[second].left(1).repeat(3), EARLY_SOUNDS[second], EARLY_SOUNDS[tail]]
	if meaning.begins_with("food:"):
		return "%s %s %s%s" % [EARLY_SOUNDS[first], EARLY_SOUNDS[first], EARLY_SOUNDS[second], EARLY_SOUNDS[tail]]
	return "%s %s%s" % [EARLY_SOUNDS[first], EARLY_SOUNDS[second], EARLY_SOUNDS[tail]]

func adapt_loan(source_id: String, target_camp: int, phrase: String, max_length: int, source_shift: int = 0) -> String:
	if source_id == assignments[target_camp] and sound_shifts[target_camp] == source_shift:
		return phrase
	return _reshape(target_camp, phrase, max_length, false)

func shift_local_word(camp: int, phrase: String, max_length: int) -> String:
	return _reshape(camp, phrase, max_length, true)

func _reshape(camp: int, phrase: String, max_length: int, shifting_locally: bool) -> String:
	var tokens: PackedStringArray = phrase.split(" ", true)
	var pattern: SoundPattern = profile(camp)["pattern"]
	var stage: int = sound_shifts[camp] % OPENING_VOWELS.size()
	for index: int in range(tokens.size()):
		if index > 0 and tokens[index - 1].to_lower() == "of":
			continue
		var token: String = tokens[index]
		if not _plain_word(token):
			continue
		var adapted: String = _adapt_word(pattern, token, stage, shifting_locally)
		if adapted == token:
			continue
		if phrase.length() + adapted.length() - token.length() > max_length:
			return phrase
		tokens[index] = adapted
		return " ".join(tokens)
	return phrase

func _plain_word(word: String) -> bool:
	if word.length() < 4:
		return false
	var lower: String = word.to_lower()
	for index: int in range(word.length()):
		var letter: int = lower.unicode_at(index)
		if letter < 97 or letter > 122:
			return false
	return true

func _adapt_word(pattern: SoundPattern, word: String, stage: int, shifting_locally: bool) -> String:
	var lower: String = word.to_lower()
	match pattern:
		SoundPattern.TRIM_FINAL_A:
			if lower.right(1) in ENDING_VOWELS.slice(0, stage + 1) and lower.substr(lower.length() - 2, 1) in STOP_CONSONANTS:
				return word.left(word.length() - 1)
			if stage > 0 and lower.ends_with("ies"):
				return word.left(word.length() - 3) + ("IS" if word == word.to_upper() else "is")
		SoundPattern.BREAK_INITIAL_CLUSTERS:
			var vowel: String = _match_case(word, OPENING_VOWELS[stage])
			if shifting_locally and lower.substr(1, 1) == OPENING_VOWELS[posmod(stage - 1, OPENING_VOWELS.size())]:
				if lower.left(1) + lower.substr(2, 1) in INITIAL_CLUSTERS:
					return word.left(1) + vowel + word.substr(2)
			if lower.left(2) in INITIAL_CLUSTERS:
				return word.left(1) + vowel + word.substr(1)
		SoundPattern.ADD_FINAL_A:
			var vowel: String = _match_case(word, ENDING_VOWELS[stage])
			if shifting_locally and lower.ends_with(ENDING_VOWELS[posmod(stage - 1, ENDING_VOWELS.size())]):
				if lower.substr(lower.length() - 2, 1) in STOP_CONSONANTS:
					return word.left(word.length() - 1) + vowel
			if lower.right(1) in STOP_CONSONANTS:
				return word + vowel
	return word

func _match_case(word: String, vowel: String) -> String:
	return vowel.to_upper() if word == word.to_upper() else vowel

func restore_assignments(saved: Variant) -> bool:
	if not saved is Array or saved.size() < STARTING_ASSIGNMENTS.size():
		return false
	for id: Variant in saved:
		if not id is String or not PROFILES.has(id):
			return false
	assignments.assign(saved)
	return true

func contact_snapshot() -> Dictionary:
	var recorded := {}
	for key: int in routes:
		var route: Contact = routes[key]
		recorded[key] = {"meetings": route.meetings, "strength": route.strength, "last_meeting": route.last_meeting}
	return {
		"routes": recorded, "sound_shifts": sound_shifts.duplicate(),
		"last_shift": last_shift.duplicate(), "tracking_started": tracking_started,
		"inherited_shifts": inherited_shifts.duplicate(), "stable_route_keys": true,
		"speaking": speaking.duplicate(),
	}

func restore_contact(saved: Variant, elapsed: float) -> bool:
	if not saved is Dictionary or not saved.get("routes") is Dictionary:
		return false
	var started: Variant = saved.get("tracking_started")
	if not _valid_time(started, elapsed):
		return false
	var shifts: Variant = saved.get("sound_shifts")
	var inherited: Variant = saved.get("inherited_shifts", [0, 0, 0])
	var timestamps: Variant = saved.get("last_shift")
	var saved_speech: Variant = saved.get("speaking", [])
	if not saved_speech is Array or (not saved_speech.is_empty() and saved_speech.size() != assignments.size()):
		return false
	if not shifts is Array or not inherited is Array or not timestamps is Array:
		return false
	if shifts.size() != assignments.size() or timestamps.size() != assignments.size() or inherited.size() != assignments.size():
		return false
	for index: int in range(assignments.size()):
		var shift: Variant = shifts[index]
		var origin: Variant = inherited[index]
		if not shift is int or not origin is int or origin < 0 or shift < origin:
			return false
		if not _valid_time(timestamps[index], elapsed):
			return false
		if not saved_speech.is_empty() and not saved_speech[index] is bool:
			return false
	var restored: Dictionary[int, Contact] = {}
	for first: int in range(assignments.size()):
		for second: int in range(first + 1, assignments.size()):
			var key: int = _route_key(first, second)
			var saved_key: int = key if saved.get("stable_route_keys", false) else first * assignments.size() + second
			if not saved["routes"].has(saved_key):
				continue
			var data: Variant = saved["routes"][saved_key]
			if not data is Dictionary or not data.get("meetings") is int or data["meetings"] <= 0:
				return false
			var strength: Variant = data.get("strength")
			if not strength is float or not is_finite(strength) or strength <= 0.0 or strength > CONTACT_CAPACITY:
				return false
			if not _valid_time(data.get("last_meeting"), elapsed) or data["last_meeting"] < started:
				return false
			var route := Contact.new()
			route.meetings = data["meetings"]
			route.strength = strength
			route.last_meeting = data["last_meeting"]
			restored[key] = route
	if restored.size() != saved["routes"].size():
		return false
	routes = restored
	sound_shifts.assign(shifts)
	inherited_shifts.assign(inherited)
	last_shift.assign(timestamps)
	tracking_started = started
	time = elapsed
	speaking.resize(assignments.size())
	for camp: int in assignments.size():
		speaking[camp] = false if saved_speech.is_empty() else saved_speech[camp]
	return true

func _valid_time(value: Variant, elapsed: float) -> bool:
	return value is float and is_finite(value) and value >= 0.0 and value <= elapsed
