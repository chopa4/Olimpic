extends RefCounted

# Only server-approved IDs may appear in a live playlist. Do not load paths
# supplied by a player. Planned sports stay visible here for development.
const SPORTS = {
	"hockey": {"title": "Хоккей", "ready": true, "max_players": 6},
	"speed_skating": {"title": "Конькобежная гонка", "ready": false},
	"biathlon": {"title": "Биатлон", "ready": false},
	"curling": {"title": "Кёрлинг", "ready": false},
}

static func can_schedule(program: Array, player_count: int) -> bool:
	if program.is_empty() or player_count < 1:
		return false
	for sport in program:
		if not sport is String or not SPORTS.has(sport):
			return false
		var entry = SPORTS[sport]
		if not entry.ready or player_count > entry.max_players:
			return false
	return true
