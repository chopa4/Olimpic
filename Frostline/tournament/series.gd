extends RefCounted

# One server-owned series per room. Player IDs are independent of ENet peers.
enum Phase { LOBBY, PLAYING, RESULTS, FINISHED }

var phase := Phase.LOBBY
var stage := 0
var _program: Array = []
var _gold: Dictionary = {}
var _results: Array = []

# The room selects a playable program before calling start.
func start(players: Array, program: Array) -> bool:
	if phase != Phase.LOBBY or players.is_empty() or program.is_empty():
		return false
	var scores := {}
	for id in players:
		if not id is String or id.strip_edges().is_empty() or scores.has(id):
			return false
		scores[id] = 0
	for sport in program:
		if not sport is String or sport.strip_edges().is_empty():
			return false
	_program = program.duplicate()
	_gold = scores
	stage = 1
	phase = Phase.PLAYING
	return true

func current_sport() -> String:
	return _program[stage - 1] if stage > 0 else ""

func has_player(id: String) -> bool:
	return _gold.has(id)

# Only the active simulation may submit a result. Validate the entire list
# before changing any totals. Empty recipients means no human won this stage.
func finish_stage(number: int, recipients: Array) -> bool:
	if phase != Phase.PLAYING or number != stage:
		return false
	var unique := {}
	for id in recipients:
		if not _gold.has(id) or unique.has(id):
			return false
		unique[id] = true
	for id in recipients:
		_gold[id] += 1
	_results.append({"stage": stage, "sport": current_sport(), "gold": recipients.duplicate()})
	phase = Phase.FINISHED if stage == _program.size() else Phase.RESULTS
	return true

func advance(completed_stage: int) -> bool:
	if phase != Phase.RESULTS or completed_stage != stage:
		return false
	stage += 1
	phase = Phase.PLAYING
	return true

func champions() -> Array:
	var leaders := []
	if phase != Phase.FINISHED:
		return leaders
	var best = _gold.values().max()
	for id in _gold:
		if best > 0 and _gold[id] == best:
			leaders.append(id)
	leaders.sort()
	return leaders

# Send on transitions and reconnect, never on every physics tick.
func snapshot() -> Dictionary:
	return {
		"phase": phase, "stage": stage, "program": _program.duplicate(),
		"gold": _gold.duplicate(), "results": _results.duplicate(true),
		"champions": champions()
	}
