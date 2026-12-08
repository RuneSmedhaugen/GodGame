extends RefCounted

const CampLanguages = preload("res://scripts/camp_languages.gd")
const FolkNames = preload("res://scripts/folk_names.gd")

signal observed(camp: int, detail: String)
signal spoken(camp: int, person: String, word: String, topic: int, accepted_suggestion: bool)

enum Camp { HOME, BIRCH, TIDEPOOL, RIDGE }
enum Topic { LOG = 1000, FIRE, DRY_STICKS, DAMP_STICKS, BRANCHES, STONES, OPEN_PILE, ROCK_SHELTER,
	SHELL_WORK, FIBERS, DRYING_ROCK, TIDE_POOL, SLEEPING_MAT, HANDLED_SCRAPER, WOODLAND_TUBER }
const OBJECT_NAMES := {
	Topic.LOG: "Fallen log", Topic.FIRE: "Fire", Topic.DRY_STICKS: "Dry sticks",
	Topic.DAMP_STICKS: "Damp sticks", Topic.BRANCHES: "Fallen branches", Topic.STONES: "Loose stones",
	Topic.OPEN_PILE: "Food pile", Topic.ROCK_SHELTER: "Rock shelter", Topic.SHELL_WORK: "Shell work spot",
	Topic.FIBERS: "Fibrous stems", Topic.DRYING_ROCK: "Drying rock", Topic.TIDE_POOL: "Tide pools",
	Topic.SLEEPING_MAT: "Sleeping mat",
	Topic.HANDLED_SCRAPER: "Handled scraper",
	Topic.WOODLAND_TUBER: "Woodland tuber",
}
const CAMP_NAMES: Array[String] = ["Home camp", "Birch Camp", "Tidepool Camp", "Ridge Camp"]
const MAX_NAME_LENGTH: int = 28
const OBJECT_NAME_KINDS := {
	Topic.LOG: FolkNames.Kind.LOG, Topic.FIRE: FolkNames.Kind.FIRE, Topic.DRY_STICKS: FolkNames.Kind.DRY_STICKS,
	Topic.DAMP_STICKS: FolkNames.Kind.DAMP_STICKS, Topic.BRANCHES: FolkNames.Kind.BRANCHES, Topic.STONES: FolkNames.Kind.STONES,
	Topic.OPEN_PILE: FolkNames.Kind.OPEN_PILE, Topic.ROCK_SHELTER: FolkNames.Kind.ROCK_SHELTER, Topic.SHELL_WORK: FolkNames.Kind.SHELL_WORK,
	Topic.FIBERS: FolkNames.Kind.FIBERS, Topic.DRYING_ROCK: FolkNames.Kind.DRYING_ROCK, Topic.TIDE_POOL: FolkNames.Kind.TIDE_POOL,
	Topic.SLEEPING_MAT: FolkNames.Kind.SLEEPING_MAT, Topic.HANDLED_SCRAPER: FolkNames.Kind.HANDLED_SCRAPER,
	Topic.WOODLAND_TUBER: FolkNames.Kind.TUBER,
}
const SETTLEMENT_NAME_KINDS: Array[FolkNames.Kind] = [FolkNames.Kind.CLEARING, FolkNames.Kind.WOODLAND, FolkNames.Kind.COAST, FolkNames.Kind.RIDGE]

class Entry:
	var common: String = ""
	var words: Dictionary[String, String] = {}
	var origins: Dictionary[String, String] = {}
	var heard: Dictionary[String, bool] = {}
	var suggestions: Dictionary[String, String] = {}
	var borrowings: Dictionary[String, Dictionary] = {}
	var translation: String = ""
	var glosses: Dictionary[String, String] = {}

var vocabularies: Array[Dictionary] = [{}, {}, {}]
var choices := RandomNumberGenerator.new()
var translation_rolls := RandomNumberGenerator.new()
var languages := CampLanguages.new()
var food_name_kinds: Dictionary[int, FolkNames.Kind] = {}

func _init() -> void:
	choices.randomize()
	translation_rolls.randomize()
	languages.speech_seed = choices.seed

func _entry(camp: int, food: int) -> Entry:
	var entry: Entry = vocabularies[camp].get(food)
	if entry == null:
		entry = Entry.new()
		vocabularies[camp][food] = entry
	return entry

func common_name(camp: int, food: int) -> String:
	var entry: Entry = vocabularies[camp].get(food)
	return "" if entry == null else entry.common

func translation(camp: int, topic: int, word: String = "") -> String:
	var entry: Entry = vocabularies[camp].get(topic)
	if entry == null or entry.common.is_empty():
		return ""
	if not entry.translation.is_empty():
		return entry.translation
	return entry.glosses.get(entry.common if word.is_empty() else word, "")

func settlement_translation(camp: int) -> String:
	return FolkNames.coin(hash([choices.seed, "settlement", camp]), SETTLEMENT_NAME_KINDS[camp])

func found_offshoot(parent: int, founder: String) -> void:
	var camp: int = vocabularies.size()
	vocabularies.append({})
	languages.found_offshoot(parent)
	move_speaker(parent, camp, founder)

func move_speaker(parent: int, camp: int, resident: String) -> void:
	for food: int in vocabularies[parent]:
		var source: Entry = vocabularies[parent][food]
		if not source.words.has(resident) and not source.suggestions.has(resident):
			continue
		var entry: Entry = _entry(camp, food)
		if source.words.has(resident):
			var word: String = source.words[resident]
			_use_word(entry, resident, word, source.origins[word], source.borrowings.get(word, {}))
			if not entry.glosses.has(word):
				entry.glosses[word] = source.glosses[word]
			if entry.translation.is_empty():
				entry.translation = source.translation
			source.words.erase(resident)
			_update_common(source)
		if source.suggestions.has(resident):
			entry.suggestions[resident] = source.suggestions[resident]
			source.suggestions.erase(resident)
		for remembered: String in source.heard:
			if remembered.begins_with(resident + "\n"):
				entry.heard[remembered] = true

func whisper(camp: int, food: int, person: String, suggestion: String) -> bool:
	var word: String = suggestion.strip_edges()
	if not _valid_word(word):
		return false
	var entry: Entry = _entry(camp, food)
	if word.nocasecmp_to(translation(camp, food)) == 0 or entry.suggestions.has(person):
		return false
	if entry.heard.has(_heard_key(person, "translation:" + word)):
		return false
	entry.suggestions[person] = word
	return true

func discover(camp: int, topic: int, person: String) -> void:
	var entry: Entry = _entry(camp, topic)
	if entry.words.has(person):
		consider_whisper(camp, topic, person)
		return
	if not entry.common.is_empty() and not entry.heard.has(_heard_key(person, entry.common)):
		_use_word(entry, person, entry.common, entry.origins[entry.common])
		consider_whisper(camp, topic, person)
		return
	var name_: String = languages.word_for(camp, _meaning(camp, topic))
	_use_word(entry, person, name_, "%s at %s" % [person, CAMP_NAMES[camp]])
	_name_locally(camp, topic, entry, name_, person)
	consider_whisper(camp, topic, person)
	if languages.speaking[camp]:
		if topic == Topic.HANDLED_SCRAPER:
			observed.emit(camp, "%s called their scraper “%s.”" % [person, translation(camp, topic, name_)])
		elif not OBJECT_NAMES.has(topic):
			observed.emit(camp, "%s called the newly discovered food “%s.”" % [person, translation(camp, topic, name_)])
		spoken.emit(camp, person, name_, topic, false)

func remember_existing_name(camp: int, topic: int, person: String) -> void:
	var entry: Entry = _entry(camp, topic)
	if not entry.words.has(person):
		var word: String = languages.word_for(camp, _meaning(camp, topic)) if entry.common.is_empty() else entry.common
		_use_word(entry, person, word, "Already in use at %s" % CAMP_NAMES[camp])
		_name_locally(camp, topic, entry, word, person)

func _name_locally(camp: int, topic: int, entry: Entry, word: String, person: String) -> void:
	if entry.glosses.has(word):
		return
	var kind: FolkNames.Kind = OBJECT_NAME_KINDS.get(topic, food_name_kinds.get(topic, FolkNames.Kind.FRUIT))
	for attempt: int in range(16):
		var name_: String = FolkNames.coin(hash([choices.seed, camp, topic, person, word, attempt]), kind)
		if _valid_word(name_) and not _gloss_in_use(camp, name_):
			entry.glosses[word] = name_
			return
	entry.glosses[word] = FolkNames.coin(hash([choices.seed, camp, topic, person, word, 0]), kind)

func _gloss_in_use(camp: int, name_: String) -> bool:
	for entry: Entry in vocabularies[camp].values():
		if entry.translation == name_ or entry.glosses.values().has(name_):
			return true
	return false

func consider_whisper(camp: int, food: int, person: String) -> void:
	var entry: Entry = vocabularies[camp].get(food)
	if entry == null or not entry.words.has(person) or not entry.suggestions.has(person):
		return
	var word: String = entry.suggestions[person]
	entry.suggestions.erase(person)
	if word.nocasecmp_to(entry.translation) == 0:
		return
	entry.heard[_heard_key(person, "translation:" + word)] = true
	var odds: float = 0.76 if entry.translation.is_empty() else 0.48
	if translation_rolls.randf() < odds:
		entry.translation = word
		observed.emit(camp, "%s accepted “%s” as a translation for “%s.”" % [person, word, entry.words[person]])
		spoken.emit(camp, person, entry.words[person], food, true)
	else:
		observed.emit(camp, "%s set aside the suggested translation “%s.”" % [person, word])

func _meaning(camp: int, topic: int) -> String:
	if topic == Topic.HANDLED_SCRAPER:
		return "tool:%d:%d" % [topic, camp]
	return ("object:" if OBJECT_NAMES.has(topic) else "food:") + str(topic)

func pass_word(source_camp: int, target_camp: int, food: int, speaker: String, listener: String) -> void:
	var source: Entry = vocabularies[source_camp].get(food)
	if source == null or not source.words.has(speaker):
		return
	_pass_spoken_word(source_camp, target_camp, food, speaker, listener, source.words[speaker])

func exchange_words(first_camp: int, second_camp: int, food: int, first_person: String, second_person: String) -> void:
	var second_entry: Entry = vocabularies[second_camp].get(food)
	var reply: String = "" if second_entry == null else second_entry.words.get(second_person, "")
	pass_word(first_camp, second_camp, food, first_person, second_person)
	if not reply.is_empty():
		_pass_spoken_word(second_camp, first_camp, food, second_person, first_person, reply)

func apply_local_sound_shift(camp: int) -> void:
	for food: int in vocabularies[camp]:
		var entry: Entry = vocabularies[camp][food]
		var meaning: String = _meaning(camp, food)
		var previous_stage: int = languages.sound_shifts[camp] - 1
		for person: String in entry.words:
			var previous: String = entry.words[person]
			var coined_locally: bool = previous == languages.word_for(camp, meaning, previous_stage)
			var changed: String = languages.word_for(camp, meaning) if coined_locally else languages.shift_local_word(camp, previous, MAX_NAME_LENGTH)
			if changed == previous or (not coined_locally and (entry.heard.has(_heard_key(person, changed)) or choices.randf() >= 0.5)):
				continue
			var history: Dictionary = entry.borrowings.get(previous, {})
			var origin := {
				"source_word": previous, "source_language": languages.assignments[camp],
				"original_word": history.get("original_word", previous), "local_shift": true,
			}
			entry.heard[_heard_key(person, previous)] = true
			_use_word(entry, person, changed, entry.origins[previous], origin)
			if not entry.glosses.has(changed):
				entry.glosses[changed] = entry.glosses[previous]
			observed.emit(camp, "%s started saying “%s” where they used to say “%s.”" % [person, changed, previous])

func _pass_spoken_word(source_camp: int, target_camp: int, food: int, speaker: String, listener: String, word: String) -> void:
	if not languages.speaking[source_camp] or not languages.speaking[target_camp]:
		return
	var source: Entry = vocabularies[source_camp][food]
	var target: Entry = _entry(target_camp, food)
	var heard_key: String = _heard_key(listener, word)
	if word.nocasecmp_to(target.words.get(listener, "")) == 0 or target.heard.has(heard_key):
		return
	spoken.emit(source_camp, speaker, word, food, false)
	target.heard[heard_key] = true
	var local: bool = source_camp == target_camp
	var has_word: bool = target.words.has(listener)
	var familiarity: float = 0.0 if local else languages.familiarity(source_camp, target_camp)
	var odds: float = (0.25 if has_word else 0.94) if local else (
		lerpf(0.22, 0.48, familiarity) if has_word else lerpf(0.84, 0.96, familiarity)
	)
	if choices.randf() >= odds:
		return
	var source_language: String = languages.assignments[source_camp]
	var adopted: String = word
	var borrowing: Dictionary = source.borrowings.get(word, {})
	var source_gloss: String = source.glosses[word]
	if not local:
		var adapted: String = languages.adapt_loan(source_language, target_camp, word, MAX_NAME_LENGTH, languages.sound_shifts[source_camp])
		if adapted != word and choices.randf() < lerpf(0.70, 0.14, familiarity):
			adopted = adapted
		borrowing = {
			"source_word": word,
			"source_language": source_language,
			"original_word": borrowing.get("original_word", word),
			"source_gloss": source_gloss,
			"source_camp": source_camp,
		}
	target.heard[_heard_key(listener, adopted)] = true
	if adopted.nocasecmp_to(target.words.get(listener, "")) == 0:
		return
	_use_word(target, listener, adopted, source.origins[word], borrowing)
	if not target.glosses.has(adopted):
		var keep_gloss: bool = local or float(posmod(hash([choices.seed, food, word, source_camp, target_camp]), 100)) < lerpf(36.0, 86.0, familiarity)
		if keep_gloss and (local or not _gloss_in_use(target_camp, source_gloss)):
			target.glosses[adopted] = source_gloss
		else:
			_name_locally(target_camp, food, target, adopted, listener)
	if adopted != word:
		observed.emit(target_camp, "%s heard “%s” from %s and began saying “%s.”" % [listener, word, speaker, adopted])
		return
	if not local or has_word:
		var from: String = speaker if local else "%s from %s" % [speaker, CAMP_NAMES[source_camp]]
		observed.emit(target_camp, "%s picked up the word “%s” from %s." % [listener, word, from])

func _use_word(entry: Entry, person: String, word: String, origin: String, borrowing: Dictionary = {}) -> void:
	if not entry.origins.has(word):
		entry.origins[word] = origin
		if not borrowing.is_empty():
			entry.borrowings[word] = borrowing
	entry.words[person] = word
	_update_common(entry)

func _update_common(entry: Entry) -> void:
	if entry.words.is_empty():
		entry.common = ""
		return
	var counts: Dictionary[String, int] = {}
	for used: String in entry.words.values():
		counts[used] = counts.get(used, 0) + 1
	for used: String in counts:
		if counts[used] > counts.get(entry.common, 0):
			entry.common = used

func _heard_key(person: String, word: String) -> String:
	return person + "\n" + word.to_lower()

func _valid_word(word: String) -> bool:
	if word.is_empty() or word.length() > MAX_NAME_LENGTH:
		return false
	for index: int in range(word.length()):
		var codepoint: int = word.unicode_at(index)
		if codepoint < 32 or codepoint in [127, 8232, 8233]:
			return false
	return true

func snapshot() -> Dictionary:
	var camps: Array[Dictionary] = []
	for vocabulary: Dictionary in vocabularies:
		var saved := {}
		for food: int in vocabulary:
			var entry: Entry = vocabulary[food]
			saved[food] = {
				"common": entry.common, "words": entry.words.duplicate(), "origins": entry.origins.duplicate(),
				"heard": entry.heard.duplicate(), "suggestions": entry.suggestions.duplicate(),
				"borrowings": entry.borrowings.duplicate(true),
				"translation": entry.translation,
				"glosses": entry.glosses.duplicate(),
			}
		camps.append(saved)
	return {
		"camps": camps, "random_seed": choices.seed, "random_state": choices.state,
		"languages": languages.assignments.duplicate(),
		"language_contact": languages.contact_snapshot(),
		"translation_seed": translation_rolls.seed, "translation_state": translation_rolls.state,
		"grounded_names": true,
	}

func restore(saved: Variant, food_count: int, elapsed: float) -> bool:
	if not saved is Dictionary or not saved.get("camps") is Array or not saved.get("random_seed") is int or not saved.get("random_state") is int:
		return false
	if saved["camps"].size() not in [Camp.RIDGE, Camp.size()]:
		return false
	var restored: Array[Dictionary] = []
	var old_whispers: Array[Dictionary] = []
	for camp: Variant in saved["camps"]:
		if not camp is Dictionary:
			return false
		var entries := {}
		var old_entries := {}
		for food: Variant in camp:
			if not food is int or (not OBJECT_NAMES.has(food) and (food < 0 or food >= food_count)):
				return false
			var entry := _restore_entry(camp[food])
			if entry == null:
				return false
			entries[food] = entry
			if not camp[food].has("translation"):
				old_entries[food] = entry
		restored.append(entries)
		old_whispers.append(old_entries)
	if saved.has("languages") and not languages.restore_assignments(saved["languages"]):
		return false
	if languages.assignments.size() != restored.size():
		return false
	if saved.has("language_contact"):
		if not languages.restore_contact(saved["language_contact"], elapsed):
			return false
	else:
		languages.start_tracking_at(elapsed)
	vocabularies = restored
	choices.seed = saved["random_seed"]
	choices.state = saved["random_state"]
	languages.speech_seed = choices.seed
	var translation_seed: Variant = saved.get("translation_seed", choices.seed)
	var translation_state: Variant = saved.get("translation_state", choices.state)
	if not translation_seed is int or not translation_state is int:
		return false
	translation_rolls.seed = translation_seed
	translation_rolls.state = translation_state
	for camp: int in old_whispers.size():
		for topic: int in old_whispers[camp]:
			_restore_old_whisper_words(camp, topic, old_whispers[camp][topic])
	if not saved.get("grounded_names", false):
		_reground_legacy_names()
	for camp: int in vocabularies.size():
		for topic: int in vocabularies[camp]:
			var entry: Entry = vocabularies[camp][topic]
			for person: String in entry.words:
				_name_locally(camp, topic, entry, entry.words[person], person)
	return true

func _reground_legacy_names() -> void:
	var replacements: Dictionary[int, Dictionary] = {}
	for camp: int in vocabularies.size():
		for topic: int in vocabularies[camp]:
			var entry: Entry = vocabularies[camp][topic]
			var old_names: Dictionary = entry.glosses.duplicate()
			entry.glosses.clear()
			if not replacements.has(topic):
				replacements[topic] = {}
			var renamed: Dictionary = replacements[topic]
			for person: String in entry.words:
				var word: String = entry.words[person]
				var old: String = old_names.get(word, "")
				if renamed.has(old):
					entry.glosses[word] = renamed[old]
				else:
					_name_locally(camp, topic, entry, word, person)
					if not old.is_empty():
						renamed[old] = entry.glosses[word]
	for vocabulary: Dictionary in vocabularies:
		for topic: int in vocabulary:
			var entry: Entry = vocabulary[topic]
			for history: Dictionary in entry.borrowings.values():
				var old: String = history.get("source_gloss", "")
				if replacements[topic].has(old):
					history["source_gloss"] = replacements[topic][old]
				else:
					history.erase("source_gloss")

func _restore_old_whisper_words(camp: int, topic: int, entry: Entry) -> void:
	var invented: String = languages.word_for(camp, _meaning(camp, topic))
	for person: String in entry.words:
		var previous: String = entry.words[person]
		if not entry.origins[previous].ends_with(", after a whisper"):
			continue
		if entry.translation.is_empty() or previous == entry.common:
			entry.translation = entry.borrowings.get(previous, {}).get("original_word", previous)
		entry.words[person] = invented
		if not entry.origins.has(invented):
			entry.origins[invented] = "%s at %s" % [person, CAMP_NAMES[camp]]
	_update_common(entry)

func _restore_entry(saved: Variant) -> Entry:
	if not saved is Dictionary or not saved.get("common") is String:
		return null
	for key: String in ["words", "origins", "suggestions", "heard"]:
		if not saved.get(key) is Dictionary:
			return null
		for item: Variant in saved[key]:
			if not item is String:
				return null
			var expected: int = TYPE_BOOL if key == "heard" else TYPE_STRING
			if typeof(saved[key][item]) != expected:
				return null
	var entry := Entry.new()
	var gloss: Variant = saved.get("translation", "")
	if not gloss is String or (not gloss.is_empty() and not _valid_word(gloss)):
		return null
	entry.translation = gloss
	var glosses: Variant = saved.get("glosses", {})
	if not glosses is Dictionary:
		return null
	for word: Variant in glosses:
		if not word is String or not saved["origins"].has(word) or not glosses[word] is String or not _valid_word(glosses[word]):
			return null
	entry.glosses.assign(glosses)
	entry.common = saved["common"]
	entry.words.assign(saved["words"])
	entry.origins.assign(saved["origins"])
	entry.suggestions.assign(saved["suggestions"])
	entry.heard.assign(saved["heard"])
	if entry.words.is_empty() != entry.common.is_empty():
		return null
	if not entry.common.is_empty() and not entry.words.values().has(entry.common):
		return null
	for word: String in entry.words.values():
		if not _valid_word(word) or not entry.origins.has(word):
			return null
	for word: String in entry.suggestions.values():
		if not _valid_word(word):
			return null
	var borrowings: Variant = saved.get("borrowings", {})
	if not borrowings is Dictionary:
		return null
	for word: Variant in borrowings:
		var loan: Variant = borrowings[word]
		if not word is String or not entry.origins.has(word) or not loan is Dictionary:
			return null
		if not loan.get("source_word") is String or not _valid_word(loan["source_word"]):
			return null
		if not loan.get("original_word") is String or not _valid_word(loan["original_word"]):
			return null
		if not loan.get("source_language") is String or not CampLanguages.PROFILES.has(loan["source_language"]):
			return null
		if not loan.get("local_shift", false) is bool:
			return null
		if loan.has("source_gloss") and (not loan["source_gloss"] is String or not _valid_word(loan["source_gloss"])):
			return null
		if loan.has("source_camp") and (not loan["source_camp"] is int or loan["source_camp"] < 0 or loan["source_camp"] >= Camp.size()):
			return null
	entry.borrowings.assign(borrowings.duplicate(true))
	return entry
