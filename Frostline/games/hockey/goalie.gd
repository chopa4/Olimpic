extends RefCounted

# Local coordinates shared by the server, first-person equipment and replay.
const LEFT=4
const RIGHT=8
const HANDS=LEFT|RIGHT
const LIFT_TIME=.14

static func hand(side:int,lift:float)->Vector3:
	var rest=Vector3(-.48,.93,-.659) if side<0 else Vector3(.47,.80,-.72)
	return rest.lerp(Vector3(side*.91,1.43,-.54),lift)

static func lifts(player:Array)->Vector2:
	return player[15] if player.size()>15 else Vector2.ZERO

static func update(player:Array,flags:int,dt:float):
	var old=lifts(player)
	var step=dt/LIFT_TIME
	player[15]=Vector2(move_toward(old.x,float((flags&LEFT)!=0),step),move_toward(old.y,float((flags&RIGHT)!=0),step))
