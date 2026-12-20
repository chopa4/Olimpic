extends Node3D
signal hockey_finished(winning_team: int)

const Goalie=preload("res://games/hockey/goalie.gd")
const PORT=28165
const WHITE="f5fbff"
const LIME="cbff42"
var arena
var cam
var ui
var menu
var hud
var ip
var status
var size_button
var score
var hint
var banner
var radar
var dot
var markers=[]
var puck
var stick
var models=[]
var people=[]
var slots={}
var controls={}
var local=0
var count=6
var mode="menu"
var angle=0.0
var faceoff=0
var pitch=-.22
var pos=Vector2.ZERO
var vel=Vector2.ZERO
var goals=[0,0]
var freeze=0.0
var carrier=-1
# Kept server-side. Bots use their original automatic pickup rules.
enum Reception { AUTO, DEFLECT, CATCH }
var reception=[0,0,0,0,0,0,0]
const RECEIVE_FLAG=2
const PASS_POWER=11.
var loose=0.0
var charge=0.0
var swing=0.0
var shot=0.0
var tick=0
var test=""
var elapsed=0.0
var font
func panel(parent,x,y,w,h,c):
	var b=ColorRect.new()
	parent.add_child(b)
	b.position=Vector2(x,y)
	b.size=Vector2(w,h)
	b.color=Color(c)
	b.mouse_filter=Control.MOUSE_FILTER_IGNORE
	return b
func label(parent,t,x,y,w,h,s,c=WHITE,center=false):
	var b=Label.new()
	parent.add_child(b)
	b.text=t
	b.position=Vector2(x,y)
	b.size=Vector2(w,h)
	b.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	if center: b.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	b.add_theme_font_override("font",font)
	b.add_theme_font_size_override("font_size",s)
	b.add_theme_color_override("font_color",Color(c))
	b.mouse_filter=Control.MOUSE_FILTER_IGNORE
	return b
func button(t,x,y,w,cb,primary=false,parent=null):
	var b=Button.new()
	if parent==null: parent=menu
	parent.add_child(b)
	b.position=Vector2(x,y)
	b.size=Vector2(w,48)
	b.text=t
	b.add_theme_font_override("font",font)
	b.add_theme_font_size_override("font_size",18)
	for state in ["normal","hover","pressed","focus"]:
		var style=StyleBoxFlat.new()
		style.bg_color=Color(LIME if primary else "223953")
		if state=="hover": style.bg_color=Color("e1ff86" if primary else "36577d")
		style.set_corner_radius_all(7)
		b.add_theme_stylebox_override(state,style)
		b.add_theme_color_override("font_"+("" if state=="normal" else state+"_")+"color",Color("101c30" if primary else WHITE))
	b.focus_mode=Control.FOCUS_NONE
	b.pressed.connect(cb)
	return b
func layout():
	font.font_names=["Arial","Segoe UI"]
	font.font_weight=800
	add_child(ui)
	ui.add_child(menu)
	ui.add_child(hud)
	panel(menu,0,0,498,720,"091425f9")
	label(menu,"FROSTLINE",40,14,450,69,57)
	label(menu,"СЕЗОН  05     /     ЛЕДОВАЯ АРЕНА",46,79,410,27,15,LIME)
	size_button=button("3 × 3",46,119,92,resize_match)
	rules=button("Двое ворот",146,119,154,toggle_rule)
	role_button=button("Полевой",308,119,142,toggle_role)
	if arena.portraits.is_empty(): arena.load_faces()
	for i in 5:
		var b=button("",46+i*82,177,76,choose.bind(i))
		b.custom_minimum_size.y=86
		b.icon=arena.portraits[i]
		b.expand_icon=true
		b.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER
		picks.append(panel(menu,46+i*82,262,76,4,LIME))
	button("Играть с ботами",46,281,404,func(): start("solo"),true)
	button("Создать комнату на сервере",46,341,404,func(): online(""))
	menu.add_child(ip)
	ip.position=Vector2(46,401)
	ip.size=Vector2(250,48)
	ip.placeholder_text="Код комнаты или IP"
	ip.max_length=64
	ip.text_submitted.connect(func(_t): enter_game())
	button("Войти",304,401,146,enter_game)
	button("Создать матч по локальной сети",46,460,404,host)
	status=label(menu,"",46,514,417,47,14,"a2bedc")
	status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	label(menu,"WASD   Ход      F   Силовой      Tab   Статистика",46,613,430,31,14)
	button("Выход",46,649,130,func(): get_tree().quit())
	panel(menu,721,643,352,43,'091425df')
	label(menu,'Зажми ЛКМ и поверни игрока',722,643,350,43,17,WHITE,true)
	team_button=button("Команда  •  Авто",46,562,208,cycle_team)
	label(menu,"До победы",264,562,86,48,14)
	menu_limit=goal_selector(menu,351,562)
	build_lobby()
	volume=button("Звук  70%",226,649,224,adjust_audio)
	panel(hud,453,19,374,58,"081326ed")
	panel(hud,453,19,9,58,"176bf4")
	panel(hud,818,19,9,58,"ed3349")
	score=label(hud,"",462,19,356,58,17,WHITE,true)
	panel(hud,20,660,480,40,"081326dc")
	hint=label(hud,"",34,660,470,40,16)
	room_label=label(hud,"",24,20,410,43,21,LIME)
	room_label.add_theme_constant_override("outline_size",7)
	room_label.add_theme_color_override("font_outline_color",Color("091425"))
	banner=label(hud,"",290,132,700,70,44,WHITE,true)
	banner.add_theme_constant_override("outline_size",10)
	banner.add_theme_color_override("font_outline_color",Color("0a1a33"))
	panel(hud,634,357,12,4,"132439")
	panel(hud,638,353,4,12,"132439")
	panel(hud,550,633,180,7,"15283b")
	radar=panel(hud,550,633,0,7,LIME)
	var map=panel(hud,1142,489,116,209,"091425cf")
	panel(map,0,104,116,1,"87a1bc")
	for j in 7: markers.append(panel(map,0,0,9,9,"448eff" if j%2==0 else "ff5264"))
	dot=panel(map,0,0,6,6,LIME)
	hud.hide()
func resize_match():
	if mode!='menu': return
	count=6 if count==4 else 4
	size_button.text="%s × %s" % [count/2,count/2]
	refresh()
func _ready():
	if "--server" in OS.get_cmdline_user_args():
		dedicated()
		return
	var endpoints=ConfigFile.new()
	if endpoints.load("res://deployment.cfg")==OK:
		server_addr=endpoints.get_value("network","server",server_addr)
		update_url=endpoints.get_value("network","updates","")
	arena=preload("res://games/hockey/arena.gd").new()
	cam=Camera3D.new()
	ui=CanvasLayer.new()
	menu=Control.new()
	hud=Control.new()
	ip=LineEdit.new()
	puck=Node3D.new()
	stick=Node3D.new()
	font=SystemFont.new()
	locker=Control.new()
	name_box=LineEdit.new()
	session_cfg=ConfigFile.new()
	add_child(arena)
	prepare_audio()
	audio_clip('goal',1.25,218)
	audio_clip('hit',.105,340)
	add_child(cam)
	cam.fov=75
	add_child(puck)
	arena.part(puck,Vector3(0,.058,0),Vector3(.29,.107,.29),"091326",2)
	arena.shadow(puck,.4)
	add_child(stick)
	goal_cam=arena.goalie_equipment(self,arena.BLUE,true)
	arena.rod(stick,Vector3(.46,1.08,-.32),Vector3(.59,.08,-1.69),.052,"172438")
	arena.rod(stick,Vector3(.59,.08,-1.69),Vector3(.11,.08,-1.77),.113,"0b1424")
	arena.rod(stick,Vector3(.53,.54,-1.05),Vector3(.55,.41,-1.23),.058,LIME)
	arena.part(stick,Vector3(.487,.81,-.68),Vector3(.235,.228,.32),"10203a",1)
	arena.part(stick,Vector3(.495,.82,-.66),Vector3(.24,.23,.087),"2763ce")
	for j in 7: models.append(arena.player(j%2,[27,91,12,8,17,31,1][j]))
	layout()
	make_rink_extras()
	build_plus()
	multiplayer.peer_connected.connect(connected)
	multiplayer.peer_disconnected.connect(lan_depart)
	multiplayer.connection_failed.connect(func(): leave("Нет соединения. Проверь IP и сеть."))
	multiplayer.server_disconnected.connect(func(): leave("Ведущий завершил матч."))
	leave()
	choose(0)
	for arg in OS.get_cmdline_user_args():
		if arg=='updatecheck': test=arg; update_game(); continue
		if arg=='bench': test=arg; online(''); continue
		if arg=='duel': test=arg; online(''); continue
		if arg=='spar': test=arg; spar(); continue
		if arg=='matchtest': test=arg; trial(); continue
		if arg in ["tests5","style","review","gear","ice","finish","impact","air"]:
			test=arg
			demo5(arg)
			continue
		if arg=='lobbytest': test=arg; verify_room(); continue
		if arg=='goaltests': test=arg; verify_goals(); continue
		if arg=='keeper': test=arg; toggle_role(); start("solo"); continue
		if arg=='pads': test=arg; toggle_role(); choose(4); continue
		if arg=='shared': test=arg; toggle_rule(); toggle_role(); online(''); continue
		if arg=='netgoal': test=arg; toggle_role(); online(OS.get_environment("FROST_CODE")); continue
		if arg=="bout": test=arg; check_fight(); continue
		if arg not in ["host","client","solo","view","host6","menu","create","one","guest","rules"]: continue
		test=arg
		if arg=='menu': choose(4)
		if arg=='rules': tests5()
		if arg=='one': toggle_rule(); start("solo")
		if arg=='create': team_choice=1; choose(4); online('')
		if arg=="guest": team_choice=0; choose(3); online(OS.get_environment("FROST_CODE"))
		if arg=='host6': host()
		if arg=='host': host()
		if arg=='client': ip.text='127.0.0.1'; join_match()
		if arg=='solo': start('solo')
		if arg=='view': start('solo'); set_physics_process(false)
func leave(msg="Локальная сеть или VPN   /   UDP 28165"):
	lobby.hide()
	waiting=false
	owner_id=0
	goal_limit=int(menu_limit.value)
	mode="menu"
	clear_brawl()
	stop_plus()
	for snd in sounds.values(): snd.stop()
	code=""
	request=""
	if multiplayer.multiplayer_peer is ENetMultiplayerPeer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer=OfflineMultiplayerPeer.new()
	people.clear()
	slots.clear()
	controls.clear()
	menu.show()
	hud.hide()
	stick.hide()
	goal_cam.hide()
	status.text=msg
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	cam.position=Vector3(2.4,1.48,6)
	cam.look_at(Vector3(.4,1.18,0))
	for j in 7:
		arena.pose_reset(models[j])
		arena.goalie_pose(models[j],false)
		models[j].visible=j<4
		models[j].position=[Vector3(2.34,0,3.54),Vector3(3,0,-2),Vector3(-3,0,-4),Vector3(-1,0,-9),Vector3.ZERO,Vector3.ZERO,Vector3.ZERO][j]
		models[j].rotation.y=[.28,3.55,-.4,PI,0,0,0][j]
	puck.position=Vector3(2.29,0,2.1)
	models[0].rotation.y=PI+.15
	models[0].position=Vector3(2.69,.0,3.98)
	choose(skin)
	refresh()
	preview_kit()
	if not msg.begins_with("Локальная"): status.text=msg
func host():
	if mode!='menu': return
	multiplayer.server_relay=false
	var peer=ENetMultiplayerPeer.new()
	if peer.create_server(PORT,roster()-1)!=OK:
		status.text="Порт занят. Закрой другой матч."
		return
	multiplayer.multiplayer_peer=peer
	start("host")
func join_match():
	if ip.text.strip_edges()=="" or mode!="menu": return
	var peer=ENetMultiplayerPeer.new()
	if peer.create_client(ip.text.strip_edges(),PORT)!=OK:
		status.text="Проверь адрес ведущего."
		return
	mode="joining"
	status.text="Подключение…    Esc — отменить"
	multiplayer.multiplayer_peer=peer
func connected(id):
	if mode=="joining" and id==1:
		register.rpc_id(1,request,count,single,skin+10,goal_choice,my_kit+[team_choice,int(menu_limit.value)])
		return
	if mode=="dedicated": pending[id]=Time.get_ticks_msec(); return
@rpc("authority","call_remote","reliable")
func welcome(j,n,rule,token):
	single=rule
	code=token
	if test=='bench': printerr('TOKEN ',token)
	elif test!='': print('TOKEN ',token)
	# Older dedicated servers ignore skin_lan. Index 10..14 opts into compression.
	skin_lan.rpc_id(1,skin+10 if token!="" else skin)
	local=j
	count=n
	size_button.text='%s × %s' % [count/2,count/2]
	mode="client"
	faceoff=-1
	angle=starting_angle(j)
	waiting=true
	owner_id=0
	show_lobby()
func activate():
	lobby.hide()
	editing_room=false
	reset_motion()
	reset_view()
	refresh()
	prev_score=0
	if DisplayServer.get_name()!='headless': sounds.crowd.play()
	blade_timer=0
	if DisplayServer.get_name()!='headless': sounds.whistle.play()
	pitch=-.36 if keeper(local) else -.24
	charge=0
	swing=0
	shot=0
	menu.hide()
	hud.show()
	stick.show()
	if test=="": Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
func start(which):
	if mode!="menu": return
	skins=[0,1,2,3,4,0,1]
	mode=which
	if menu_limit.get_line_edit().has_focus(): menu_limit.apply()
	goal_limit=int(menu_limit.value)
	local=free_slot(goal_choice,team_choice)
	skins[local]=skin
	angle=starting_angle(local)
	goals=[0,0]
	season()
	kits[local]=my_kit.duplicate()
	reset()
	if mode=="host":
		waiting=true
		owner_id=1
		slots[1]=local
		show_lobby()
	else: activate()
func reset():
	faceoff=faceoff%999999+1
	controls.clear()
	fight.queued.fill(0.)
	reception.fill(Reception.AUTO)
	alt=0.
	vz=0.
	last_touch=-1
	assist=-1
	shooter=-1
	last_team=-1
	for x in fight.box: x[6]=-1; x[7]=0; x[8]=0
	people.clear()
	for j in roster():
		var spawn=spawn_point(j)
		people.append([spawn,Vector2.ZERO,look_at_puck(spawn,Vector2.ZERO),0.0,false,100.,0.,0.,0.,0.,0.,0.,0.,0.,0.])
		if keeper(j): people[j].append(Vector2.ZERO)
	pos=Vector2.ZERO
	vel=Vector2.ZERO
	carrier=-1
	loose=0
	freeze=0
	if not remote_room and mode in ["host","solo"]: face_puck()
func _input(e):
	if mode=="menu" and locker.visible and not e is InputEventMouseMotion:
		if e is InputEventKey and e.pressed and e.keycode==KEY_ESCAPE: close_locker()
		return
	if mode=='menu' and e is InputEventMouseMotion and e.position.x>500 and Input.is_mouse_button_pressed(1): models[0].rotation.y+=e.relative.x*.011
	if test!='': return
	if e is InputEventKey and e.pressed and e.keycode==KEY_ESCAPE:
		if mode!="menu": leave()
		else: ip.release_focus()
		return
	if waiting or mode in ["menu","joining"]: return
	if freeze>0: return
	if e is InputEventMouseMotion and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
		angle=wrapf(angle-e.relative.x*.0023,-PI,PI)
		pitch=clampf(pitch-e.relative.y*.002,-1.13,.37)
	if e is InputEventKey and e.pressed and not e.echo and e.physical_keycode==KEY_F: action(0)
	if e is InputEventMouseButton:
		if fight.left>0:
			if e.pressed and e.button_index in [1,2]: action(-1 if e.button_index==1 else 1)
			return
		if e.button_index==1 and not e.pressed: shot=14+charge*17; charge=0
		if e.button_index==MOUSE_BUTTON_RIGHT and e.pressed and carrier==local: shot=PASS_POWER
		if shot>0: swing=.21
func key(k): return float(Input.is_physical_key_pressed(k))
func forward(a): return Vector2(-sin(a),-cos(a))
func command(dt):
	var f=forward(angle)
	if fight.left<=0 and freeze<=0 and Input.is_mouse_button_pressed(1): charge=minf(1,charge+dt*1.21)
	elif test=='': charge=0.
	var move=f*(key(KEY_W)-key(KEY_S))+Vector2(-f.y,f.x)*(key(KEY_D)-key(KEY_A))
	var receive=fight.left<=0 and freeze<=0 and carrier!=local and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
	var hands=0
	if keeper(local) and fight.left<=0 and freeze<=0:
		if Input.is_physical_key_pressed(KEY_Q): hands|=Goalie.LEFT
		if Input.is_physical_key_pressed(KEY_E): hands|=Goalie.RIGHT
	var out=[move.limit_length(),angle,key(KEY_SHIFT),key(KEY_SPACE),shot,pitch,charge,receive,hands]
	shot=0
	return out
@rpc("any_peer","call_remote","unreliable_ordered",1)
func send_input(move:Vector2,a:float,fast:float,brake:float,power:float,aim:float,wind:float):
	var id=multiplayer.get_remote_sender_id()
	if mode=="dedicated":
		if membership.has(id): rooms[membership[id]].accept_input(id,move,a,fast,brake,power,aim,wind)
		return
	accept_input(id,move,a,fast,brake,power,aim,wind)
func accept_input(id,move,a,fast,brake,power,aim,wind):
	if not waiting and mode=='host' and slots.has(id) and move.is_finite() and is_finite(a) and is_finite(power) and is_finite(aim) and is_finite(wind):
		if not is_finite(brake) or brake<0 or brake>15999999: return
		# High bits identify the faceoff. Ignore late inputs from before the reset.
		var epoch=int(brake)>>4
		if epoch!=0 and epoch!=faceoff: return
		var flags=int(brake)&15
		if controls.has(id): power=maxf(power,controls[id][4])
		controls[id]=[move.limit_length(),wrapf(a,-PI,PI),float(fast>0),float(flags&1),clampf(power,0,31),clampf(aim,-1.13,.37),clampf(wind,0,1),bool(flags&RECEIVE_FLAG),flags&Goalie.HANDS]
@rpc("authority","call_remote","unreliable_ordered",2)
func state(players,p,v,g,t,o,styles,combat,extras):
	if mode!="client": return
	if players is PackedByteArray:
		if not p is int or p<=0 or p>16384: return
		var data=bytes_to_var(players.decompress(p,FileAccess.COMPRESSION_FASTLZ))
		if not data is Array or data.size()!=9: return
		if test=="bench" and gaps.size()==9: print("packed ",players.size()," raw ",p)
		apply_snapshot(data[0],data[1],data[2],data[3],data[4],data[5],data[6],data[7],data[8])
	else:
		apply_snapshot(players,p,v,g,t,o,styles,combat,extras)
func apply_snapshot(players,p,v,g,t,o,styles,combat,extras):
	if test=="bench":
		var now=Time.get_ticks_msec()
		if last_net>0: gaps.append(now-last_net)
		last_net=now
		if gaps.size()==10: print("payload ",var_to_bytes([players,p,v,g,t,o,styles,combat,extras]).size())
	var was_waiting=waiting
	var previous_faceoff=faceoff
	fight.receive(combat)
	receive_extra(extras)
	skins=styles
	people=players
	pos=p
	vel=v
	goals=g
	freeze=t
	carrier=o
	if waiting:
		if not was_waiting: show_lobby()
		else: refresh_lobby()
		return
	if was_waiting:
		if test!="": print("START target=",goal_limit," time=",clock_time)
		activate()
	if faceoff!=previous_faceoff or was_waiting: face_puck()
	snapshot_arrived()
	if test in ["bench","netgoal"]:
		for j in roster():
			if not keeper(j): continue
			var pose=Goalie.lifts(people[j])
			if pose in [Vector2.RIGHT,Vector2.DOWN,Vector2.ONE] and not seen_gloves.has(pose):
				seen_gloves[pose]=true
				print("GLOVES ",j," ",pose)
func bot(j):
	if keeper(j): return goalie_bot(j)
	var b=people[j]
	var side=1-2*(j%2)
	if single: side=1
	var net=Vector2((-1 if pos.x>0 else 1)*(1.08+sin(tick*.018+j)*.24),-16.65*side)
	var target=pos
	var lead=j
	for k in range(j%2,count,2):
		if not keeper(k) and people[k][0].distance_to(pos)<people[lead][0].distance_to(pos): lead=k
	if lead!=j and carrier!=j:
		target=Vector2(clampf(-pos.x*.52,-5,5),(-10 if single else clampf(pos.y*.52+side*6,-12,12)))
		if count==6 and j==(lead+2)%6: target=Vector2(-signf(pos.x)*4,pos.y*.52)
	var aim=net-b[0] if carrier==j else pos-b[0]
	var face=atan2(-aim.x,-aim.y)
	var a=rotate_toward(b[2],face,.085)
	var power=0.0
	if carrier==j:
		target=net
		if aim.length()<10 and absf(angle_difference(a,face))<.09: power=19 if tick%3 else 28
	elif carrier>=0 and carrier%2!=j%2 and aim.length()<2.1: power=12
	var p=b[0]
	var edge=signf(pos.y)
	if absf(pos.y)>LINE-.18 and (edge<0 or not single):
		var lane=1 if (pos.x>.01 or (absf(pos.x)<.01 and p.x>0)) else -1
		if carrier==j:
			target=Vector2(lane*3.35,edge*18.75) if absf(p.x)<2.62 else Vector2(lane*3.35,edge*13)
			var line=target-p
			a=atan2(-line.x,-line.y)
			power=0.
		elif lead==j and absf(pos.y)>LINE+.55 and p.y*edge<LINE+.92 and absf(pos.x)<2.65:
			target=Vector2(lane*2.7,edge*(15.9 if absf(p.x)<2.16 else 18.9))
	if carrier<0 and aim.length()<2.4 and vel.length()<1. and (absf(pos.x)>10.25 or absf(pos.y)>15.8):
		var outlet=Vector2(-pos.x,-.32*pos.y)
		if absf(pos.y)>16 and absf(pos.x)<2.4: outlet=Vector2(1 if pos.x>0 else -1,.16*signf(pos.y))
		a=atan2(-outlet.x,-outlet.y)
		power=11
	return [(target-p).limit_length()*.79,a,0,0,power,-.033 if tick%2 else -.19,0.]
func simulate(dt):
	if waiting: return
	if freeze>0:
		freeze-=dt
		if freeze<=0:
			if winner>=0:
				season()
				evt=[0,"",0]
				fight=preload("res://games/hockey/brawl.gd").new()
				if mode=="host":
					waiting=true
					if not remote_room: show_lobby()
			reset()
		return
	if fight.update(self,dt): return
	clock_time+=dt
	assist_time=maxf(0,assist_time-dt)
	if broken_time>0: broken_time-=dt
	loose-=dt
	# Check existing contact before players can skate past each other.
	for j in count:
		if people[j][13]>0: fight.impact(self,j)
	var requests=[]
	for j in roster():
		var b=people[j]
		var id=slots.find_key(j)
		var c=controls[1] if j==local and not remote_room else (controls.get(id,[Vector2.ZERO,b[2],0,0,0]) if id!=null else fight.ai(self,j))
		if id==null and (remote_room or j!=local):
			reception[j]=Reception.AUTO
		else:
			reception[j]=Reception.CATCH if c.size()>7 and c[7] else Reception.DEFLECT
		skate(j,b,c,dt)
		if fight.queued[j]>0: fight.try_check(self,j,dt)
		b[0]+=b[1]*dt
		for k in j:
			var diff=b[0]-people[k][0]
			var spacing=1.28 if fight.left>0 else (1.04 if keeper(j) or keeper(k) else .79)
			if diff.length_squared()<spacing*spacing:
				var bump=(diff.normalized() if diff.length()>.001 else Vector2.RIGHT)*(spacing-diff.length())*.5
				b[0]+=bump
				people[k][0]-=bump
		requests.append([c[4],c[5] if c.size()>5 else -.075])
		c[4]=0
	for j in roster():
		if people[j][13]>0 and fight.left<=0: fight.impact(self,j)
		constrain(j)
	if fight.left>0: return
	if carrier>=0 and people[carrier][7]>0: carrier=-1
	if carrier<0 and alt<=.18 and vel.length()<.05: vel=Vector2.ZERO
	if carrier>=0:
		var b=people[carrier]
		var f=forward(b[2])
		var prior=pos
		vel=b[1]
		pos=b[0]+f*(1.46 if keeper(carrier) else 1.86)+Vector2(-f.y,f.x)*(.0 if keeper(carrier) else .18+b[9])
		if intercept(prior,pos,carrier): return
		if goal_frame(prior,pos): return
		if absf(pos.x)>10.84 or absf(pos.y)>19.84:
			pos=pos.clamp(Vector2(-10.84,-19.84),Vector2(10.84,19.84))
			carrier=-1
			loose=.12
	for j in roster():
		var b=people[j]
		var f=forward(b[2])
		var d=pos-b[0]
		if requests[j][0]==PASS_POWER and reception[j]!=Reception.AUTO and carrier!=j: continue
		if requests[j][0]>0 and alt<.23 and b[7]<=0 and b[3]<=0 and d.length()<2.53 and (d.dot(f)>-.22 or (cbot(j) and carrier<0 and vel.length()<1. and d.length()<2.4)):
			touched(j)
			shooter=j
			b[3]=.29
			carrier=-1
			var power=requests[j][0]
			var slap=power>=27 and b[5]>=18
			if not slap: power=minf(power,26)
			b[12]=.32
			if slap:
				b[5]-=18
				event("slap",j)
			vel=f*power+b[1]*.19
			vz=0. if power<=13 else clampf((requests[j][1]+.235)*17.,0.,7.6)*power/27.
			if keeper(j) and cbot(j): vz=0.
			loose=.21
			break
	if carrier<0:
		var initial=pos
		var dest=pos+vel*dt
		var prior_alt=alt
		alt+=vz*dt-4.905*dt*dt
		vz-=9.81*dt
		if alt<=0:
			alt=0.
			vz=-vz*.35 if vz< -1. else 0.
		if not intercept(pos,dest,shooter if loose>.085 else -1,prior_alt):
			pos=dest
			if goal_frame(initial,dest): return
		vel=vel.move_toward(Vector2.ZERO,dt*(1.38 if alt<=0 else .19))
		if absf(pos.x)>10.84: vel.x*=-.79; pos.x=signf(pos.x)*10.84
		if absf(pos.y)>19.84: vel.y*=-.79; pos.y=signf(pos.y)*19.84
		if carrier>=0: return
		var best=1.09
		var speed=vel.length()
		for j in roster():
			# Stationary pucks can still be picked up by skating over them.
			if reception[j]==Reception.DEFLECT and speed>0.: continue
			var b=people[j]
			var dist=(b[0]+forward(b[2])*(1.18 if keeper(j) else 1.44)).distance_to(pos)
			if keeper(j): dist*=.79
			if absf(pos.y)>LINE+.6 and absf(pos.x)<1.9 and absf(b[0].y)<LINE+.2: continue
			if b[7]<=0 and alt<.13 and loose<=0 and dist<best and speed<(16 if keeper(j) else 9):
				best=dist
				carrier=j
				alt=0.
				vz=0.
				touched(j)
func _physics_process(dt):
	if mode=="dedicated":
		run_rooms(dt)
		return
	if mode in ["menu","joining"]: return
	tick+=1
	if waiting:
		if mode=="host" and tick%30==0:
			refresh_lobby()
			send_lan_state()
		return
	var c=command(dt)
	if test=='duel' and people.size()>local: c=auto_duel()
	if test=="netgoal":
		c[8]=[Goalie.LEFT,Goalie.RIGHT,Goalie.HANDS,0][mini(3,int(tick/32))]
		c[7]=true
	if test=="bench": c=[Vector2.RIGHT if tick%160<80 else Vector2.LEFT,0.,0.,0.,0.,-.24,0.]
	if mode=="client":
		if faceoff<0: return
		predict_input(c,dt)
		# Resend held controls periodically to recover from dropped packets.
		if c[4]==0 and c==last_input and tick-last_sent<6: return
		last_input=c
		last_sent=tick
		# Pack held buttons into the existing brake field.
		var flags=int(c[3])|(faceoff<<4)
		if c.size()>7 and c[7]: flags|=RECEIVE_FLAG
		if c.size()>8: flags|=c[8]
		send_input.rpc_id(1,c[0],c[1],c[2],float(flags),c[4],c[5] if c.size()>5 else -.25,c[6] if c.size()>6 else 0.)
	else:
		controls[1]=c
		simulate(dt)
		if mode=='host' and tick%2==0: send_lan_state()

func send_lan_state():
	for id in multiplayer.get_peers():
		if slots.has(id) and multiplayer.multiplayer_peer.get_peer(id).get_state()==ENetPacketPeer.STATE_CONNECTED:
			state.rpc_id(id,people,pos,vel,goals,freeze,carrier,skins,fight.snapshot(),extra_state())
func _process(dt):
	if mode=="dedicated": return
	if test!="" and test!="updatecheck":
		elapsed+=dt
		if waiting and editing_room and not test_started and test in ["bench","host","host6","duel"] and elapsed>2.3:
			test_started=true
			print("LOBBY owner time=",clock_time," players=",slots.size() if mode=="host" else lobby_slots.size())
			lobby_limit.value=7
			lobby_start.pressed.emit()
		if elapsed>(7.0 if test=="bench" else 33.0 if test=='duel' else 7.0 if test=='create' else (4.5 if test.begins_with('host') else 3.0)):
			if test=="bench" and gaps.size()>5:
				gaps.sort()
				print("BENCH max_step=",big_step," samples=",gaps.size()," med ",gaps[gaps.size()/2]," p95 ",gaps[int(gaps.size()*.95)]," max ",gaps[-1]," RTT ",multiplayer.multiplayer_peer.get_peer(1).get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME))
			print("MATCH waiting=",waiting," target=",goal_limit," time=",clock_time," owner=",editing_room)
			print("CHECK5 ", kits[0], " height=",alt," stats=",stats," ",mode," goalie=",keeper(local)," humans=",slots," roles=",people.map(func(p): return p[0])," fight=",fight.left," cooldown=",fight.cooldown," points=",fight.totals(count)," code=",code," single=",single," skins=",skins," local=",local," players=",people.size()," slots=",slots," pos=",pos)
			if DisplayServer.get_name()!="headless": get_viewport().get_texture().get_image().save_png("user://"+test+".png")
			leave()
			test=''
			get_tree().quit()
			return
	if waiting or mode in ["menu","joining"] or people.size()<=local: return
	if DisplayServer.get_name()!='headless': effects()
	var me=people[local]
	var base=Vector3(me[0].x,0,me[0].y)
	if mode=="client": base=visual_origin(dt)
	goal_cam.position=base
	goal_cam.rotation.y=angle
	cam.position=base+Vector3(0,1.07 if me[4] else 1.55,0)
	cam.rotation=Vector3(pitch,angle,0)
	swing=maxf(0,swing-dt)
	stick.position=base
	stick.rotation.y=angle-charge*.22+sin(swing*PI/.21)*.43
	puck.position=Vector3(pos.x,alt,pos.y)
	if mode=="client": puck.position=visual_puck(base)
	for j in 7:
		models[j].visible=j<roster() and j!=local
		markers[j].visible=j<roster()
		if j<roster():
			if models[j].get_meta("look",-1)!=skins[j]:
				arena.face(models[j],skins[j])
				models[j].set_meta("look",skins[j])
			var b=people[j]
			models[j].position=Vector3(b[0].x,0,b[0].y)
			models[j].rotation.y=b[2]
			if mode=="client" and j!=local: smooth_rival(j)
			markers[j].position=Vector2(54,100)+b[0]*5
			markers[j].color=Color(WHITE if j==local else ("ffb932" if single and keeper(j) else ("448eff" if j%2==0 else "ff5264")))
	dot.position=Vector2(55,101)+pos*5
	score.text="СИНИЕ  %d : %d  КРАСНЫЕ  ·  ДО %d" % [goals[0],goals[1],goal_limit]
	hint.text=("Синие   ↑" if local%2==0 else ("Красные   ↑" if single else "Красные   ↓"))+"    /    "+("ПКМ — пас" if carrier==local else ("Приём готов" if Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) else "Зажми ПКМ — приём"))+"    /    "+("Боты" if mode=="solo" else ("Онлайн: "+str(slots.size()) if mode=="host" else "В сети"))
	banner.text="ГОЛ!" if freeze>0 else ""
	radar.size.x=charge*180
	rink_visuals(dt)
	show_plus(dt)
	net_info.visible=mode=="client"
	if net_info.visible: net_info.text="%d мс   /   %d FPS"%[roundi(ping_ms),Engine.get_frames_per_second()]




var sounds={}
var prev_score=0
var old_vel=Vector2.ZERO
func audio_clip(tag,duration,freq):
	var clip=AudioStreamWAV.new()
	var bytes=PackedByteArray()
	clip.mix_rate=22050
	clip.format=AudioStreamWAV.FORMAT_16_BITS
	var rng=RandomNumberGenerator.new()
	for i in int(duration*22050):
		var t=i/22050.0
		var amp=exp(-5*t/duration)
		var v=(rng.randf_range(-.4,.4)+.55*sin(TAU*freq*t))*amp
		if tag=="goal": v=(sin(TAU*freq*t)+.56*sin(TAU*freq*1.5*t)+.3*sin(TAU*freq*2*t))*.38*minf(1,t*20)*pow(1-t/duration,.45)
		var sample=int(v*16800)
		bytes.append(sample&255)
		bytes.append((sample>>8)&255)
	clip.data=bytes
	var speaker=AudioStreamPlayer.new()
	speaker.stream=clip
	speaker.volume_db=-6
	add_child(speaker)
	sounds[tag]=speaker
func effects():
	var total=goals[0]+goals[1]
	if total>prev_score and freeze>0:
		sounds.horn.play()
		sounds.cheer.play()
		sounds.hit.stop()
	elif prev_freeze>0 and freeze<=0: sounds.whistle.play()
	elif vel.distance_to(old_vel)>6 and (absf(pos.x)>10.5 or absf(pos.y)>19.2): sounds.board.play()
	prev_freeze=freeze

	if vel.distance_to(old_vel)>9 and freeze<=0 and absf(pos.x)<10.5: sounds.hit.play()
	prev_score=total
	old_vel=vel
var single=false
var last_team=-1
var skin=0
var skins=[0,1,2,3,0,1,2]
var picks=[]
var rules
var room_label
var volume
var level=70
var prev_freeze=0.0
var request=""
var code=""
var rooms={}
var membership={}
var skin_support={}
var compact_peers={}
var pending={}
var remote_room=false
var server_addr="127.0.0.1"
const NET_PORT=28166

func prepare_audio():
	for key_name in ["horn","cheer","crowd","board","whistle","crack"]:
		var p=AudioStreamPlayer.new()
		p.stream=load("res://"+key_name+".wav")
		if key_name=="crowd":
			p.stream.loop_mode=AudioStreamWAV.LOOP_FORWARD
			p.stream.loop_end=p.stream.get_length()*p.stream.mix_rate
		p.volume_db=-12 if key_name=="crowd" else -5

		add_child(p)
		sounds[key_name]=p
	AudioServer.set_bus_volume_db(0,linear_to_db(.7))
func adjust_audio():
	level={70:100,100:0,0:35,35:70}[level]
	AudioServer.set_bus_mute(0,level==0)
	AudioServer.set_bus_volume_db(0,linear_to_db(maxf(.001,level*.01)))
	volume.text="Звук  "+str(level)+"%"
func choose(i):
	skin=i
	for j in 5: picks[j].visible=i==j
	arena.face(models[0],skin)
	models[0].set_meta("look",skin)
func toggle_rule():
	if mode!="menu": return
	single=not single
	refresh()
func refresh():
	rules.text="Одни ворота" if single else "Двое ворот"
	arena.get_node("South").visible=not single
	room_label.text=("КОД  "+code+"     " if code!="" else "")+("ОДНИ ВОРОТА  ↑" if single else "")
	role_button.text="Вратарь" if goal_choice else "Полевой"
	if mode=="menu":
		models[0].position=Vector3(3.21,.0,1.68) if goal_choice else Vector3(2.69,.0,3.98)
		arena.goalie_pose(models[0],goal_choice)
		status.text="Общий вратарь сверх состава. Свободные места займут боты." if single else ("В каждой команде два полевых и вратарь. Свободные места займут боты." if count==6 else "В каждой команде полевой и вратарь. Свободные места займут боты.")
func enter_game():
	var t=ip.text.strip_edges()
	if t.is_valid_ip_address(): join_match()
	elif t.length()==6 and t.is_valid_int(): online(t)
	else: status.text="Введи шестизначный код или IP ведущего."
func online(token):
	if mode!="menu": return
	if menu_limit.get_line_edit().has_focus(): menu_limit.apply()
	var peer=ENetMultiplayerPeer.new()
	if OS.has_environment("FROST_SERVER"): server_addr=OS.get_environment("FROST_SERVER")
	if peer.create_client(server_addr,NET_PORT)!=OK:
		status.text="Сервер недоступен."
		return
	request=token
	mode="joining"
	status.text="Подключение к серверу…    Esc — отменить"
	multiplayer.multiplayer_peer=peer
@rpc("any_peer","call_remote","reliable")
func skin_lan(index:int):
	var id=multiplayer.get_remote_sender_id()
	if mode=="dedicated" and membership.has(id) and index>=10 and index<=14: compact_peers[id]=true
	if mode=="host" and slots.has(id): skins[slots[id]]=clampi(index,0,4)
func dedicated():
	mode="dedicated"
	Engine.max_fps=60
	set_process(false)
	set_process_input(false)
	multiplayer.server_relay=false
	var peer=ENetMultiplayerPeer.new()
	if peer.create_server(NET_PORT,64,3)!=OK:
		push_error("Port unavailable")
		get_tree().quit(1)
		return
	multiplayer.multiplayer_peer=peer
	multiplayer.peer_connected.connect(connected)
	multiplayer.peer_disconnected.connect(depart)
	print("Frostline listening ",NET_PORT)
func depart(id):
	pending.erase(id)
	if not membership.has(id): return
	var token=membership[id]
	var r=rooms[token]
	r.fight.queued[r.slots[id]]=0.
	r.assign(r.slots[id],[])
	r.slots.erase(id)
	r.controls.erase(id)
	membership.erase(id)
	skin_support.erase(id)
	compact_peers.erase(id)
	if id==r.owner_id and not r.slots.is_empty(): r.owner_id=r.slots.keys()[0]
	if r.slots.is_empty():
		rooms.erase(token)
		r.free()
@rpc("any_peer","call_remote","reliable")
func register(token:String,n:int,rule:bool,index:int,wants_goal:bool=false,profile:Array=[]):
	var id=multiplayer.get_remote_sender_id()
	var team=-1
	var target=5
	if profile.size()==10 and profile[9] is int:
		target=clampi(profile[9],1,99)
		profile=profile.slice(0,9)
	if profile.size()==9 and profile[8] is int:
		team=profile[8]
		profile=profile.slice(0,8)
	if mode=="host" and not slots.has(id):
		var spot=free_slot(wants_goal,team)
		if spot<0: role_busy.rpc_id(id); return
		slots[id]=spot
		assign(spot,profile)
		people[spot][2]=look_at_puck(people[spot][0],pos)
		fight.arrive(spot)
		welcome.rpc_id(id,spot,count,single,"")
		return
	if mode!="dedicated" or not pending.has(id): return
	if token=="" and rooms.size()<12:
		var crypto=Crypto.new()
		while token=="" or rooms.has(token):
			token=str(100000+crypto.generate_random_bytes(4).decode_u32(0)%900000)
		var fresh=get_script().new()
		fresh.remote_room=true
		fresh.owner_id=id
		fresh.waiting=true
		fresh.goal_limit=target
		# Spread serialization across physics ticks when several rooms are active.
		fresh.tick=rooms.size()%3
		fresh.mode="host"
		fresh.single=rule
		fresh.count=6 if n==6 else 4
		fresh.reset()
		rooms[token]=fresh
	if not rooms.has(token) or rooms[token].slots.size()>=rooms[token].roster():
		denied.rpc_id(id)
		return
	var r=rooms[token]
	var spot=r.free_slot(wants_goal,team)
	if spot<0: role_busy.rpc_id(id); return
	for j in [spot]:
		r.fight.arrive(j)
		r.slots[id]=j
		r.assign(j,profile)
		r.people[j][2]=look_at_puck(r.people[j][0],r.pos)
		skin_support[id]=index>=10
		r.skins[j]=clampi(index-10 if index>=10 else index,0,4)
		membership[id]=token
		pending.erase(id)
		welcome.rpc_id(id,j,r.count,r.single,token)
		print("Room occupancy ",r.slots.size()," of ",r.roster())
		return
@rpc("authority","call_remote","reliable")
func denied():
	leave.call_deferred("Комната не найдена или нет свободных мест.")
func run_rooms(dt):
	if not pending.is_empty(): expire_pending()
	for token in rooms:
		var r=rooms[token]
		r.tick+=1
		if not r.waiting: r.simulate(dt)
		if r.tick%(30 if r.waiting else 3)==0: broadcast_room(r)
func expire_pending():
	for id in pending.keys():
		if Time.get_ticks_msec()-pending[id]>8000:
			multiplayer.multiplayer_peer.disconnect_peer(id)
			pending.erase(id)
# Keep the original RPC signature so older peers can share a room.
func broadcast_room(r):
	var combat=r.fight.snapshot()
	var extras=r.extra_state()
	var packet=PackedByteArray()
	var raw_size=0
	for id in r.slots:
		if multiplayer.multiplayer_peer.get_peer(id).get_state()!=ENetPacketPeer.STATE_CONNECTED: continue
		if compact_peers.has(id):
			if packet.is_empty():
				var raw=var_to_bytes([r.people,r.pos,r.vel,r.goals,r.freeze,r.carrier,r.skins,combat,extras])
				raw_size=raw.size()
				packet=raw.compress(FileAccess.COMPRESSION_FASTLZ)
			state.rpc_id(id,packet,raw_size,null,null,null,null,null,null,null)
		else:
			var styles=r.skins if skin_support.get(id,false) else r.skins.map(func(i): return mini(i,3))
			state.rpc_id(id,r.people,r.pos,r.vel,r.goals,r.freeze,r.carrier,styles,combat,extras)
func _exit_tree():
	if is_instance_valid(commentator): commentator.stop()
	for snd in sounds.values():
		snd.stop()
		snd.stream=null
func _notification(what):
	if what==NOTIFICATION_PREDELETE:
		for obj in [arena,cam,ui,menu,hud,ip,puck,stick,locker,name_box]:
			if is_instance_valid(obj) and not obj.get_parent(): obj.free()
		for r in rooms.values(): r.free()







var fight=preload("res://games/hockey/brawl.gd").new()
var refs=[]
var dropped=[]
var fists=[]
var fight_msg
var fight_panel
var blade_timer=0.0
var blade_index=0
var previous_speed=Vector2.ZERO
var last_fighting=false
var shown=[false,false,false,false,false,false,false]
var thrown=[0.0,0.0,0.0,0.0,0.0,0.0,0.0]
var old_anim=[0.,0.,0.,0.,0.,0.,0.]
var old_hits=[0.,0.,0.,0.,0.,0.,0.]
func make_rink_extras():
	for i in 2: refs.append(arena.official())
	for j in 7: dropped.append(arena.discarded())
	for i in [-1,1]:
		var f=arena.glove(cam,arena.BLUE,i)
		arena.part(f,Vector3(0,-.038,.248),Vector3(.171,.158,.33),"1b3457")
		fists.append(f)
	fight_panel=panel(hud,375,84,530,36,"081326de")
	fight_msg=label(fight_panel,"",0,0,530,36,16,LIME,true)
	for j in 6:
		var snd=AudioStreamPlayer.new()
		snd.stream=load("res://blade%d.wav"%j)
		add_child(snd)
		sounds["blade"+str(j)]=snd
	audio_clip("punch",.175,108)
func clear_brawl():
	fight=preload("res://games/hockey/brawl.gd").new()
	last_fighting=false
	for f in fists: f.hide()
	for r in refs: r.hide()
	for j in 7:
		shown[j]=false
		dropped[j].hide()
		models[j].get_node("Gear").show()
		models[j].get_node("Gear").rotation.y=0
		models[j].get_node("Arms").hide()
		models[j].rotation.x=0
	previous_speed=Vector2.ZERO
func action(hand):
	if mode=="client": challenge.rpc_id(1,hand)
	elif mode in ["solo","host"]: fight.act(self,local,hand)
@rpc("any_peer","call_remote","reliable",0)
func challenge(hand:int):
	var id=multiplayer.get_remote_sender_id()
	if hand not in [-1,0,1]: return
	if mode=="dedicated" and membership.has(id):
		var r=rooms[membership[id]]
		if not r.waiting: r.fight.act(r,r.slots[id],hand)
	elif mode=="host" and not waiting and slots.has(id): fight.act(self,slots[id],hand)
func skate_sound(dt):
	var speed=people[local][1]
	blade_timer-=dt
	var steering=forward(angle)*float(key(KEY_W)-key(KEY_S))+Vector2(cos(angle),-sin(angle))*float(key(KEY_D)-key(KEY_A))
	var braking=(speed.length()>4.5 and steering.length()>.5 and steering.normalized().dot(speed.normalized())<.65) or (key(KEY_SPACE)>0 and speed.length()>1.5) or (previous_speed.length()>3 and speed.normalized().dot(previous_speed.normalized())<.78)
	var pushing=key(KEY_W)+key(KEY_A)+key(KEY_D)+key(KEY_S)>0
	previous_speed=speed
	if freeze>0 or speed.length()<.8: return
	if (braking and blade_timer<.26) or (pushing and blade_timer<=0):
		blade_index=(blade_index+randi_range(1,3))%4
		var snd=sounds["blade"+str(4+blade_index%2 if braking else blade_index)]
		snd.pitch_scale=randf_range(.94,1.12)
		snd.volume_db=-3 if braking else lerpf(-13,-6,minf(speed.length()/9.,1.))
		snd.play()
		blade_timer=.93 if braking else clampf(.95-.044*speed.length(),.46,.82)
func skate_refs(dt):
	for i in 2:
		var side=1-2*i
		var r=refs[i]
		var phase=fight.time*.52+PI*i
		var dest=Vector3(side*(8.35+sin(phase)*1.12),0,clampf(pos.y*.52+sin(phase*.86)*6,-16,16))
		var focus=pos
		if fight.left>0:
			var center=Vector2.ZERO
			var total=0
			for j in roster():
				if fight.box[j][0]: center+=people[j][0]; total+=1
			focus=center/maxi(1,total)
			var radius=2.15 if fight.left<3 else 4.3
			dest=Vector3(clampf(focus.x+side*radius,-10,10),0,clampf(focus.y+side*1.6,-18,18))
		if not r.visible: r.position=dest; r.show()
		for guy in people:
			var away=dest-Vector3(guy[0].x,0,guy[0].y)
			if away.length()<1.25: dest+=away.normalized()*(1.25-away.length())
		dest=dest.clamp(Vector3(-10.4,0,-18.5),Vector3(10.4,0,18.5))
		var before=r.position
		r.position=r.position.move_toward(dest,dt*5.2)
		r.scale=Vector3.ONE if r.position.distance_to(Vector3(cam.position.x,0,cam.position.z))>.89 else Vector3.ONE*.001
		var heading=Vector3(focus.x,0,focus.y)-r.position
		r.rotation.y=rotate_toward(r.rotation.y,atan2(-heading.x,-heading.z),dt*4.4)
		var stride=sin(fight.time*7.5+i)*minf(.31,before.distance_to(r.position)/maxf(.001,dt)*.07)
		for s in [-1,1]:
			r.get_node(str(s)).rotation.x=stride*s
			r.get_node("Sleeve"+str(s)).rotation.x=1.48 if fight.left>0 and fight.left<3 else -.14-stride*s
func rink_visuals(dt):
	skate_refs(dt)
	var audio_on=DisplayServer.get_name()!="headless"
	if audio_on: skate_sound(dt)
	var active=fight.left>0
	var mine=fight.box[local]
	if active!=last_fighting:
		last_fighting=active
		charge=0
		shot=0
		if audio_on:
			sounds.whistle.play()
			if active: sounds.cheer.play()
	var txt="F   •   Силовой на скорости"
	if fight.cooldown>0:
		txt="F   Силовой    •    Драка через %d с"%ceili(fight.cooldown)
		if fight.cooldown>55: txt="Удары   %d  :  %d     •     Игра продолжается"%fight.totals(count)
	elif active:
		var hits=fight.totals(count)
		txt="ДРАКА    %d с    •    %d : %d    •    "%[ceili(fight.left),hits[0],hits[1]]
		txt+=("ЛКМ / ПКМ   Удары" if mine[0] else "Подъедь и нажми F")
	elif freeze>0: txt="Вбрасывание через %d с"%ceili(freeze)
	else:
		if people[local][6]>0: txt="Силовой через %.1f с"%people[local][6]
		elif people[local][5]<30: txt="Восстанови силы"
		if mine[8]>0: txt="F   •   Ответить дракой   %d с"%ceili(mine[8])
	if mine[8]>0 and not active: txt="F   •   Ответить дракой   %d с"%ceili(mine[8])
	if fight.ko>=0: txt="НОКАУТ   •   Судьи останавливают бой"
	if active: hint.text=('Синие' if local%2==0 else 'Красные')+'    /    '+('В перчатках' if mine[0] else 'Можно вступить в драку')
	if keeper(local) and not active:
		hint.text=("Общий вратарь" if single else ("Вратарь синих" if local%2==0 else "Вратарь красных"))+"   /   "+("ПКМ — пас" if carrier==local else "ПКМ — приём  •  Пробел — щитки")
		if freeze<=0: txt="Q — левая рука   •   E — правая   •   ПКМ — поймать"
	fight_msg.text=txt
	for j in roster():
		var b=fight.box[j]
		var m=models[j]
		var in_fight=b[0]
		var hit=sin(PI*b[1]/(.43 if in_fight else .36))
		m.rotation.x=-b[9]*.65
		arena.goalie_pose(m,keeper(j) and not in_fight,people[j][4])
		m.get_node("Gear").visible=not in_fight and not keeper(j)
		m.get_node("Gear").rotation.y=hit*1.05
		m.get_node("Arms").visible=in_fight
		if in_fight:
			for i in [-1,1]:
				var arm=m.get_node("Arms/"+str(i))
				var reach=hit if i==b[2] else 0.
				arm.position.z=-.08-.42*reach
				arm.rotation.y=.27*reach*i
				arm.rotation.x=.15*reach
		if audio_on and b[1]>old_anim[j] and not in_fight: sounds.hit.play()
		if audio_on and b[9]>old_hits[j]: sounds.punch.play()
		old_anim[j]=b[1]
		old_hits[j]=b[9]
		if in_fight and not shown[j]: thrown[j]=0
		shown[j]=in_fight
		var drop=dropped[j]
		drop.visible=in_fight
		if in_fight:
			thrown[j]=minf(1,thrown[j]+dt*1.36)
			var t=thrown[j]
			var dir=forward(b[5]+1.37)
			var p=b[4]+dir*(.44+1.6*t)
			drop.position=Vector3(clampf(p.x,-10,10),.063+.85*(1-t)+2.6*t*(1-t),clampf(p.y,-18.7,18.7))
			drop.rotation=Vector3(0,b[5]+t*4.55,(1-t)*1.1)
		if j==local:
			stick.visible=not in_fight and not keeper(j)
			goal_cam.visible=not in_fight and keeper(j)
			if goal_cam.visible:
				arena.move_gloves(goal_cam,view_lifts if mode=="client" else Goalie.lifts(people[j]))
			stick.rotation.y+=hit*.99
			for i in 2:
				var f=fists[i]
				f.visible=in_fight
				var side=i*2-1
				var punch=hit if side==b[2] else 0.
				f.position=Vector3(side*(.295-.169*punch),-.225+.18*punch+.012*sin(fight.time*7+i),-.56-.49*punch)
				f.rotation=Vector3(.24,side*.26,side*.32)
			if in_fight: cam.rotation.x+=b[9]*.48
			for f in fists: f.get_child(1).material_override=arena.mat(arena.RED if local%2 else arena.BLUE)
func spar():
	start("solo")
	people[1][0]=Vector2(0,1.6)
	fight.left=20
	fight.enter(self,0)
	fight.enter(self,1)
func check_fight():
	tests5()
func auto_duel():
	var k=fight.nearest(self,local,100,false,false)
	if k<0: return [Vector2.ZERO,angle,0,0,0]
	var d=people[k][0]-people[local][0]
	angle=atan2(-d.x,-d.y)
	if d.length()<2.1 and tick%30==0:
		action(0 if fight.left==0 else 1)
	return [d.normalized() if d.length()>1.4 else Vector2.ZERO,angle,1,0,0]




var goal_cam
var view_lifts=Vector2.ZERO
var goal_choice=false
var team_choice=-1
var team_button
var role_button
var shooter=-1
func toggle_role():
	if mode!="menu": return
	goal_choice=not goal_choice
	refresh()
func roster():
	return count+int(single)
func keeper(j):
	return j==count if single else j>=count-2
func net_side(j):
	return -1 if single or j%2==1 else 1
func spawn_point(j):
	var side=1-2*(j%2)
	return Vector2(0,15.7*net_side(j)) if keeper(j) else Vector2([0,-4,4][j/2]*side,[3,9,10][j/2]*side)

func look_at_puck(origin:Vector2,target:Vector2):
	return atan2(origin.x-target.x,origin.y-target.y)

func starting_angle(j):
	return look_at_puck(spawn_point(j),Vector2.ZERO)

func face_puck():
	angle=look_at_puck(people[local][0],pos)
	pitch=-.36 if keeper(local) else -.24
	shot=0.
	charge=0.
	swing=0.
	last_input=[]
	rival_pos.clear()
	rival_yaw.clear()
func cycle_team():
	if mode!="menu": return
	team_choice=(team_choice+2)%3-1
	team_button.text="Команда  •  "+["Авто","Синие","Красные"][team_choice+1]
	team_button.modulate=Color(["ffffff","89ceff","ff969e"][team_choice+1])
func free_slot(want,team=-1):
	for j in roster():
		if team in [0,1] and not (single and want) and j%2!=team: continue
		if keeper(j)==want and j not in slots.values(): return j
	return -1
@rpc("authority","call_remote","reliable")
func role_busy():
	leave.call_deferred("Место занято. Смени команду или роль и войди снова.")
func touched(j):
	if not (single and keeper(j)):
		last_team=j%2
		if last_touch!=j:
			if last_touch>=0 and last_touch%2==j%2:
				assist=last_touch
				assist_time=8.
			else: assist=-1
			last_touch=j
func goalie_bot(j):
	var b=people[j]
	var side=net_side(j)
	var base=PI if side<0 else 0.
	var toward=vel.y*side
	var gap=15.7-side*pos.y
	var predicted=pos.x
	if toward>4 and gap>0: predicted+=vel.x*clampf(gap/toward,0,.34)
	var lateral=clampf(predicted*clampf(1.0-maxf(gap,0)*.051,.15,.96),-1.24,1.24)
	var line=15.7+.28*clampf(absf(pos.x)/5.,0,1)
	var delta=Vector2(lateral,line*side)-b[0]
	var aim=pos-b[0]
	var yaw=base+clampf(angle_difference(base,atan2(-aim.x,-aim.y)),-.62,.62)
	var low=gap<4.4 and gap>-.7 and absf(pos.x)<3.2 and (toward>5 or carrier>=0)
	var power=0.
	if carrier==j:
		yaw=base+.34*signf(b[0].x+.01)
		if absf(angle_difference(b[2],yaw))<.12: power=18.
	if fight.left>0: return [Vector2.ZERO,base,0,1,0]
	return [(delta*2.7).limit_length(.69),rotate_toward(b[2],yaw,.072),0,int(low),power]

# The blade is a segment with round ends. Sample the swept puck path at
# intervals shorter than its radius so high-speed shots cannot tunnel through.
func intercept(from:Vector2,to:Vector2,ignore:int,from_alt:float=-1.):
	var held=carrier>=0
	var steps=maxi(1,ceili(from.distance_to(to)/.085))
	for step in range(1,steps+1):
		var fraction=float(step)/steps
		var q=from.lerp(to,fraction)
		var height=lerpf(from_alt,alt,fraction) if from_alt>=0 else alt
		for j in roster():
			if j==ignore or (held and not keeper(j)) or people[j][7]>.4: continue
			var b=people[j]
			var rel=q-b[0]
			if rel.length_squared()>5.5: continue
			var f=forward(b[2])
			var right=Vector2(-f.y,f.x)
			var g=keeper(j)
			var catching=not held and reception[j]==Reception.CATCH and b[7]<=0
			if catching and absf(q.y)>LINE+.6 and absf(q.x)<1.9 and absf(b[0].y)<LINE+.2:
				catching=false
			var a=b[0]+f*(1.24 if g else 1.77)+right*(-.58 if g else .11)
			var edge=b[0]+f*(1.24 if g else 1.69)+right*(.54 if g else .59)
			# Stick, torso/pads, left catcher, right blocker.
			for kind in (4 if g else 2):
				var point
				var radius
				if kind==0:
					if height>(.35 if catching else .165): continue
					point=Geometry2D.get_closest_point_to_segment(q,a,edge)
					radius=.62 if catching else (.206 if g else .19)
				elif kind>=2:
					var side=-1 if kind==2 else 1
					var hand=Goalie.hand(side,Goalie.lifts(b)[kind-2])
					var dy=height+.058-hand.y
					if absf(dy)>=.35: continue
					point=b[0]+right*hand.x-f*hand.z
					radius=sqrt(.35*.35-dy*dy)
				elif g:
					# Dropping the pads widens the base. The chest and mask stay solid.
					if height>1.86: continue
					var span=.32
					if height<.56: span=.78 if b[4] else .397
					elif height>1.54: span=.12
					var depth=clampf(rel.dot(f),-.06,.21)
					point=b[0]+f*depth+right*clampf(rel.dot(right),-span,span)
					radius=.294
				else:
					if height>1.82: continue
					point=b[0]
					radius=.46 if height<.8 else .35
				var diff=q-point
				if diff.length_squared()>=radius*radius: continue
				var normal=diff.normalized() if diff.length_squared()>.00001 else f
				var incoming=(to-from)*60. if held else vel
				if not held and incoming.dot(normal)>=0 and not (catching and kind==0 and rel.dot(incoming)<0):
					# A close-range release can start inside the chest.
					if not g or kind!=1 or rel.dot(incoming)>=0: continue
					normal=-incoming.normalized()
				if g and held and rel.dot(f)>=0: normal=f
				if g and shooter>=0 and (single or shooter%2!=j%2) and vel.y*net_side(j)>3 and absf(pos.y)>12:
					stats[j][2]+=1
					event("save",j)
				if not g or single: touched(j)
				vz=-absf(vz)*.4
				pos=point+normal*(radius+.015)
				carrier=-1
				shooter=-1
				var speed=incoming.length()
				var auto_catch=reception[j]==Reception.AUTO and ((g and speed<(21 if alt>.5 else 15) and normal.dot(f)>-.05) or (speed<3. and alt<.18 and rel.dot(f)>0))
				if not held and (catching or auto_catch):
					carrier=j
					touched(j)
					vz=0.
					alt=0.
					vel=Vector2.ZERO
					loose=0.
				else:
					vel=incoming.bounce(normal)*(.49 if g else .71)
					if held: vel=normal*5.2+right*clampf(rel.dot(right)*3,-2.,2.)
					if g and vel.dot(f)<1.7 and rel.dot(f)>0: vel+=f*(1.7-vel.dot(f))
					loose=.145
				return true
	return false
func verify_keeper():
	var room=get_script().new()
	room.remote_room=true
	room.mode="host"
	var ok=room.keeper_cases()
	room.free()
	return ok

func keeper_cases():
	for j in [4,5]:
		slots[42]=j
		for flags in [0,1,4,8,7,11,15]:
			reset()
			accept_input(42,Vector2.ZERO,starting_angle(j),0.,float(flags),0.,0.,0.)
			for i in 10: simulate(1./60)
			var b=people[j]
			var f=forward(b[2])
			var right=Vector2(-f.y,f.x)
			if b[4]!=bool(flags&1): return false
			if Goalie.lifts(b)!=Vector2(int(bool(flags&4)),int(bool(flags&8))): return false
			for height in [.15,.63,1.08,1.29,1.7]:
				carrier=-1
				alt=height
				vel=-f*31
				if not intercept(b[0]+f*.65,b[0]+f*.14,-1): return false
				if flags&RECEIVE_FLAG:
					if carrier!=j: return false
				elif vel.dot(f)<=0: return false
			for side in [-1,1]:
				carrier=-1
				alt=1.28
				vel=-f*31
				var target=b[0]+right*side*.91
				var hit=intercept(target+f*.98,target+f*.46,-1)
				if hit!=bool(flags&(Goalie.LEFT if side<0 else Goalie.RIGHT)): return false
				if hit and (carrier==j)!=bool(flags&RECEIVE_FLAG): return false
				if hit and carrier<0 and vel.dot(f)<=0: return false
			carrier=-1
			alt=1.3
			vel=-f*31
			var corner=b[0]+right*1.38
			if intercept(corner+f*1.1,corner,-1): return false
			accept_input(42,Vector2.ZERO,starting_angle(j),0.,0.,0.,0.,0.)
			for i in 10: skate(j,b,controls[42],1./60)
			if Goalie.lifts(b)!=Vector2.ZERO: return false
	return true

func verify_room():
	var r=get_script().new()
	r.mode="host"
	r.remote_room=true
	r.owner_id=42
	r.slots={42:0,43:1}
	r.waiting=true
	r.reset()
	r.apply_room_settings(43,9,true)
	r.accept_input(42,Vector2.RIGHT,1.,0.,0.,20.,0.,0.)
	r.simulate(.3)
	if not r.waiting or r.goal_limit!=5 or r.clock_time!=0. or not r.controls.is_empty():
		r.free()
		fail_test("waiting or permissions")
		return
	for limit in [1,3,7,99]:
		r.apply_room_settings(42,limit,false)
		r.apply_room_settings(42,limit,true)
		r.apply_room_settings(42,12,false)
		if r.waiting or r.goal_limit!=limit:
			r.free()
			fail_test("starting or locked target")
			return
		for i in limit:
			r.award(0)
			if (r.winner==0)!=(i==limit-1):
				r.free()
				fail_test("victory limit")
				return
		r.simulate(12.)
		if not r.waiting or r.winner!=-1 or r.goals!=[0,0]:
			r.free()
			fail_test("back to lobby")
			return
	r.free()
	print("PASS lobby, owner permissions, frozen controls, victory 1/3/7/99, rematch")
	get_tree().quit()

func verify_goals():
	if not verify_keeper():
		fail_test("keeper torso, gloves or high corner")
		return
	print("PASS both nets, standing and butterfly, mask, left/right hands, release, upper corner")
	for n in [4,6]:
		for rule in [false,true]:
			single=rule
			count=n
			reset()
			slots.clear()
			for i in (n if rule else n-2):
				if not (free_slot(false)==i):
					fail_test("free_slot(false)==i")
					return
				slots[i+1]=i
			if not (free_slot(false)==-1):
				fail_test("free_slot(false)==-1")
				return
			if not (free_slot(true)==(n if rule else n-2)):
				fail_test("free_slot(true)==(n if rule else n-2)")
				return
			if not (people.size()==roster()):
				fail_test("people.size()==roster()")
				return
			for i in roster():
				if forward(people[i][2]).dot((pos-people[i][0]).normalized())<.99999:
					fail_test("spawn heading")
					return
				if keeper(i):
					if not (absf(people[i][0].y)>15.5):
						fail_test("absf(people[i][0].y)>15.5")
						return
	slots.clear()
	single=false
	count=6
	reset()
	for i in [0,4]:
		var blade=people[i][0]+Vector2(.31,-1.7 if i==0 else -1.24)
		carrier=-1
		vel=Vector2(0,30)
		if not (intercept(blade-Vector2(0,.27),blade+Vector2(0,.24),-1)):
			fail_test("intercept(blade-Vector2(0,.27),blade+Vector2(0,.24),-1)")
			return
		if not (vel.y<0 and carrier==-1):
			fail_test("vel.y<0 and carrier==-1")
			return
	carrier=-1
	vel=Vector2(0,10)
	if not (intercept(Vector2(0,14.18),Vector2(0,14.47),-1)):
		fail_test("intercept(Vector2(0,14.18),Vector2(0,14.47),-1)")
		return
	if not (carrier==4):
		fail_test("carrier==4")
		return
	carrier=-1
	vel=Vector2(0,30)
	if not (not intercept(Vector2(1.39,15.07),Vector2(1.39,15.62),-1)):
		fail_test("not intercept(Vector2(1.39,15.07),Vector2(1.39,15.62),-1)")
		return
	people[4][4]=true
	if not (intercept(Vector2(.98,15.07),Vector2(.98,15.62),-1)):
		fail_test("intercept(Vector2(.98,15.07),Vector2(.98,15.62),-1)")
		return
	print("PASS spawn headings, roster, stick rebounds, catch, corner, butterfly")
	get_tree().quit()



func trial():
	remote_room=true
	for n in [4,6]:
		for rule in [false,true]:
			count=n
			single=rule
			reset()
			goals=[0,0]
			var still=0
			var max_still=0
			var saves=0
			for i in 10800:
				tick+=1
				var before=pos
				var old=vel
				simulate(1./60)
				if i==10799 and max_still>500: print("DBG ",people.map(func(p): return p[0])," vel=",vel," alt=",alt," loose=",loose)
				if freeze<=0 and absf(pos.y)>15 and signf(old.y)!=signf(vel.y) and absf(old.y)>10: saves+=1
				still=still+1 if pos.distance_to(before)<.005 and freeze<=0 else 0
				max_still=maxi(still,max_still)
			print(n," single=",single," goals=",goals," reversals=",saves," still=",max_still," pos=",pos," carrier=",carrier)
	get_tree().quit()



const LINE=16.65
const PALETTE=["142039","ee3756","1673ed","cbff42","ff972b","f0f7ff","904de9"]
var my_kit=["FROST",27,0,180,2,0,0,0]
var kits=[]
var stats=[]
var clock_time=0.
var winner=-1
var mvp=-1
var last_touch=-1
var assist=-1
var assist_time=0.
var alt=0.
var vz=0.
var evt=[0,"",0]
var broken=Vector2.ZERO
var broken_time=0.

func _init():
	season()
	for i in 7: kits.append(bot_kit(i))
func bot_kit(j):
	return [["СЕВЕР","ГРОМ","ХОЛОД","ИСКРА","СТЕНА","БУРЯ","ЛЁД"][j],[27,91,12,8,17,31,1][j],0,180,2,0,0,0]
func clean_kit(data,j):
	var out=bot_kit(j)
	if data.size()!=8 or not data[0] is String: return out
	var title=""
	for c in data[0].left(12).to_upper():
		if c in "ABCDEFGHIJKLMNOPQRSTUVWXYZАБВГДЕЁЖЗИЙКЛМНОПРСТУФХЦЧШЩЪЫЬЭЮЯ0123456789- ": title+=c
	if title.strip_edges()!="": out[0]=title.strip_edges()
	for k in range(1,8):
		if data[k] is int or data[k] is float:
			out[k]=clampi(int(data[k]),[0,1,0,165,0,0,0,0][k],[0,99,6,200,4,2,2,2][k])
	return out
func assign(j,data):
	kits[j]=clean_kit(data,j)
	if winner<0: stats[j]=[0,0,0,0]
	if last_touch==j: last_touch=-1
	if assist==j: assist=-1
func lan_depart(id):
	if slots.has(id):
		fight.queued[slots[id]]=0.
		assign(slots[id],[])
	slots.erase(id)
	controls.erase(id)
func season():
	stats=[]
	for j in 7: stats.append([0,0,0,0])
	goals=[0,0]
	clock_time=0.
	mvp=-1
	winner=-1
func cbot(j):
	return j not in slots.values() and (remote_room or j!=local)
func extra_state():
	return [alt,stats,kits,evt,clock_time,winner,mvp,broken,broken_time,faceoff,waiting,goal_limit,owner_id,slots.values() if waiting else []]
func receive_extra(v):
	alt=v[0]
	stats=v[1]
	kits=v[2]
	evt=v[3]
	clock_time=v[4]
	winner=v[5]
	mvp=v[6]
	broken=v[7]
	broken_time=v[8]
	faceoff=v[9] if v.size()>9 else 0
	waiting=v.size()>10 and v[10]
	goal_limit=v[11] if v.size()>11 else 5
	owner_id=v[12] if v.size()>12 else 0
	lobby_slots=v[13] if v.size()>13 else []
func event(kind,j):
	evt=[evt[0]+1,kind,j]
func skate(j,b,c,dt):
	for k in [6,7,8,10,12,13]: b[k]=maxf(0,b[k]-dt)
	b[3]-=dt
	var down=b[7]>0
	var sprint=c[2]>0 and c[0].length()>.4 and not down and not b[4] and fight.left<=0
	b[5]=clampf(b[5]+dt*(-16 if sprint and b[5]>0 else (0 if sprint else 12)),0,100)
	var boost=sprint and b[5]>1
	b[2]=c[1]
	b[4]=keeper(j) and c[3]>0 and fight.left<=0
	if keeper(j) and b.size()>15:
		Goalie.update(b,c[8] if c.size()>8 and not down and fight.left<=0 else 0,dt)
	var f=forward(b[2])
	var lateral=Vector2(-f.y,f.x).dot(c[0])
	b[9]=move_toward(b[9],lateral*.74 if j==carrier and not keeper(j) else 0.,dt*5.4)
	b[11]=c[6] if c.size()>6 else 0.
	if down:
		b[1]=b[1].move_toward(Vector2.ZERO,dt*6.8)
	elif b[13]<=0:
		var top=(3.45 if fight.box[j][0] else 6.3) if fight.left>0 else (10.4 if boost else 7.)
		b[1]=b[1].move_toward(c[0]*top,dt*(22 if c[0]!=Vector2.ZERO else 4.1))
		if b[4]: b[1]=b[1].limit_length(2.7)
		elif c[3]: b[1]=b[1].move_toward(Vector2.ZERO,dt*34)
func constrain(j):
	var b=people[j]
	var x=b[0]
	var edge=x.clamp(Vector2(-10.56,-19.56),Vector2(10.56,19.56))
	if edge!=x:
		var normal=(edge-x).normalized()
		if b[7]>0 and b[14]>6.8 and b[1].dot(normal)<-3:
			b[7]=1.52
			b[10]=6.
			if b[14]>9.6 and broken_time<=0:
				broken=edge
				broken_time=9.
				event("glass",j)
			b[14]=0.
		if b[1].dot(normal)<0: b[1]=b[1].bounce(normal)*.32
		b[0]=edge
	var side=signf(b[0].y)
	if single and side>0: return
	if absf(b[0].x)<2. and absf(b[0].y)>LINE-.36 and absf(b[0].y)<LINE+1.24:
		var u=absf(b[0].y)
		var d=minf(u-LINE+.36,LINE+1.24-u)
		if 2.-absf(b[0].x)<d:
			b[0].x=signf(b[0].x)*2.
			b[1].x=0
		else:
			b[0].y=side*(LINE-.36 if u<LINE+.44 else LINE+1.24)
			b[1].y=0
func goal_frame(start:Vector2,end:Vector2):
	if maxf(absf(start.y),absf(end.y))<LINE-.25: return false
	var side=signf(end.y)
	if single and side>0: return false
	var steps=maxi(1,ceili(start.distance_to(end)/.05))
	var old=start
	for i in range(1,steps+1):
		var q=start.lerp(end,float(i)/steps)
		var z=q.y*side-LINE
		var x=absf(q.x)
		if z>0 and z<.87 and x<1.65 and alt>1.45 and alt<=1.64 and vz<0:
			alt=1.66
			vz=maxf(1.7,-vz*.53)
			vel.y=side*maxf(2.,absf(vel.y))
			return true
		if alt<=1.55 and z>=-.19 and z<=1.03 and x<=1.82:
			var normal=Vector2.ZERO
			if x>=1.46 and z<=.16:
				normal=(q-Vector2(signf(q.x)*1.65,side*LINE)).normalized()
			elif x>=1.49 and z>=0: normal=Vector2(signf(q.x),0)
			elif z>=.716: normal=Vector2(0,side)
			elif alt>1.31 and z>=-.12: normal=Vector2(0,-side)
			elif z>=0 and old.y*side<LINE and x<1.46 and (not single or last_team>=0):
				pos=q
				award(0 if side<0 else 1)
				return true
			if normal!=Vector2.ZERO:
				if (end-start).dot(normal)>0: normal=-normal
				pos=old+normal*.055
				vel=vel.bounce(normal)*.55
				vz=-absf(vz)*.45
				carrier=-1
				loose=.16
				return true
		old=q
	return false
func merit(i):
	var r=stats[i]
	return r[0]*5+r[1]*3+r[2]*2+r[3]
func award(team):
	if winner>=0: return
	if single: team=last_team
	goals[team]+=1
	if last_touch>=0 and last_touch%2==team:
		stats[last_touch][0]+=1
		if assist>=0 and assist_time>0 and assist%2==team: stats[assist][1]+=1
	event("goal",team)
	freeze=5.
	if goals[team]>=goal_limit:
		winner=team
		freeze=11.
		mvp=team
		for i in roster():
			if merit(i)>merit(mvp): mvp=i
		hockey_finished.emit(winner)


var locker
var name_box
var kit_buttons=[]
var speech=true
var commentator
var talk_delay=0.
var stamina_fill
var charge_text
var sheet
var cells=[]
var table=[]
var replay=[]
var replay_timer=0.
var last_event=0
var was_frozen=false
var was_ko=false
var previous_fight=false
var helmets=[]
var detached=[]

var film_clock=0.
var talk_btn
var session_cfg
func build_plus():
	net_info=label(hud,"",1060,14,215,32,15,WHITE,true)
	net_info.add_theme_constant_override("outline_size",6)
	net_info.add_theme_color_override("font_outline_color",Color("091425"))
	if session_cfg.load("user://player.cfg")==OK:
		my_kit=clean_kit(session_cfg.get_value("player","kit",my_kit),0)
		speech=session_cfg.get_value("player","voice",true)
	button("Экипировка",568,24,201,open_locker,true)
	talk_btn=button("Комментатор",781,24,257,voice_toggle)
	update_button=button("Обновить",1050,24,185,update_game)
	label(menu,"v%d.%d.%d"%[BUILD/10000,(BUILD/100)%100,BUILD%100],1050,73,185,25,15,WHITE,true)
	talk_btn.text="Комментатор  "+("Вкл" if speech else "Выкл")
	ui.add_child(locker)
	panel(locker,0,0,498,720,"091425fc")
	label(locker,"РАЗДЕВАЛКА",43,17,430,72,41)
	label(locker,"Фамилия на форме",46,91,400,29,17,LIME)
	locker.add_child(name_box)
	name_box.position=Vector2(46,125)
	name_box.size=Vector2(402,43)
	name_box.max_length=12
	name_box.text=my_kit[0]
	name_box.text_changed.connect(rename_player)
	for i in range(1,8):
		var y=181+58*(i-1)
		var less=button("−",46,y,47,cycle.bind(i,-1))
		less.reparent(locker,false)
		var more=button("+",401,y,47,cycle.bind(i,1))
		more.reparent(locker,false)
		kit_buttons.append(label(locker,"",98,y,298,48,17,WHITE,true))
	var done=button("Сохранить",46,638,402,close_locker,true)
	done.reparent(locker,false)
	label(locker,"Характеристики игры не меняются",46,588,415,37,15,"9bb3d1")
	panel(locker,750,653,340,36,"091425dc")
	label(locker,"Вращай игрока мышью",750,653,340,36,19,WHITE,true)
	locker.hide()
	panel(hud,21,635,237,13,"091425cc")
	stamina_fill=panel(hud,24,638,231,7,LIME)
	charge_text=label(hud,"",458,589,364,39,19,WHITE,true)
	charge_text.add_theme_constant_override("outline_size",7)
	charge_text.add_theme_color_override("font_outline_color",Color("091425"))
	sheet=panel(hud,258,196,764,409,"071222f6")
	for i in 9:
		table.append(label(sheet,"",27,11+i*43,710,42,19,LIME if i==0 else WHITE))
		var row=[]
		for col in 5: row.append(label(sheet,"",243+col*99,11+i*43,99,42,18,WHITE,true))
		cells.append(row)
	sheet.hide()
	commentator=AudioStreamPlayer.new()
	add_child(commentator)
	commentator.volume_db=-3
	for j in 7:
		var flying=RigidBody3D.new()
		flying.freeze=true
		flying.collision_layer=0
		flying.collision_mask=1
		var shape=CollisionShape3D.new()
		shape.shape=SphereShape3D.new()
		shape.shape.radius=.21
		flying.add_child(shape)
		add_child(flying)
		var cap=models[j].get_node("Head/Shell").duplicate()
		flying.add_child(cap)
		cap.position.y=-.115
		flying.hide()
		helmets.append(flying)
		detached.append(false)
	var ground=StaticBody3D.new()
	add_child(ground)
	var plane=CollisionShape3D.new()
	plane.shape=WorldBoundaryShape3D.new()
	ground.add_child(plane)
func save_config():
	session_cfg.set_value("player","kit",my_kit)
	session_cfg.set_value("player","voice",speech)
	session_cfg.save("user://player.cfg")
func voice_toggle():
	speech=not speech
	if not speech: commentator.stop()
	talk_btn.text="Комментатор  "+("Вкл" if speech else "Выкл")
	save_config()
func open_locker():
	if mode!="menu": return
	menu.hide()
	locker.show()
	models[0].position=Vector3(3.21,0,1.92)
	models[0].rotation.y=0.
	for j in range(1,7): models[j].hide()
	preview_kit()
func close_locker():
	save_config()
	locker.hide()
	leave()
func rename_player(t):
	my_kit[0]=t
	my_kit=clean_kit(my_kit,0)
	preview_kit()
func cycle(i,step):
	var sizes=[0,99,7,8,5,3,3,3]
	var start=1 if i==1 else (165 if i==3 else 0)
	my_kit[i]=start+posmod(my_kit[i]-start+step*(5 if i==3 else 1),sizes[i]*(5 if i==3 else 1))
	models[0].rotation.y=0 if i==1 else PI+.33
	preview_kit()
func preview_kit():
	arena.dress(models[0],my_kit,PALETTE)
	var k=my_kit
	var names=["Номер     %02d"%k[1],"Клюшка    "+["Графит","Красная","Синяя","Лайм","Оранжевая","Белая","Фиолетовая"][k[2]],"Рост    %d см"%k[3],"Телосложение    "+["XS","S","M","L","XL"][k[4]],"Шлем    "+["Классика","Козырёк","Спринт"][k[5]],"Краги    "+["Классика","Защита","Лёгкие"][k[6]],"Коньки    "+["Стандарт","Высокие","Скорость"][k[7]]]
	for i in 7: kit_buttons[i].text=names[i]
	kit_buttons[1].add_theme_color_override("font_color",Color(PALETTE[k[2]] if k[2]!=0 else "97acbf"))
func stop_plus():
	commentator.stop()
	arena.shard_event(Vector2.ZERO,false)
	arena.update_screen([0,0],0)
	for j in 7:
		helmets[j].freeze=true
		helmets[j].hide()
		detached[j]=false
	season()
	for j in 7: kits[j]=bot_kit(j)
	alt=0
	broken_time=0
	evt=[0,"",0]
func reset_view():
	replay.clear()
	replay_timer=0
	was_frozen=false
	last_event=0
	talk_delay=0
	previous_fight=false
	was_ko=false
	stick.get_child(0).material_override=arena.mat(PALETTE[my_kit[2]])
	stick.get_child(1).material_override=arena.mat(PALETTE[my_kit[2]])
	stick.get_child(3).material_override=arena.mat([arena.DARK,WHITE,"c33837"][my_kit[6]])
	stick.get_child(3).scale=Vector3(.235,.228,.32)*[1.,1.16,.92][my_kit[6]]
	for f in fists:
		f.scale=Vector3.ONE*[1.,1.16,.92][my_kit[6]]
		f.get_child(0).material_override=stick.get_child(3).material_override
	for i in [0,3]: goal_cam.get_child(i).material_override=stick.get_child(0).material_override
	say("start")
func say(kind,idx=-1,priority=false):
	if not speech or DisplayServer.get_name()=="headless" or (talk_delay>0 and not priority): return
	var counts={"goal":4,"save":4,"attack":3,"check":3,"start":2,"win":2,"tie":2,"lead":2,"ko":1,"glass":1,"slap":2,"fight":2}
	if not counts.has(kind): return
	if idx<0: idx=randi()%counts[kind]
	commentator.stream=load("res://voice/%s%d.wav"%[kind,idx])
	commentator.play()
	talk_delay=commentator.stream.get_length()+1.35
func update_stats():
	table[0].text="ДО %d    •    ИГРОК"%goal_limit
	for col in 5: cells[0][col].text=["ГОЛЫ","ПАСЫ","СЕЙВЫ","ХИТЫ","MVP"][col]
	for i in 7:
		table[i+1].text=""
		for cell in cells[i+1]: cell.text=""
		if i>=roster(): continue
		var r=stats[i]
		var color=Color(LIME if i==mvp else ("91c8ff" if i%2==0 else "ff8995"))
		table[i+1].text="%02d   %s"%[kits[i][1],kits[i][0]]
		table[i+1].add_theme_font_size_override("font_size",15 if kits[i][0].length()>8 else 18)
		table[i+1].add_theme_color_override("font_color",color)
		for col in 5:
			var cell=cells[i+1][col]
			cell.text=str(r[col] if col<4 else merit(i))
			cell.add_theme_color_override("font_color",color)
	table[8].text="MVP    %s    •    %d очков"%[kits[mvp][0],merit(mvp)] if mvp>=0 else "Гол  +5      Передача  +3      Сейв  +2      Силовой  +1"
func show_plus(dt):
	var me=people[local]
	talk_delay-=dt
	arena.update_screen(goals,clock_time,goal_limit)
	arena.shard_event(broken,broken_time>0)
	stamina_fill.size.x=me[5]*2.31
	stamina_fill.color=Color(LIME if me[5]>=30 else "ff653a")
	charge_text.text=("ЩЕЛЧОК" if charge>=.765 and me[5]>=18 else "КИСТЕВОЙ")+("   ↑" if pitch>-.21 else "   →") if charge>0 else ""
	stick.position+=Vector3(cos(angle),0,-sin(angle))*me[9]
	stick.rotation.x=charge*.32
	if evt[0]!=last_event:
		last_event=evt[0]
		var j=evt[2]
		match evt[1]:
			"goal":
				if winner>=0: say("win",winner,true)
				elif goals[0]==goals[1]: say("tie",-1,true)
				elif goals[j]-goals[1-j]==1: say("lead",j,true)
				else: say("goal",-1,true)
			"glass":
				say("glass",0,true)
				if DisplayServer.get_name()!="headless": sounds.crack.play()
			"check":
				say("check",0 if randf()<.5 else 2)
				if DisplayServer.get_name()!="headless": sounds.board.play()
			_: say(evt[1])
	if fight.left>0 and not previous_fight: say("fight",-1,true)
	if fight.ko>=0 and not was_ko: say("ko",0,true)
	previous_fight=fight.left>0
	was_ko=fight.ko>=0
	if carrier>=0 and not keeper(carrier) and absf(pos.y)>11 and absf(pos.x)<5 and talk_delay< -4: say("attack")
	if freeze<=0:
		if was_frozen: replay.clear()
		film_clock-=dt
		if film_clock<=0:
			film_clock=1./35
			replay.append([clock_time,people.duplicate(true),pos,alt])
			if replay.size()>106: replay.pop_front()
	elif not was_frozen:
		replay_timer=0.
		replay.append([clock_time,people.duplicate(true),pos,alt])
	was_frozen=freeze>0
	var frame=people
	var viewing=false
	if freeze>0:
		replay_timer+=dt
		viewing=replay_timer>.65 and replay_timer<4.96 and replay.size()>3
	if viewing:
		var play_t=lerpf(replay.front()[0],replay.back()[0],clampf((replay_timer-.65)/4.1,0.,1.))
		var i=1
		while i<replay.size()-1 and replay[i][0]<play_t: i+=1
		var a=replay[i-1]
		var b=replay[i]
		var mix=clampf((play_t-a[0])/maxf(.001,b[0]-a[0]),0,1)
		frame=a[1].duplicate(true)
		for j in roster():
			frame[j][0]=frame[j][0].lerp(b[1][j][0],mix)
			frame[j][2]=lerp_angle(frame[j][2],b[1][j][2],mix)
		var spot=a[2].lerp(b[2],mix)
		puck.position=Vector3(spot.x,lerpf(a[3],b[3],mix),spot.y)
		cam.position=Vector3(8.35,5.35,clampf(spot.y*.5+signf(pos.y)*4.3,-17,17))
		cam.look_at(puck.position.lerp(Vector3(0,.35,signf(pos.y)*LINE),.24))
		stick.hide()
		goal_cam.hide()
		models[local].show()
		banner.text=""
		fight_msg.text="▶   ПОВТОР ГОЛА     /     0,7×"
		for r in refs: r.hide()
	elif freeze>0 and winner>=0:
		banner.text="ПОБЕДА   •   "+("СИНИЕ" if winner==0 else "КРАСНЫЕ")
		fight_msg.text=("Новый матч через %d с" if mode=="solo" else "Возврат в комнату через %d с")%ceili(freeze)
	if me[13]>0: cam.rotation.z=-.12*sin(PI*me[13]/fight.CHECK_DURATION)
	if me[7]>0 and not viewing:
		var fall=minf(1,me[7]*3)
		cam.position.y-=fall*.74
		cam.rotation.z=-fall*.76
		stick.hide()
		goal_cam.hide()
	elif not viewing:
		cam.position.y+=(my_kit[3]-180)*.008
	for j in roster():
		var n=models[j]
		var p=frame[j]
		arena.dress(n,kits[j],PALETTE)
		if viewing:
			n.position=Vector3(p[0].x,0,p[0].y)
			n.rotation=Vector3(0,p[2],0)
		arena.play_pose(n,p,clock_time+j,keeper(j),fight.box[j][0])
		var cap=helmets[j]
		if p[10]>0 and not detached[j] and not viewing:
			detached[j]=true
			cap.freeze=false
			cap.position=n.position+Vector3(0,1.93,0)
			cap.rotation=n.rotation
			cap.linear_velocity=Vector3(p[1].x*.22,3.8,p[1].y*.22)
			cap.angular_velocity=Vector3(5,2,-4)
			for k in 3: cap.get_child(1).get_child(k).material_override=n.get_node("Head/Shell").get_child(k).material_override
		if p[10]<=0: cap.freeze=true; detached[j]=false
		cap.visible=detached[j] and not viewing
	sheet.visible=Input.is_physical_key_pressed(KEY_TAB) or (winner>=0 and replay_timer>4.96)
	if sheet.visible: update_stats()




func demo5(arg):
	if arg=="tests5": tests5(); return
	if arg=="style":
		open_locker()
		my_kit=["СНЕГ",77,3,190,3,1,1,1]
		name_box.text=my_kit[0]
		preview_kit()
		return
	if arg=="gear":
		my_kit=["СНЕГ",77,3,190,3,1,1,1]
		preview_kit()
		return
	start("solo")
	if arg=="review" or arg=="finish":
		for k in 100:
			clock_time=k*.03
			pos=Vector2(4.-k*.04,-6.-k*.107)
			replay.append([clock_time,people.duplicate(true),pos,.57*sin(PI*k/99)])
		last_touch=0
		if arg=="finish": goals[0]=4; replay_timer=6.; was_frozen=true
		award(0)
	if arg=="impact":
		people[0][0]=Vector2(7,4)
		angle=-PI/2
		people[1][0]=Vector2(10.55,4)
		people[1][7]=1.25
		people[1][10]=5.
		fight.box[0][6]=1
		fight.box[0][8]=5.
		broken=Vector2(10.56,4)
		broken_time=8.
		event("glass",1)
		set_physics_process(false)
	if arg=="air":
		people[0][0]=Vector2(0,0)
		carrier=0
		pos=Vector2(0,-1.86)
		charge=.94
		pitch=.022
		set_physics_process(false)
	if arg=="ice":
		people[0][0]=Vector2(3,-19.)
		angle=PI-.8
		pitch=-.15
		set_physics_process(false)
func fail_test(reason):
	push_error("FAIL "+reason)
	get_tree().quit(1)

func check_reception():
	# Feed the same controls a remote player would send into a dedicated room.
	var room=get_script().new()
	room.mode="host"
	room.remote_room=true
	room.slots[42]=0
	var ok=room.run_reception_cases()
	room.free()
	return ok

func run_reception_cases():
	for flags in 4:
		for speed in [2.,11.,31.]:
			reset()
			people[1][0]=Vector2(7,-9)
			people[0][0]=Vector2.ZERO
			pos=Vector2(.31,-2.46)
			vel=Vector2(0,speed)
			loose=.21
			shooter=1
			accept_input(42,Vector2.ZERO,0.,0.,float(flags),0.,0.,0.)
			if controls[42][3]!=float(flags&1) or controls[42][7]!=bool(flags&RECEIVE_FLAG): return false
			for i in 28:
				simulate(1./60)
				if carrier>=0 or vel.y<0: break
			if flags&RECEIVE_FLAG:
				if carrier!=0 or alt!=0 or vz!=0: return false
				simulate(1./60)
				if carrier!=0 or pos.distance_to(Vector2(.18,-1.86))>.01: return false
				accept_input(42,Vector2.ZERO,0.,0.,0.,PASS_POWER,0.,0.)
				simulate(1./60)
				if carrier!=-1 or vel.y> -10.: return false
			elif carrier!=-1 or vel.y>=0: return false
	for flags in [0,2]:
		reset()
		people[1][0]=Vector2(7,-9)
		people[0][0]=Vector2.ZERO
		pos=Vector2(0,-.66)
		vel=Vector2(0,20)
		alt=.7
		accept_input(42,Vector2.ZERO,0.,0.,float(flags),0.,0.,0.)
		simulate(1./60)
		if flags==2 and carrier!=0: return false
		if flags==0 and (carrier!=-1 or vel.y>=0): return false
	reset()
	people[1][0]=Vector2(7,-9)
	people[0][0]=Vector2.ZERO
	pos=Vector2(0,-1.4)
	accept_input(42,Vector2.ZERO,0.,0.,0.,0.,0.,0.)
	simulate(1./60)
	return carrier==0

func check_contacts():
	reset()
	var p=people[0]
	p[0]=Vector2.ZERO
	p[1]=Vector2(0,-3.3)
	fight.act(self,0,0)
	if fight.queued[0]<=0 or p[5]!=100: return false
	p[1]=Vector2(0,-3.6)
	fight.try_check(self,0,1./60)
	if p[13]<=0 or p[5]!=70 or fight.queued[0]!=0: return false
	people[1][0]=Vector2(.5,-.9)
	people[1][8]=1.
	people[3][0]=Vector2(-1.25,-1.05)
	carrier=3
	fight.impact(self,0)
	if people[1][7]>0 or people[3][7]<=0 or carrier!=-1 or stats[0][3]!=1: return false
	fight.impact(self,0)
	if stats[0][3]!=1: return false
	reset()
	people[0][0]=Vector2.ZERO
	people[0][1]=Vector2(0,-6)
	people[1][0]=Vector2(0,1)
	people[2][0]=Vector2(0,-1)
	people[5][0]=Vector2(0,-1.2)
	fight.act(self,0,0)
	fight.impact(self,0)
	if people[0][13]<=0 or stats[0][3]!=1: return false
	reset()
	fight.act(self,0,0)
	for i in 12:
		if fight.queued[0]>0: fight.try_check(self,0,1./60)
	return fight.queued[0]==0 and people[0][5]==100

func tests5():
	start("solo")
	if not check_reception():
		fail_test("receive, rebound, pass or stationary pickup")
		return
	print("PASS receive, rebound, brake, body contact, pass and stationary pickup")
	if not check_contacts():
		fail_test("check buffer, protected target, direction or possession")
		return
	print("PASS check buffer, protected target, puck loss, single hit, team and goalie exclusions")
	season()
	for side in [-1,1]:
		for rule in [false,true]:
			single=rule
			for i in 5:
				reset()
				last_team=0
				goals=[0,0]
				var a=[Vector2(0,16.3),Vector2(2,17),Vector2(-2,17),Vector2(0,18),Vector2(0,16.3)][i]
				var b=[Vector2(0,16.94),Vector2(1.2,17),Vector2(-1.2,17),Vector2(0,17),Vector2(0,16.94)][i]
				a.y*=side
				b.y*=side
				alt=2. if i==4 else 0.
				vel=(b-a)*40
				var stopped=goal_frame(a,b)
				var valid=not rule or side<0
				if not (stopped==(valid and i!=4)):
					fail_test("stopped==(valid and i!=4)")
					return
				if not (goals[0]+goals[1]==int(valid and i==0)):
					fail_test("goals[0]+goals[1]==int(valid and i==0)")
					return
	single=false
	reset()
	people[0][0]=Vector2(0,1.3)
	people[0][1]=Vector2(0,-10)
	people[1][0]=Vector2.ZERO
	fight.act(self,0,0)
	fight.impact(self,0)
	if not (people[1][7]>0 and fight.box[1][8]==5 and fight.left==0):
		fail_test("people[1][7]>0 and fight.box[1][8]==5 and fight.left==0")
		return
	fight.act(self,1,0)
	if not (fight.left==20):
		fail_test("fight.left==20")
		return
	for i in 10:
		fight.act(self,0,1)
		fight.update(self,.46)
	if not (fight.ko==1):
		fail_test("fight.ko==1")
		return
	fight.update(self,3)
	if not (fight.left==0 and fight.cooldown==60):
		fail_test("fight.left==0 and fight.cooldown==60")
		return
	people[1][0]=Vector2(10.7,2)
	people[1][1]=Vector2(10,0)
	people[1][7]=1.
	people[1][14]=11.
	constrain(1)
	if not (broken_time==9.):
		fail_test("broken_time==9.")
		return
	reset()
	controls[1]=[Vector2.ZERO,0.,0.,0.,31.,.0,0.]
	carrier=0
	pos=Vector2(0,1.14)
	simulate(1./60)
	if not (alt>0 and vel.length()>29 and people[0][5]<100):
		fail_test("alt>0 and vel.length()>29 and people[0][5]<100")
		return
	goals=[4,0]
	award(0)
	if not (winner==0 and mvp>=0):
		fail_test("winner==0 and mvp>=0")
		return
	print("PASS 20 goal paths, check, reply, KO, cooldown, glass, lifted slap, MVP")
	get_tree().quit()







var seen_gloves={}
var gaps=[]
var last_net=0

var net_info
var ping_ms=0.
var big_step=0.
var last_input=[]
var last_sent=-10
var predicted_pos=Vector2.ZERO
var predicted_vel=Vector2.ZERO
var displayed_pos=Vector2.ZERO
var rival_pos=[]
var rival_yaw=[]
var arrived_at=0

func reset_motion():
	view_lifts=Vector2.ZERO
	last_input=[]
	last_sent=-10
	rival_pos.clear()
	rival_yaw.clear()
	gaps.clear()
	last_net=0
	big_step=0.
	ping_ms=0.

func snapshot_arrived():
	arrived_at=Time.get_ticks_msec()
	ping_ms=multiplayer.multiplayer_peer.get_peer(1).get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME)
	var me=people[local]
	var target=me[0]+me[1]*clampf(ping_ms*.0005,0,.09)
	if rival_pos.is_empty() or freeze>0 or predicted_pos.distance_squared_to(target)>4.:
		view_lifts=Goalie.lifts(me)
		predicted_pos=me[0]
		displayed_pos=me[0]
		predicted_vel=me[1]
		rival_pos.clear()
		rival_yaw.clear()
		for b in people:
			rival_pos.append(b[0])
			rival_yaw.append(b[2])
	else:
		predicted_pos=predicted_pos.lerp(target,.42)
		predicted_vel=predicted_vel.lerp(me[1],.5)

func predict_input(c,dt):
	if rival_pos.is_empty() or freeze>0 or Time.get_ticks_msec()-arrived_at>150: return
	var b=people[local].duplicate()
	if keeper(local) and b.size()>15: b[15]=view_lifts
	b[1]=predicted_vel
	skate(local,b,c,dt)
	view_lifts=Goalie.lifts(b)
	predicted_vel=b[1]
	predicted_pos+=predicted_vel*dt

func visual_origin(dt):
	var prior=displayed_pos
	displayed_pos=displayed_pos.lerp(predicted_pos,1.-exp(-45.*dt))
	if test=="bench": big_step=maxf(big_step,prior.distance_to(displayed_pos))
	return Vector3(displayed_pos.x,0,displayed_pos.y)

func visual_puck(base):
	var point=pos
	if freeze<=0 and fight.left<=0:
		if carrier==local: point+=Vector2(base.x,base.z)-people[local][0]
		else: point+=vel*snapshot_age()
	return Vector3(point.x,alt,point.y)

func snapshot_age():
	return minf(.065,(Time.get_ticks_msec()-arrived_at)*.001)

func smooth_rival(j):
	var b=people[j]
	var target=b[0] if freeze>0 else b[0]+b[1]*snapshot_age()
	var weight=1. if rival_pos[j].distance_squared_to(target)>4. else 1.-exp(-40.*get_process_delta_time())
	rival_pos[j]=rival_pos[j].lerp(target,weight)
	rival_yaw[j]=lerp_angle(rival_yaw[j],b[2],weight)
	models[j].position=Vector3(rival_pos[j].x,0,rival_pos[j].y)
	models[j].rotation.y=rival_yaw[j]


const BUILD=506
var update_url=""
var update_button
var checking_update=false
var restart_ready=false

func fetch_update(path,limit):
	var http=HTTPRequest.new()
	add_child(http)
	http.timeout=15
	http.max_redirects=0
	http.body_size_limit=limit
	var body=PackedByteArray()
	if http.request(update_url+path)==OK:
		var result=await http.request_completed
		if result[0]==HTTPRequest.RESULT_SUCCESS and result[1]==200: body=result[3]
	http.queue_free()
	return body

func update_game():
	if mode!="menu" or checking_update: return
	if restart_ready:
		OS.set_restart_on_exit(true)
		get_tree().quit()
		return
	checking_update=true
	update_button.disabled=true
	update_button.text="Проверяю…"
	var message=await download_patch()
	status.text=message
	update_button.text="Перезапустить" if restart_ready else "Обновить"
	update_button.disabled=false
	checking_update=false
	if test=="updatecheck":
		print("UPDATE ",message)
		get_tree().quit(0 if restart_ready else 1)

func download_patch():
	if not update_url.begins_with("https://"): return "Сервер обновлений не настроен в этой сборке."
	var raw=await fetch_update("latest.txt",256)
	var info=raw.get_string_from_ascii().strip_edges().split(" ")
	if info.size()!=2 or not info[0].is_valid_int() or info[1].length()!=64:
		return "Не удалось проверить версию. Проверь подключение."
	var number=int(info[0])
	if number<=BUILD and test!="updatecheck": return "Установлена последняя версия."
	update_button.text="Загрузка…"
	var data=await fetch_update(str(number)+".pck",4194304)
	if data.size()<112 or data.slice(0,4).get_string_from_ascii()!="GDPC":
		return "Не удалось загрузить обновление. Попробуй ещё раз."
	var hash_ctx=HashingContext.new()
	hash_ctx.start(HashingContext.HASH_SHA256)
	hash_ctx.update(data)
	if hash_ctx.finish().hex_encode()!=info[1]: return "Файл повреждён. Повтори загрузку."
	var folder=PatchLoader.PATCH_DIR
	if test=="updatecheck": folder="user://updatecheck"
	if DirAccess.make_dir_recursive_absolute(folder)!=OK: return "Папка обновлений недоступна."
	var path=folder.path_join(str(number)+"."+info[1]+".pck")
	var temp=path+".tmp"
	var file=FileAccess.open(temp,FileAccess.WRITE)
	if not file: return "Не удалось сохранить обновление."
	file.store_buffer(data)
	file.close()
	if FileAccess.get_sha256(temp)!=info[1] or DirAccess.rename_absolute(temp,path)!=OK:
		return "Не удалось установить обновление. Проверь место на диске."
	restart_ready=true
	return "Обновление готово. Перезапусти игру."

var waiting=false
var goal_limit=5
var owner_id=0
var lobby_slots=[]
var menu_limit
var lobby
var lobby_title
var lobby_info
var lobby_names
var lobby_hint
var lobby_start
var lobby_limit
var lobby_target
var editing_room=false
var test_started=false

func goal_selector(parent,x,y):
	var field=SpinBox.new()
	parent.add_child(field)
	field.min_value=1
	field.max_value=99
	field.value=5
	field.step=1
	field.position=Vector2(x,y)
	field.size=Vector2(99,48)
	field.get_line_edit().add_theme_font_override("font",font)
	field.get_line_edit().add_theme_font_size_override("font_size",21)
	field.alignment=HORIZONTAL_ALIGNMENT_CENTER
	return field

func build_lobby():
	lobby=Control.new()
	ui.add_child(lobby)
	panel(lobby,0,0,1280,720,"061321b8")
	panel(lobby,327,76,626,568,"091425fc")
	panel(lobby,327,76,626,5,LIME)
	lobby_title=label(lobby,"",348,99,584,57,35,LIME,true)
	lobby_info=label(lobby,"",348,158,584,35,17,WHITE,true)
	panel(lobby,371,207,538,174,"12253b")
	lobby_names=label(lobby,"",394,209,498,170,16)
	label(lobby,"Голов для победы",387,399,305,48,21)
	lobby_limit=goal_selector(lobby,789,399)
	lobby_limit.value_changed.connect(change_target)
	lobby_target=label(lobby,"",789,399,99,48,25,LIME,true)
	lobby_hint=label(lobby,"",342,462,596,36,16,"a2bedc",true)
	lobby_start=button("Начать игру",374,516,532,start_room,true,lobby)
	button("Выйти из комнаты",374,578,532,func(): leave(),false,lobby)
	lobby.hide()

func show_lobby():
	menu.hide()
	hud.hide()
	stick.hide()
	goal_cam.hide()
	for snd in sounds.values(): snd.stop()
	commentator.stop()
	lobby.show()
	editing_room=false
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	refresh()
	refresh_lobby()

func refresh_lobby():
	var mine=owner_id==multiplayer.get_unique_id()
	var occupied=slots.values() if mode=="host" else lobby_slots
	lobby_title.text="КОД   "+code if code!="" else "ЛОКАЛЬНАЯ ИГРА"
	lobby_info.text="%d × %d     /     %s     /     Игроков %d из %d"%[count/2,count/2,"Одни ворота" if single else "Двое ворот",occupied.size(),roster()]
	var lines=PackedStringArray()
	for i in roster():
		if i not in occupied: continue
		var team="Общий" if single and keeper(i) else ("Синие" if i%2==0 else "Красные")
		var role="вратарь" if keeper(i) else "полевой"
		lines.append("%s   ·   %s     /     %s%s"%[team,role,kits[i][0],"  (ты)" if i==local else ""])
	lobby_names.text="\n".join(lines)
	lobby_start.visible=mine
	lobby_limit.visible=mine
	lobby_target.visible=not mine
	lobby_target.text=str(goal_limit)
	if mine and not editing_room: lobby_limit.value=goal_limit
	editing_room=mine
	lobby_hint.text="Свободные места займут боты" if mine else "Ждём, пока ведущий начнёт игру"

func change_target(value):
	if not waiting or not editing_room: return
	if mode=="host": goal_limit=int(value)
	elif mode=="client": write_room_settings.rpc_id(1,int(value),false)

func start_room():
	if not waiting or not editing_room: return
	if lobby_limit.get_line_edit().has_focus(): lobby_limit.apply()
	var target=int(lobby_limit.value)
	if mode=="host":
		apply_room_settings(1,target,true)
		activate()
		send_lan_state()
	elif mode=="client":
		write_room_settings.rpc_id(1,target,true)

@rpc("any_peer","call_remote","reliable")
func write_room_settings(target:int,begin:bool):
	var id=multiplayer.get_remote_sender_id()
	if mode!="dedicated" or not membership.has(id): return
	var r=rooms[membership[id]]
	r.apply_room_settings(id,target,begin)

func apply_room_settings(id,target,begin):
	if not waiting or owner_id!=id or not slots.has(id): return
	goal_limit=clampi(target,1,99)
	if begin:
		reset()
		waiting=false
