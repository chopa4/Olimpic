extends Node

const Series = preload("res://tournament/series.gd")
const Hockey = preload("res://games/hockey/medals.gd")
const Catalog = preload("res://games/catalog.gd")

func _ready():
	if "series" in OS.get_cmdline_user_args():
		run.call_deferred()

func run():
	var room = load("res://game.gd").new()
	room.mode = "host"
	room.remote_room = true
	room.goal_limit = 2
	room.reset()
	var passed = exercise(room)
	room.free()
	if passed:
		print("PASS tournament, hockey team gold, repeat events, ties and invalid results")
	else:
		push_error("Tournament test failed")
	get_tree().quit(0 if passed else 1)

func exercise(room) -> bool:
	if not Catalog.can_schedule(["hockey"], 4): return false
	if Catalog.can_schedule(["hockey"], 7): return false
	if Catalog.can_schedule(["biathlon"], 3): return false
	if Catalog.can_schedule(["unknown"], 3): return false
	var series = Series.new()
	if series.start(["a", "a"], ["hockey"]): return false
	# Individual disciplines are simulated by supplying test results here.
	if not series.start(["a", "b", "c"], ["hockey", "race", "race"]): return false
	if series.advance(1): return false
	if series.finish_stage(1, ["a", "unknown"]): return false
	if series.finish_stage(1, ["a", "a"]): return false
	if Hockey.bind_stage(room, series, {0:"a", 1:"a"}): return false
	var roster = {0:"a", 1:"b", 4:"c"}
	if not Hockey.bind_stage(room, series, roster): return false
	roster.erase(4)
	room.award(0)
	if series.phase != Series.Phase.PLAYING: return false
	room.award(0)
	var report = series.snapshot()
	if report.gold != {"a":1, "b":0, "c":1}: return false
	report.gold.a = 100
	report.results[0].gold.clear()
	if series.snapshot().results[0].gold != ["a", "c"]: return false
	if series.finish_stage(1, ["a"]) or not series.advance(1): return false
	if series.finish_stage(1, ["a"]) or not series.finish_stage(2, ["b"]): return false
	if not series.advance(2) or not series.finish_stage(3, ["b"]): return false
	if series.champions() != ["b"] or series.advance(3): return false
	var tie = Series.new()
	if not tie.start(["a", "b"], ["race", "race"]): return false
	if not tie.finish_stage(1, ["b"]) or not tie.advance(1): return false
	if not tie.finish_stage(2, ["a"]) or tie.champions() != ["a", "b"]: return false
	var bots = Series.new()
	if not bots.start(["a"], ["hockey"]): return false
	if not bots.finish_stage(1, []) or not bots.champions().is_empty(): return false
	return true
