# HogDrop - Copyright (C) 2026 Jarek Porombka (GNU GPLv3)
# If you use or enjoy this source code, feel free to buy me a coffee! :)
# https://ko-fi.com/jarekporombka | https://paypal.me/jarekporombka

extends Node

## Centralny stan gry HogDrop (Autoload).
## Oddziela logikę rozgrywki, ustawienia i wibracje od scen UI.

## Łączna liczba świnek w całej grze — każda z opcji dzieli się równo przez 2, 3 i 4 graczy!
## 36 -> (18 / 12 / 9), 48 -> (24 / 16 / 12), 60 -> (30 / 20 / 15 — klasyczny oryginał, max 30 na gracza)
const TOTAL_PIGS_OPTIONS: Array[int] = [36, 48, 60]

## Oryginalny układ Funny Pigz: pole 1 ma 1 dołek, 2 ma 2 dołki ... 5 ma 5 dołków.
## Pole 6 to centralna dziura bez dna.
const SLOT_CAPACITIES: Dictionary = {
	1: 1,
	2: 2,
	3: 3,
	4: 4,
	5: 5,
}

const AI_STEP_DELAY: float = 0.75
const SETTINGS_PATH: String = "user://settings.cfg"
const SAVED_MATCH_PATH: String = "user://saved_match.cfg"

enum BotDifficulty {
	EASY,
	MEDIUM,
	HARD,
}

enum GameLength {
	QUICK,   # Szybka: 36 świnek w puli (18 / 12 / 9 na gracza)
	MEDIUM,  # Średnia: 48 świnek w puli (24 / 16 / 12 na gracza)
	CLASSIC, # Klasyczna: 60 świnek w puli (30 / 20 / 15 na gracza — standard)
}

const PLAYER_ACCENT_COLORS: Array[Color] = [
	Color("#E05A7A"), # Różowy
	Color("#2E7D5B"), # Zielony
	Color("#2F6BB2"), # Niebieski
	Color("#D48A1D"), # Złoty
]

# Ustawienia gry (domyślne po instalacji: 2 graczy = 1 osoba + 1 bot Rozsądny, 60 świnek)
var total_players: int = 2 # Zawsze 2..4
var human_players: int = 1 # Zawsze 1..total_players
var game_length: GameLength = GameLength.CLASSIC
var total_pigs_in_game: int = 60
var bot_difficulty: BotDifficulty = BotDifficulty.MEDIUM
var player_names: Array[String] = ["", "", "", ""]

# Ustawienia aplikacji
var vibration_enabled: bool = true
var sound_enabled: bool = true
var language: String = "pl"
var landscape_mode: bool = false # false = Pionowy (telefon), true = Poziomy (tablet 10")
var mp_player_name: String = "" # Zapisana nazwa gracza w Multiplayerze (pusta = automatyczna nazwa telefonu)

# Stan bieżącej rozgrywki
var players: Array[Dictionary] = []
var board_slots: Dictionary = {1: 0, 2: 0, 3: 0, 4: 0, 5: 0}
var pigs_in_hole: int = 0
var current_player_index: int = 0
var rolls_this_turn: int = 0
var last_roll: int = 0
var winner_index: int = -1
var total_rolls_count: int = 0

# Stan sieciowy (WLAN / przyszły Bluetooth)
var is_network_game: bool = false
var local_player_index: int = 0

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var sfx: SoundManager
var net: NetManager


func _ready() -> void:
	_rng.randomize()
	sfx = SoundManager.new()
	add_child(sfx)
	net = NetManager.new()
	add_child(net)
	language = _detect_system_language()
	load_settings()
	apply_orientation()


func _detect_system_language() -> String:
	var sys_lang := OS.get_locale_language().to_lower()
	if sys_lang == "pl":
		return "pl"
	if sys_lang == "de":
		return "de"
	return "en"


func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("game", "total_players", total_players)
	cfg.set_value("game", "human_players", human_players)
	cfg.set_value("game", "game_length", int(game_length))
	cfg.set_value("game", "bot_difficulty", int(bot_difficulty))
	cfg.set_value("game", "player_names", player_names)
	cfg.set_value("app", "vibration_enabled", vibration_enabled)
	cfg.set_value("app", "sound_enabled", sound_enabled)
	cfg.set_value("app", "language", language)
	cfg.set_value("app", "landscape_mode", landscape_mode)
	cfg.set_value("app", "mp_player_name", mp_player_name)
	cfg.save(SETTINGS_PATH)


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) != OK:
		return

	total_players = clampi(int(cfg.get_value("game", "total_players", 2)), 2, 4)
	human_players = clampi(int(cfg.get_value("game", "human_players", 1)), 1, total_players)
	var saved_len := clampi(int(cfg.get_value("game", "game_length", int(GameLength.CLASSIC))), 0, 2)
	set_game_length(saved_len as GameLength, false)
	var saved_diff := clampi(int(cfg.get_value("game", "bot_difficulty", int(BotDifficulty.MEDIUM))), 0, 2)
	bot_difficulty = saved_diff as BotDifficulty

	var saved_names = cfg.get_value("game", "player_names", player_names)
	if saved_names is Array and saved_names.size() >= 4:
		for i in range(4):
			player_names[i] = str(saved_names[i])

	vibration_enabled = bool(cfg.get_value("app", "vibration_enabled", true))
	sound_enabled = bool(cfg.get_value("app", "sound_enabled", true))
	language = str(cfg.get_value("app", "language", _detect_system_language()))
	landscape_mode = bool(cfg.get_value("app", "landscape_mode", false))
	mp_player_name = str(cfg.get_value("app", "mp_player_name", "")).strip_edges()


func set_landscape_mode(enabled: bool) -> void:
	landscape_mode = enabled
	save_settings()
	apply_orientation()


func apply_orientation() -> void:
	var target_viewport := Vector2i(1920, 1080) if landscape_mode else Vector2i(1080, 1920)
	if get_tree() != null and get_tree().root != null:
		get_tree().root.content_scale_size = target_viewport

	if OS.has_feature("mobile"):
		DisplayServer.screen_set_orientation(
			DisplayServer.SCREEN_LANDSCAPE if landscape_mode else DisplayServer.SCREEN_PORTRAIT
		)
	else:
		if DisplayServer.get_name() != "headless" and get_window() != null and not get_window().is_embedded():
			var target_size := Vector2i(960, 540) if landscape_mode else Vector2i(450, 800)
			DisplayServer.window_set_size(target_size)
			var screen_size := DisplayServer.screen_get_size()
			if screen_size.x > target_size.x and screen_size.y > target_size.y:
				DisplayServer.window_set_position((screen_size - target_size) / 2)


func set_total_players(count: int) -> void:
	total_players = clampi(count, 2, 4)
	human_players = clampi(human_players, 1, total_players)
	save_settings()


func set_human_players(count: int) -> void:
	human_players = clampi(count, 1, total_players)
	save_settings()


func set_game_length(length: GameLength, persist: bool = true) -> void:
	game_length = length
	match length:
		GameLength.QUICK:
			total_pigs_in_game = 36
		GameLength.MEDIUM:
			total_pigs_in_game = 48
		GameLength.CLASSIC:
			total_pigs_in_game = 60
	if persist:
		save_settings()


func reset_players_and_pool() -> void:
	total_players = 2
	human_players = 1
	bot_difficulty = BotDifficulty.MEDIUM
	game_length = GameLength.CLASSIC
	total_pigs_in_game = 60
	player_names = ["", "", "", ""]
	save_settings()


func set_bot_difficulty(diff: BotDifficulty) -> void:
	bot_difficulty = diff
	save_settings()


func set_vibration_enabled(enabled: bool) -> void:
	vibration_enabled = enabled
	save_settings()


func set_sound_enabled(enabled: bool) -> void:
	sound_enabled = enabled
	save_settings()


func set_language(lang_code: String) -> void:
	language = lang_code
	save_settings()


func get_game_length_label(length: GameLength = game_length) -> String:
	match length:
		GameLength.QUICK:
			return I18n.t("len_quick")
		GameLength.MEDIUM:
			return I18n.t("len_medium")
		GameLength.CLASSIC:
			return I18n.t("len_classic")
	return I18n.t("len_classic")


func get_pigs_per_player() -> int:
	@warning_ignore("integer_division")
	return total_pigs_in_game / maxi(2, total_players)


func get_default_player_name(index: int) -> String:
	return I18n.t("default_player", [index + 1])


func _is_default_placeholder(val: String, index: int) -> bool:
	var t := val.strip_edges()
	if t.is_empty():
		return true
	var n := index + 1
	return t == ("Player %d" % n) or t == ("Gracz %d" % n) or t == ("Spieler %d" % n)


func set_player_name(index: int, new_name: String) -> void:
	if index >= 0 and index < player_names.size():
		player_names[index] = "" if _is_default_placeholder(new_name, index) else new_name
		save_settings()


func get_effective_player_name(index: int) -> String:
	var fallback := get_default_player_name(index)
	if index < 0 or index >= player_names.size():
		return fallback
	if index >= human_players:
		return fallback
	var trimmed := player_names[index].strip_edges()
	if _is_default_placeholder(trimmed, index):
		return fallback
	return trimmed


func get_difficulty_label(diff: BotDifficulty = bot_difficulty) -> String:
	match diff:
		BotDifficulty.EASY:
			return I18n.t("bot_cautious")
		BotDifficulty.MEDIUM:
			return I18n.t("bot_balanced")
		BotDifficulty.HARD:
			return I18n.t("bot_risky")
	return I18n.t("bot_balanced")


func start_new_game() -> void:
	is_network_game = false
	local_player_index = 0
	clear_saved_match()
	players.clear()
	var per_player: int = get_pigs_per_player()
	for i in range(total_players):
		var is_bot: bool = i >= human_players
		players.append({
			"name": get_effective_player_name(i),
			"is_bot": is_bot,
			"pigs": per_player,
			"color": PLAYER_ACCENT_COLORS[i % PLAYER_ACCENT_COLORS.size()],
			"first_turn_done": false,
		})

	board_slots = {1: 0, 2: 0, 3: 0, 4: 0, 5: 0}
	pigs_in_hole = 0
	current_player_index = 0
	rolls_this_turn = 0
	last_roll = 0
	winner_index = -1
	total_rolls_count = 0


func start_network_match(roster: Array, pool_pigs: int, my_idx: int) -> void:
	is_network_game = true
	local_player_index = clampi(my_idx, 0, maxi(0, roster.size() - 1))
	total_pigs_in_game = pool_pigs
	players.clear()
	var count := maxi(2, roster.size())
	@warning_ignore("integer_division")
	var per_player: int = mini(30, pool_pigs / count)
	for i in range(roster.size()):
		var entry: Dictionary = roster[i]
		players.append({
			"name": str(entry.get("name", "Player %d" % (i + 1))),
			"is_bot": false,
			"pigs": per_player,
			"color": PLAYER_ACCENT_COLORS[i % PLAYER_ACCENT_COLORS.size()],
			"first_turn_done": false,
		})

	board_slots = {1: 0, 2: 0, 3: 0, 4: 0, 5: 0}
	pigs_in_hole = 0
	current_player_index = 0
	rolls_this_turn = 0
	last_roll = 0
	winner_index = -1
	total_rolls_count = 0


func set_mp_player_name(new_name: String) -> void:
	mp_player_name = new_name.strip_edges().substr(0, 18)
	save_settings()


func get_local_device_name() -> String:
	if not mp_player_name.is_empty():
		return mp_player_name
	var custom := player_names[0].strip_edges() if player_names.size() > 0 else ""
	if not custom.is_empty():
		return custom
	var model := OS.get_model_name().strip_edges()
	if not model.is_empty() and model.to_lower() != "genericdevice":
		return model.substr(0, 18)
	var host_env := OS.get_environment("COMPUTERNAME").strip_edges()
	if not host_env.is_empty():
		return host_env.substr(0, 18)
	return I18n.t("default_player", [1])


func is_local_players_turn() -> bool:
	if players.is_empty() or is_game_over():
		return false
	if is_network_game:
		return current_player_index == local_player_index
	return not is_current_player_bot()


func get_displayed_player() -> Dictionary:
	if players.is_empty():
		return {}
	if is_network_game:
		var idx := clampi(local_player_index, 0, players.size() - 1)
		return players[idx]
	return players[current_player_index]


func save_match_state() -> void:
	if is_network_game or players.is_empty() or is_game_over():
		return
	var cfg := ConfigFile.new()
	cfg.set_value("match", "players", players)
	cfg.set_value("match", "board_slots", board_slots)
	cfg.set_value("match", "pigs_in_hole", pigs_in_hole)
	cfg.set_value("match", "current_player_index", current_player_index)
	cfg.set_value("match", "rolls_this_turn", rolls_this_turn)
	cfg.set_value("match", "last_roll", last_roll)
	cfg.set_value("match", "total_rolls_count", total_rolls_count)
	cfg.set_value("match", "total_pigs_in_game", total_pigs_in_game)
	cfg.save(SAVED_MATCH_PATH)


func has_saved_match() -> bool:
	return FileAccess.file_exists(SAVED_MATCH_PATH)


func load_saved_match() -> bool:
	var cfg := ConfigFile.new()
	if cfg.load(SAVED_MATCH_PATH) != OK:
		return false
	var saved_players = cfg.get_value("match", "players", [])
	if not (saved_players is Array) or saved_players.size() < 2:
		return false
	is_network_game = false
	local_player_index = 0
	players.clear()
	for p in saved_players:
		if p is Dictionary:
			players.append(p)
	board_slots = cfg.get_value("match", "board_slots", {1: 0, 2: 0, 3: 0, 4: 0, 5: 0})
	pigs_in_hole = int(cfg.get_value("match", "pigs_in_hole", 0))
	current_player_index = clampi(int(cfg.get_value("match", "current_player_index", 0)), 0, players.size() - 1)
	rolls_this_turn = int(cfg.get_value("match", "rolls_this_turn", 0))
	last_roll = int(cfg.get_value("match", "last_roll", 0))
	total_rolls_count = int(cfg.get_value("match", "total_rolls_count", 0))
	total_pigs_in_game = int(cfg.get_value("match", "total_pigs_in_game", 60))
	winner_index = -1
	return true


func clear_saved_match() -> void:
	if FileAccess.file_exists(SAVED_MATCH_PATH):
		DirAccess.remove_absolute(SAVED_MATCH_PATH)


func build_network_snapshot() -> Dictionary:
	var ser_players: Array = []
	for p in players:
		ser_players.append({
			"name": str(p.get("name", "Player")),
			"pigs": int(p.get("pigs", 0)),
			"first_turn_done": bool(p.get("first_turn_done", false)),
		})
	var ser_slots: Dictionary = {}
	for z in range(1, 6):
		ser_slots[str(z)] = int(board_slots.get(z, 0))
	return {
		"players": ser_players,
		"board_slots": ser_slots,
		"pigs_in_hole": pigs_in_hole,
		"current_player_index": current_player_index,
		"rolls_this_turn": rolls_this_turn,
		"last_roll": last_roll,
		"total_rolls_count": total_rolls_count,
		"total_pigs_in_game": total_pigs_in_game,
	}


func load_network_snapshot(snap: Dictionary, my_idx: int) -> void:
	is_network_game = true
	players.clear()
	var ser_players: Array = snap.get("players", [])
	for i in range(ser_players.size()):
		var entry: Dictionary = ser_players[i]
		players.append({
			"name": str(entry.get("name", "Player %d" % (i + 1))),
			"is_bot": false,
			"pigs": int(entry.get("pigs", 0)),
			"color": PLAYER_ACCENT_COLORS[i % PLAYER_ACCENT_COLORS.size()],
			"first_turn_done": bool(entry.get("first_turn_done", false)),
		})
	local_player_index = clampi(my_idx, 0, maxi(0, players.size() - 1))
	board_slots = {1: 0, 2: 0, 3: 0, 4: 0, 5: 0}
	var ser_slots: Dictionary = snap.get("board_slots", {})
	for z in range(1, 6):
		board_slots[z] = int(ser_slots.get(str(z), ser_slots.get(z, 0)))
	pigs_in_hole = int(snap.get("pigs_in_hole", 0))
	current_player_index = clampi(int(snap.get("current_player_index", 0)), 0, maxi(0, players.size() - 1))
	rolls_this_turn = int(snap.get("rolls_this_turn", 0))
	last_roll = int(snap.get("last_roll", 0))
	total_rolls_count = int(snap.get("total_rolls_count", 0))
	total_pigs_in_game = int(snap.get("total_pigs_in_game", 60))
	winner_index = -1


func get_current_player() -> Dictionary:
	if players.is_empty():
		return {}
	return players[current_player_index]


func is_current_player_bot() -> bool:
	if players.is_empty():
		return false
	return bool(players[current_player_index]["is_bot"])


func is_game_over() -> bool:
	return winner_index != -1


## Czy bieżący gracz jest jeszcze w swojej pierwszej turze (dokładnie 2 rzuty, bez Pas).
func is_first_turn_for_current_player() -> bool:
	var p := get_current_player()
	if p.is_empty():
		return false
	return not bool(p.get("first_turn_done", false))


func get_required_rolls_this_turn() -> int:
	return 2 if is_first_turn_for_current_player() else 1


func get_remaining_mandatory_rolls() -> int:
	return maxi(0, get_required_rolls_this_turn() - rolls_this_turn)


func can_pass_now() -> bool:
	if is_game_over() or players.is_empty():
		return false
	# W pierwszej turze w ogóle nie ma opcji Pas — gracz rzuca dokładnie 2 razy
	if is_first_turn_for_current_player():
		return false
	return rolls_this_turn >= 1


func roll_random_face() -> int:
	return _rng.randi_range(1, 6)


func is_zone_full(zone: int) -> bool:
	if zone < 1 or zone > 5:
		return false
	return int(board_slots.get(zone, 0)) >= int(SLOT_CAPACITIES[zone])


func apply_roll(roll: int) -> Dictionary:
	if is_game_over() or players.is_empty():
		return {}

	last_roll = roll
	rolls_this_turn += 1
	total_rolls_count += 1

	var player: Dictionary = players[current_player_index]

	var first_turn_limit_reached: bool = (not bool(player.get("first_turn_done", false))) and (rolls_this_turn >= 2)

	if roll == 6:
		player["pigs"] = maxi(0, int(player["pigs"]) - 1)
		pigs_in_hole += 1
		var won := int(player["pigs"]) <= 0
		if won:
			winner_index = current_player_index
		return {
			"roll": 6,
			"action": "hole",
			"count": 1,
			"turn_ended": won or first_turn_limit_reached,
			"first_turn_completed": first_turn_limit_reached and not won,
			"won": won,
		}

	var capacity: int = int(SLOT_CAPACITIES[roll])
	var occupied: int = int(board_slots[roll])

	if occupied < capacity:
		board_slots[roll] = occupied + 1
		player["pigs"] = maxi(0, int(player["pigs"]) - 1)
		var won := int(player["pigs"]) <= 0
		if won:
			winner_index = current_player_index
		return {
			"roll": roll,
			"action": "placed",
			"count": 1,
			"slot_index": occupied,
			"occupied_after": occupied + 1,
			"capacity": capacity,
			"turn_ended": won or first_turn_limit_reached,
			"first_turn_completed": first_turn_limit_reached and not won,
			"won": won,
		}

	# Wszystkie dołki na tym polu są zajęte -> zabierasz WSZYSTKIE świnki ze stołu!
	var taken: int = 0
	for z in range(1, 6):
		taken += int(board_slots[z])
		board_slots[z] = 0

	player["pigs"] = int(player["pigs"]) + taken
	return {
		"roll": roll,
		"action": "bust",
		"count": taken,
		"turn_ended": true,
		"won": false,
	}


func pass_turn() -> void:
	if players.is_empty() or is_game_over():
		return
	players[current_player_index]["first_turn_done"] = true
	current_player_index = (current_player_index + 1) % players.size()
	rolls_this_turn = 0
	last_roll = 0


func get_full_zones_count() -> int:
	var full_count := 0
	for zone in range(1, 6):
		if int(board_slots[zone]) >= int(SLOT_CAPACITIES[zone]):
			full_count += 1
	return full_count


func should_bot_pass() -> bool:
	if not can_pass_now() or is_game_over():
		return false

	var full_zones: int = get_full_zones_count()
	var current_pigs: int = int(get_current_player().get("pigs", get_pigs_per_player()))

	match bot_difficulty:
		BotDifficulty.EASY:
			# Ostrożny: szybko pasuje, unika ryzyka
			if full_zones == 0:
				var total_on_board := 0
				for z in range(1, 6):
					total_on_board += int(board_slots[z])
				return total_on_board >= 6 and _rng.randf() < 0.35
			if full_zones == 1:
				return _rng.randf() < 0.80
			return true

		BotDifficulty.MEDIUM:
			# Rozsądny: liczy opłacalność kolejnego rzutu
			if full_zones == 0:
				return false
			if current_pigs == 1 and full_zones <= 2:
				return false

			var total_on_board := 0
			for z in range(1, 6):
				total_on_board += int(board_slots[z])

			var expected_delta: float = -1.0
			for zone in range(1, 6):
				var cap: int = int(SLOT_CAPACITIES[zone])
				var occ: int = int(board_slots[zone])
				if occ < cap:
					expected_delta -= 1.0
				else:
					expected_delta += float(total_on_board)
			expected_delta /= 6.0
			return expected_delta >= -0.05

		BotDifficulty.HARD:
			# Ryzykant: lubi ciągnąć rzuty i kusić los!
			if full_zones == 0:
				return false
			if current_pigs <= 2 and full_zones <= 3:
				return false
			if full_zones == 1:
				return _rng.randf() < 0.18
			if full_zones == 2:
				return _rng.randf() < 0.50
			return _rng.randf() < 0.82

	return false


# --- WIBRACJE (Android / urządzenia mobilne) ---

func vibrate_roll() -> void:
	if not vibration_enabled:
		return
	Input.vibrate_handheld(35, 0.45)


func vibrate_six() -> void:
	if not vibration_enabled:
		return
	# Dłuższa, przyjemna wibracja przy wyrzuceniu 6 (dziura!)
	Input.vibrate_handheld(180, 0.85)


func vibrate_bust() -> void:
	if not vibration_enabled:
		return
	# Nieprzyjemna, szarpana seria wibracji przy zjedzeniu świnek
	_play_bust_vibration_pattern()


func _play_bust_vibration_pattern() -> void:
	Input.vibrate_handheld(95, 1.0)
	await get_tree().create_timer(0.14).timeout
	if not is_inside_tree() or not vibration_enabled:
		return
	Input.vibrate_handheld(95, 1.0)
	await get_tree().create_timer(0.14).timeout
	if not is_inside_tree() or not vibration_enabled:
		return
	Input.vibrate_handheld(220, 1.0)
