extends RefCounted

const Series = preload("res://tournament/series.gd")

# Capture the human roster at kickoff. A replacement cannot inherit a medal
# by occupying a disconnected player's slot. Unassigned slots belong to bots.
static func bind_stage(room, series: Series, players_by_slot: Dictionary) -> bool:
	if room.mode != "host" or room.waiting or room.winner >= 0:
		return false
	if series.phase != Series.Phase.PLAYING or series.current_sport() != "hockey":
		return false
	var teams := [[], []]
	var seen := {}
	for slot in players_by_slot:
		var id = players_by_slot[slot]
		if not slot is int or slot < 0 or slot >= room.count:
			return false
		if not id is String or not series.has_player(id) or seen.has(id):
			return false
		seen[id] = true
		teams[slot % 2].append(id)
	var number := series.stage
	room.hockey_finished.connect(func(team: int):
		series.finish_stage(number, teams[team])
	, CONNECT_ONE_SHOT)
	return true
