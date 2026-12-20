extends Node3D
const Goalie=preload("res://games/hockey/goalie.gd")
const W="f5fbff"
const DARK="101d33"
const BLUE="176bf4"
const RED="ed3349"
const LIME="cbff42"
var mats={}
var meshes={}
func mat(c):
	if not mats.has(c):
		var m=StandardMaterial3D.new()
		m.albedo_color=Color(c)
		m.roughness=0.56
		if Color(c).a<1: m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		mats[c]=m
	return mats[c]
func part(n,p,s,c,kind=0):
	var a=MeshInstance3D.new()
	if not meshes.has(kind):
		var geo
		if kind==0: geo=BoxMesh.new()
		elif kind==1:
			geo=SphereMesh.new()
			geo.radial_segments=18
			geo.rings=10
		else:
			geo=CylinderMesh.new()
			geo.height=1
			geo.radial_segments=24
		meshes[kind]=geo
	a.mesh=meshes[kind]
	a.material_override=mat(c)
	n.add_child(a)
	a.position=p
	a.scale=s
	return a
func rod(n,a,b,r,c):
	var o=part(n,(a+b)/2,Vector3(r,r,a.distance_to(b)),c)
	o.look_at(n.to_global(b),Vector3.UP if abs((a-b).normalized().y)<0.99 else Vector3.RIGHT)
	return o
func sign3(n,t,p,size,c,yaw=0.0):
	var l=Label3D.new()
	n.add_child(l)
	l.text=t
	l.position=p
	l.font_size=96
	l.pixel_size=size/96
	l.modulate=Color(c)
	l.outline_size=0
	l.rotation.y=yaw
	return l
func shadow(n,w):
	return part(n,Vector3(0,.009,0),Vector3(w,.005,w*.68),"13254c45",2)
func player(team,num):
	var n=Node3D.new()
	add_child(n)
	var c=BLUE if team==0 else RED
	shadow(n,1.05)
	for i in [-1,1]:
		var leg=group(n,"Leg"+str(i))
		var x=i*.21
		part(leg,Vector3(x,.06,0),Vector3(.028,.095,.34),"90a7bf")
		part(leg,Vector3(x,.16,-.03),Vector3(.18,.16,.38),DARK)
		rod(leg,Vector3(x,.22,.04),Vector3(x,.6,-.105),.19,W)
		part(leg,Vector3(x,.4,-.03),Vector3(.201,.09,.207),c)
		rod(leg,Vector3(x,.57,-.1),Vector3(x*.7,.93,.12),.244,DARK)
		part(n,Vector3(i*.34,1.3,-.08),Vector3(.29,.34,.34),c,1)
	part(n,Vector3(0,.88,.08),Vector3(.6,.32,.41),DARK)
	part(n,Vector3(0,1.2,0),Vector3(.62,.54,.42),c).rotation.x=-.14
	part(n,Vector3(0,1,.04),Vector3(.63,.077,.43),W)
	face(n,num%4)
	var number=sign3(n,str(num),Vector3(0,1.23,.222),.315,W)
	number.name="Number"
	number.rotation.x=-.14
	var nameplate=sign3(n,"FROST",Vector3(0,1.395,.2),.068,W)
	nameplate.name="Nameplate"
	nameplate.rotation.x=-.14
	sign3(n,"F",Vector3(0,1.22,-.23),.34,W,PI)
	equip(n,c)
	goalie_equipment(n,c)
	return n
# One small mesh per goal, hidden together with the unused net in single-net mode.
func crease(goal):
	var surface=SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var center=Vector3(0,.006,.09)
	for k in 64:
		var a=Vector3(cos(PI*k/64.),0,sin(PI*k/64.))
		var b=Vector3(cos(PI*(k+1)/64.),0,sin(PI*(k+1)/64.))
		surface.set_color(Color("89cced"))
		for v in [center,center+a*2.08,center+b*2.08]: surface.add_vertex(v)
		surface.set_color(Color("df5165"))
		for v in [a*2.08,a*2.16,b*2.16,a*2.08,b*2.16,b*2.08]: surface.add_vertex(center+v)
	var mark=MeshInstance3D.new()
	mark.name="Crease"
	surface.generate_normals()
	mark.mesh=surface.commit()
	var paint=StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo=true
	paint.cull_mode=BaseMaterial3D.CULL_DISABLED
	paint.roughness=.38
	mark.material_override=paint
	mark.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	goal.add_child(mark)

func ice():
	var im=Image.create(1100,2000,false,Image.FORMAT_RGBA8)
	im.fill(Color("daf0ff"))
	var red=Color("df5165")
	var blue=Color("3677db")
	for z in [670,1330]: im.fill_rect(Rect2i(0,z,1100,12),blue)
	for z in [168,1000,1832]: im.fill_rect(Rect2i(0,z-4,1100,8),red)
	for p in [Vector2i(550,1000),Vector2i(277,350),Vector2i(823,350),Vector2i(277,1650),Vector2i(823,1650)]:
		var col=blue if p.y==1000 else red
		im.fill_rect(Rect2i(p.x-9,p.y-9,18,18),col)
		for j in 1200:
			var q=p+Vector2i(Vector2.from_angle(j*TAU/1200)*168)
			im.fill_rect(Rect2i(q.x,q.y,5,5),col)
	im.generate_mipmaps()
	var floor_mesh=MeshInstance3D.new()
	floor_mesh.mesh=PlaneMesh.new()
	floor_mesh.mesh.size=Vector2(22,40)
	var m=StandardMaterial3D.new()
	m.albedo_texture=ImageTexture.create_from_image(im)
	m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.roughness=.38
	floor_mesh.material_override=m
	add_child(floor_mesh)
func _ready():
	var env=WorldEnvironment.new()
	env.environment=Environment.new()
	env.environment.background_mode=Environment.BG_COLOR
	env.environment.background_color=Color("101c33")
	env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color=Color("e2eeff")
	env.environment.ambient_light_energy=.89
	add_child(env)
	var sun=DirectionalLight3D.new()
	add_child(sun)
	sun.rotation_degrees=Vector3(-62,32,0)
	sun.light_energy=.58
	sun.shadow_enabled=true
	sun.directional_shadow_max_distance=36
	ice()
	jumbotron()
	for i in [-1,1]:
		var goal=Node3D.new()
		add_child(goal)
		if i==1: goal.name='South'
		goal.position.z=i*16.65
		if i==1: goal.rotation.y=PI
		crease(goal)
		for x in [-1.65,1.65]:
			part(goal,Vector3(x,.75,0),Vector3(.095,1.5,.095),RED,2)
			for y in [.06,1.48]: part(goal,Vector3(x,y,-.44),Vector3(.07,.07,.9),RED)
		part(goal,Vector3(0,1.48,0),Vector3(3.4,.09,.09),RED)
		for x in [-1.65,1.65]:
			for k in 14: part(goal,Vector3(x,k*.11,-.44),Vector3(.019,.017,.89),"627993")
			for k in 9: part(goal,Vector3(x,.75,-k*.11),Vector3(.018,1.48,.018),"627993")
		for k in 9: part(goal,Vector3(0,1.46,-k*.11),Vector3(3.32,.018,.017),"627993")
		for k in 31: part(goal,Vector3(k*.11-1.65,1.46,-.44),Vector3(.018,.017,.89),"627993")
		for k in 31: part(goal,Vector3(k*.11-1.65,.75,-.87),Vector3(.018,1.48,.018),"728799")
		for k in 14: part(goal,Vector3(0,k*.11,-.87),Vector3(3.33,.017,.017),"728799")
		for side in [true,false]:
			var n=Node3D.new()
			add_child(n)
			n.position=Vector3(11*i,0,0) if side else Vector3(0,0,i*20)
			n.rotation.y=-i*PI/2 if side else (PI if i==1 else 0.0)
			var w=40 if side else 22
			part(n,Vector3(0,.56,-.1),Vector3(w,1.12,.2),W)
			part(n,Vector3(0,.09,.005),Vector3(w,.18,.04),"ffb628")
			part(n,Vector3(0,1.15,0),Vector3(w,.08,.15),RED)
			for u in range(-w/2,w/2,2): glass.append(part(n,Vector3(u+1,2.1,-.05),Vector3(1.99,1.86,.04),"76cfff24"))
			for k in range(-w/2,w/2+1,2): part(n,Vector3(k,2.1,0),Vector3(.045,1.89,.045),"688597")
			for k in range(-w/2+2,w/2,4): sign3(n,["FROSTLINE","▲  NORTH","ICE  /  06"][abs(k)%3],Vector3(k,.64,.035),.39,DARK)
			stands(n,w,side)
			for k in 8:
				part(n,Vector3(0,.78+k*.54,-2-k*.86),Vector3(w+16,.55,.88),"223955" if k%2 else "182940")
			part(n,Vector3(0,5.4,-8),Vector3(w+16,1.1,.2),BLUE if i==1 else RED)
			for k in range(-18,20,6): sign3(n,"◆  FROSTLINE",Vector3(k,5.4,-7.87),.54,W)
			part(n,Vector3(0,6.1,-8),Vector3(w+16,.09,.2),W)
			part(n,Vector3(0,9,-9),Vector3(w+20,7,.2),"14243c")
			for k in range(-20,21,4): part(n,Vector3(k,9,-8.8),Vector3(.18,5.7,.3),"34496b")
	for j in range(-24,25,4):
		part(self,Vector3(0,11,j),Vector3(42,.38,.35),"30425e")
		for x in [-12,-6,0,6,12]: part(self,Vector3(x,10.76,j),Vector3(4.5,.12,.43),W)
	part(self,Vector3(0,12,0),Vector3(44,.2,60),"081326")



func stands(n,w,side):
	var rng=RandomNumberGenerator.new()
	rng.seed=w+int(n.rotation.y*31)
	var mm=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.use_colors=true
	var geo=BoxMesh.new()
	var m=StandardMaterial3D.new()
	m.vertex_color_use_as_albedo=true
	geo.material=m
	mm.mesh=geo
	var palette=["20395c","245083","345a86","1b3556","3971a0","1a2a4b","122442","386298"]
	var items=[]
	for row in 7:
		var lim=w/2+row if side else w/2
		for col in range(-lim*2,lim*2):
			if abs(col)%18<2: continue
			var x=col*.5
			var y=1.28+row*.54
			var z=-2.24-row*.86
			var c=palette[rng.randi()%8]
			items.append([Vector3(x,y,z),Vector3(.416,.54,.16),c])
			if rng.randf()<.58:
				items.append([Vector3(x,y+.13,z+.17),Vector3(.39,.5,.31),["19334e","3d5473","852f46","285c9e","99abbe","22416a"][rng.randi()%6]])
				items.append([Vector3(x,y+.475,z+.2),Vector3(.236,.232,.235),"172842"])
	mm.instance_count=items.size()
	for j in items.size():
		var a=items[j]
		mm.set_instance_transform(j,Transform3D(Basis.from_scale(a[1]),a[0]))
		mm.set_instance_color(j,Color(a[2]))
	var obj=MultiMeshInstance3D.new()
	obj.multimesh=mm
	n.add_child(obj)



var portraits=[]
var use_atlas=false

# Public checkouts use five generated face textures with the same skin IDs.
func default_portrait(i):
	var image=Image.create(128,128,false,Image.FORMAT_RGBA8)
	var skin=Color(["efb585","c8865c","f2c59d","a4664b","db986f"][i])
	var hair=Color(["442c21","251d24","bb7940","231921","6d3727"][i])
	image.fill(skin)
	image.fill_rect(Rect2i(0,0,128,35+i*2),hair)
	for x in [48,80]:
		image.fill_rect(Rect2i(x-7,54,14,4),hair)
		image.fill_rect(Rect2i(x-6,61,12,7),Color.WHITE)
		image.fill_rect(Rect2i(x-3,61,6,7),Color("20212c"))
	image.fill_rect(Rect2i(61,74,7,9),skin.darkened(.16))
	image.fill_rect(Rect2i(53,96,23,4),skin.darkened(.43))
	if i%2==1: image.fill_rect(Rect2i(48,88,32,5),hair)
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)

func load_faces():
	use_atlas=ResourceLoader.exists("res://faces.png") and ResourceLoader.exists("res://fifth.png")
	if not use_atlas:
		for i in 5: portraits.append(default_portrait(i))
		return
	var atlas=load("res://faces.png")
	for i in 4:
		var tex=AtlasTexture.new()
		tex.atlas=atlas
		var cell=atlas.get_size()/2
		tex.region=Rect2(Vector2(i%2,i/2)*cell,cell)
		portraits.append(tex)
	portraits.append(load('res://fifth.png'))


var heads={}
func face(n,index):
	if portraits.is_empty(): load_faces()
	var f=n.get_node_or_null("Head")
	if not f:
		f=MeshInstance3D.new()
		f.name="Head"
		n.add_child(f)
		f.position=Vector3(0,1.688,-.113)
		part(f,Vector3(0,.112,.01),Vector3(.379,.279,.427),"382722",1)
		part(f,Vector3(0,-.191,.062),Vector3(.191,.204,.186),"b57356",2)
		var shell=group(f,"Shell")
		part(shell,Vector3(0,.134,.021),Vector3(.459,.306,.512),DARK,1)
		part(shell,Vector3(0,.055,.119),Vector3(.453,.36,.33),DARK,1)
		part(shell,Vector3(0,.12,-.106),Vector3(.435,.097,.32),DARK,1)
		part(shell,Vector3(0,.132,.02),Vector3(.053,.315,.52),W,1)
		for side in [-1,1]:
			part(f,Vector3(side*.177,-.028,.009),Vector3(.065,.119,.068),"c68069",1)
			part(shell,Vector3(.19*side,.039,.018),Vector3(.07,.198,.155),DARK,1)
			rod(shell,Vector3(.193*side,.036,-.05),Vector3(.134*side,-.16,-.062),.022,DARK)
			rod(shell,Vector3(.134*side,-.16,-.062),Vector3(.05*side,-.231,-.101),.019,DARK)
			for k in 3:
				part(shell,Vector3(side*.223,.112,-.055+k*.05),Vector3(.018,.024,.029),"45607a",1)
	if not heads.has(index): heads[index]=sculpt(index)
	f.mesh=heads[index]
func bell(x):
	return exp(-x*x)
func sculpt(id):
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings=52
	var slices=80
	var center=[.504,.5,.518,.501,.514][id]
	var half=[.286,.282,.289,.294,.285][id]
	var cheek=[.174,.187,.17,.18,.171][id]
	var eyes=[.49,.524,.489,.515,.497][id]
	var nose=[.638,.669,.635,.654,.671][id]
	var mouth=[.764,.785,.75,.775,.813][id]
	for row in rings+1:
		var t=.10+.888*row/rings
		var chin=sqrt(maxf(.0001,1.0-pow(clampf((t-.668)/.321,0,1),2)))
		var top=sqrt(maxf(.01,1.0-pow(clampf((.44-t)/.41,0,1),2)))
		var width=cheek*top*chin*(1-.12*smoothstep(.71,.95,t))
		var y=(eyes-t)*.528
		for i in slices+1:
			var theta=TAU*(float(i)/slices-.5)
			var u=sin(theta)
			var c=cos(theta)
			var x=width*u
			var z=.019-(.223 if c>0 else .235)*c*top
			z+=.223*(1.0-chin)*c-.111*(1.0-chin)-.028*smoothstep(.70,.936,t)
			if c>0:
				z-=pow(c,2)*(.032*bell(u/.135)*bell((t-nose+.049)/.09)+.032*bell(u/.2)*bell((t-nose)/.036)+.014*bell((absf(u)-.185)/.094)*bell((t-nose-.012)/.023))
				z+=.016*bell((absf(u)-.43)/.23)*bell((t-eyes)/.047)
				z-=.014*bell((absf(u)-.48)/.25)*bell((t-eyes+.055)/.032)
				z-=.015*bell((absf(u)-.53)/.29)*bell((t-.626)/.073)
				z-=.013*bell(u/.43)*bell((t-mouth)/.034)+.015*bell(u/.55)*bell((t-.879)/.069)
			var uvx=center-u*half*chin*(1-.09*smoothstep(.735,.946,t))
			var v=clampf(t,.2,.947)
			st.set_uv(Vector2(uvx,v) if not use_atlas or id==4 else (Vector2(id%2,id/2)+Vector2(uvx,v))*.5)
			st.set_color(Color(1,1,1,smoothstep(-.05,.48,c)*(1.0-smoothstep(.932,.987,t))))
			st.add_vertex(Vector3(x,y,z))
	for j in rings:
		for i in slices:
			var a=j*(slices+1)+i
			for k in [a,a+1,a+slices+1,a+1,a+slices+2,a+slices+1]: st.add_index(k)
	st.generate_normals()
	var m=ShaderMaterial.new()
	m.shader=Shader.new()
	m.shader.code="""shader_type spatial;
render_mode cull_disabled;
uniform sampler2D skin : source_color, filter_linear_mipmap;
void fragment(){
 vec4 p=texture(skin,UV);
 ALBEDO=mix(vec3(.69,.355,.265),p.rgb,COLOR.a*smoothstep(.4,.96,p.a));
 ROUGHNESS=.84;
}"""
	m.set_shader_parameter("skin",portraits[id] if not use_atlas or id==4 else portraits[id].atlas)
	st.set_material(m)
	return st.commit()




func group(n,id):
	var g=Node3D.new()
	n.add_child(g)
	g.name=id
	return g
func equip(n,c):
	var gear=group(n,"Gear")
	for i in [-1,1]:
		var hand=Vector3(.20+i*.19,.96-i*.207,-.59-i*.094)
		rod(gear,Vector3(i*.34,1.3,-.08),Vector3(i*.41,1.05,-.21),.215,c)
		rod(gear,Vector3(i*.41,1.05,-.21),hand,.176,W)
		part(gear,hand,Vector3(.22,.22,.24),DARK,1)
	rod(gear,Vector3(-.11,1.25,-.44),Vector3(.59,.068,-1.69),.046,DARK)
	rod(gear,Vector3(.59,.074,-1.69),Vector3(.11,.074,-1.77),.099,DARK)
	var arms=group(n,"Arms")
	arms.hide()
	for i in [-1,1]:
		var pivot=group(arms,str(i))
		pivot.position=Vector3(i*.33,1.3,-.08)
		rod(pivot,Vector3.ZERO,Vector3(i*.06,-.22,-.245),.185,c)
		rod(pivot,Vector3(i*.06,-.22,-.245),Vector3(-i*.07,.117,-.453),.157,W)
		glove(pivot,c,i).position=Vector3(-i*.07,.125,-.48)
func glove(n,c,i):
	var g=group(n,"Mitt"+str(i))
	part(g,Vector3.ZERO,Vector3(.24,.238,.237),DARK,1)
	part(g,Vector3(0,0,.097),Vector3(.239,.189,.11),c)
	part(g,Vector3(-i*.102,-.019,0),Vector3(.09,.134,.18),DARK,1)
	for k in 4:
		part(g,Vector3(k*.05-.075,.047,-.034),Vector3(.046,.175,.148),"223554")
	part(g,Vector3(0,.099,.085),Vector3(.204,.009,.021),W)
	return g
func discarded():
	var n=group(self,"LooseStick")
	rod(n,Vector3(-.76,0,0),Vector3(.78,0,0),.052,DARK)
	rod(n,Vector3(.78,0,0),Vector3(.84,0,-.415),.093,DARK)
	rod(n,Vector3(-.72,0,0),Vector3(-.58,0,0),.058,W)
	n.hide()
	return n
func official():
	var n=group(self,"Official")
	shadow(n,.96)
	for side in [-1,1]:
		var leg=group(n,str(side))
		leg.position=Vector3(side*.16,.91,0)
		rod(leg,Vector3.ZERO,Vector3(0,-.74,0),.225,"101522")
		part(leg,Vector3(0,-.762,-.06),Vector3(.21,.162,.384),DARK)
		part(leg,Vector3(0,-.851,-.04),Vector3(.031,.094,.36),"9bb1c4")
		var arm=group(n,"Sleeve"+str(side))
		arm.position=Vector3(.352*side,1.4,0)
		part(arm,Vector3(0,-.235,0),Vector3(.154,.53,.215),W)
		part(arm,Vector3(0,-.235,-.001),Vector3(.065,.542,.222),"090d17")
		part(arm,Vector3(0,-.122,0),Vector3(.169,.117,.235),"ff5b12")
		part(arm,Vector3(0,-.54,-.023),Vector3(.156,.18,.195),DARK,1)
	part(n,Vector3(0,.902,0),Vector3(.54,.25,.37),"101522")
	for k in 9: part(n,Vector3((k-4)*.063,1.22,0),Vector3(.064,.55,.375),W if k%2 else "111725")
	part(n,Vector3(0,1.619,-.04),Vector3(.337,.396,.346),"d29170",1)
	part(n,Vector3(0,1.72,-.028),Vector3(.409,.321,.417),"0b101e",1)
	part(n,Vector3(0,1.622,-.194),Vector3(.287,.067,.067),"253a51")
	part(n,Vector3(0,1.314,.196),Vector3(.425,.147,.029),DARK)
	sign3(n,"REF",Vector3(0,1.31,.221),.119,W)
	return n



func goalie_equipment(n,c,first=false):
	var g=group(n,"Goalie")
	var z=-1.24
	rod(g,Vector3(.41,1.12,-.49),Vector3(.51,.083,z),.055,DARK)
	rod(g,Vector3(.43,.69,-.76),Vector3(.51,.083,z),.135,W)
	rod(g,Vector3(.443,.54,-.84),Vector3(.47,.38,-.99),.14,c)
	part(g,Vector3(-.022,.094,z),Vector3(1.13,.164,.099),DARK)
	for i in 4: part(g,Vector3(-.49+i*.09,.094,z),Vector3(.07,.17,.104),W)
	var blocker=group(g,"Blocker")
	blocker.position=Goalie.hand(1,0.)
	part(blocker,Vector3.ZERO,Vector3(.33,.445,.182),W).rotation.x=-.19
	for k in [-1,1]:
		part(blocker,Vector3(0,.1*k,.095),Vector3(.338,.052,.045),c)
		part(blocker,Vector3(0,.1*k,-.095),Vector3(.338,.052,.045),c)
	var mitt=group(g,"Catcher")
	mitt.position=Goalie.hand(-1,0.)
	mitt.rotation.y=.35
	part(mitt,Vector3.ZERO,Vector3(.446,.43,.21),W,1)
	part(mitt,Vector3(.018,.035,-.054),Vector3(.345,.34,.134),DARK,1)
	for i in range(-2,3):
		rod(mitt,Vector3(.053*i,-.09,-.128),Vector3(.053*i,.164,-.128),.014,W)
		rod(mitt,Vector3(-.14,.033+.053*i,-.13),Vector3(.14,.033+.053*i,-.13),.014,W)
	part(mitt,Vector3(0,-.106,.054),Vector3(.36,.09,.121),c)
	if not first:
		for side in [-1,1]:
			var pad=group(g,"Pad"+str(side))
			pad.position=Vector3(side*.247,.52,-.232)
			part(pad,Vector3.ZERO,Vector3(.429,.934,.184),W)
			for k in range(-3,4):
				part(pad,Vector3(0,k*.126,-.106),Vector3(.408,.116,.076),c if abs(k)==2 else "e5edf7")
			part(pad,Vector3(.17*side,0,-.147),Vector3(.039,.917,.029),DARK)
			part(g,Vector3.ZERO,Vector3.ONE,c).name="Upper"+str(side)
			part(g,Vector3.ZERO,Vector3.ONE,c).name="Forearm"+str(side)
			part(g,Vector3(side*.33,1.31,-.069),Vector3(.35,.394,.43),c,1)
			rod(g,Vector3(side*.16,1.7,-.384),Vector3(side*.105,1.46,-.38),.025,W)
		for y in [1.50,1.55,1.6,1.7]:
			rod(g,Vector3(-.162,y,-.395),Vector3(.162,y,-.395),.011,"c0d0e3")
		for i in [-1,0,1]:
			rod(g,Vector3(.077*i,1.48,-.396),Vector3(.077*i,1.7,-.396),.009,"bacedf")
	move_gloves(g,Vector2.ZERO)
	g.hide()
	return g

func fit_segment(mesh,a:Vector3,b:Vector3,width:float):
	var axis=b-a
	var up=Vector3.RIGHT if absf(axis.normalized().y)>.98 else Vector3.UP
	mesh.transform=Transform3D(Basis.looking_at(axis,up).scaled_local(Vector3(width,width,axis.length())),(a+b)*.5)

func move_gloves(g,lifts:Vector2):
	if g.get_meta("last_lifts",Vector2.INF)==lifts: return
	g.set_meta("last_lifts",lifts)
	var sleeves=g.has_node("Upper1")
	for side in [-1,1]:
		var lift=lifts.x if side<0 else lifts.y
		var hand=Goalie.hand(side,lift)
		# Keep both hands in the first-person field of view.
		if not sleeves: hand+=Vector3(-side*.12,-.14,-.27)*lift
		var glove=g.get_node("Catcher" if side<0 else "Blocker")
		glove.position=hand
		glove.rotation.z=-side*lift*.31
		if sleeves:
			var shoulder=Vector3(side*.34,1.29,-.06)
			var elbow=Vector3(side*(.54+.19*lift),.94+.28*lift,-.21)
			fit_segment(g.get_node("Upper"+str(side)),shoulder,elbow,.225)
			fit_segment(g.get_node("Forearm"+str(side)),elbow,hand,.19)
		if side>0:
			var toe=Vector3(.51,.083,-1.24)
			var grip=hand+Vector3(0,.22,.12)
			fit_segment(g.get_child(0),grip,toe,.055)
			fit_segment(g.get_child(1),toe.lerp(grip,.57),toe,.135)
			fit_segment(g.get_child(2),toe.lerp(grip,.43),toe.lerp(grip,.28),.14)

func goalie_pose(n,goalie,low=false):
	var g=n.get_node("Goalie")
	g.visible=goalie
	n.get_node("Gear").visible=not goalie
	if not goalie: return
	for side in [-1,1]:
		var pad=g.get_node("Pad"+str(side))
		pad.rotation.z=side*1.14 if low else 0.
		pad.position=Vector3(.454*side,.317,-.253) if low else Vector3(.247*side,.52,-.232)




var glass=[]
var panels=[]
var missing
var display_text=""
func jumbotron():
	for x in [-2,2]:
		for z in [-2,2]: part(self,Vector3(x,9.82,z),Vector3(.099,3.8,.099),"53607a")
	part(self,Vector3(0,7.44,0),Vector3(5.35,2.52,5.35),"071127")
	for i in 4:
		var frame=group(self,"Screen")
		frame.rotation.y=i*PI/2
		frame.position.y=7.44
		part(frame,Vector3(0,1.19,2.69),Vector3(5.37,.102,.06),LIME)
		part(frame,Vector3(0,-1.19,2.69),Vector3(5.37,.102,.06),BLUE)
		sign3(frame,"F R O S T L I N E",Vector3(0,.84,2.71),.297,LIME)
		for side in [-1,1]:
			part(frame,Vector3(side*1.94,.04,2.691),Vector3(.95,1.31,.04),BLUE if side<0 else RED)
		panels.append([sign3(frame,"0   :   0",Vector3(0,.07,2.73),1.01,W),sign3(frame,"00:00",Vector3(0,-.8,2.73),.37,LIME)])
func update_screen(goals,t,limit=5):
	var now="%02d:%02d"%[int(t)/60,int(t)%60]
	var title="%d   :   %d"%goals
	now+="    /    ДО %d"%limit
	if display_text==now+title: return
	display_text=now+title
	for item in panels:
		item[0].text=title
		item[1].text=now
func shard_event(loc,enabled):
	if not enabled:
		if missing: missing.show(); missing=null
		return
	if missing: return
	var spot=Vector3(loc.x,2.,loc.y)
	for g in glass:
		if not missing or g.global_position.distance_squared_to(spot)<missing.global_position.distance_squared_to(spot): missing=g
	missing.hide()
	var emitter=CPUParticles3D.new()
	add_child(emitter)
	emitter.position=missing.global_position
	emitter.mesh=BoxMesh.new()
	emitter.mesh.size=Vector3(.076,.146,.017)
	emitter.mesh.material=mat("b4efffe8")
	emitter.one_shot=true
	emitter.amount=92
	emitter.explosiveness=.98
	emitter.direction=Vector3.UP
	emitter.spread=90
	emitter.initial_velocity_min=.6
	emitter.initial_velocity_max=4.5
	emitter.angular_velocity_min=-600
	emitter.angular_velocity_max=600
	emitter.gravity=Vector3(0,-10,0)
	emitter.lifetime=1.1
	emitter.finished.connect(emitter.queue_free)
	emitter.emitting=true
func pose_reset(n):
	n.get_child(0).show()
	n.rotation.x=0.
	n.rotation.z=0.
	n.get_node("Head/Shell").show()
	for i in [-1,1]:
		var leg=n.get_node("Leg"+str(i))
		leg.rotation=Vector3.ZERO
		leg.position=Vector3.ZERO
	n.get_node("Gear").position=Vector3.ZERO
	n.get_node("Gear").rotation=Vector3.ZERO
	n.scale=Vector3.ONE
	if n.has_meta("kit"): n.remove_meta("kit")
func dress(n,k,palette):
	if n.get_meta("kit",[])==k: return
	n.set_meta("kit",k.duplicate())
	n.get_node("Nameplate").text=k[0]
	n.get_node("Number").text=str(k[1])
	n.scale=Vector3(.86+k[4]*.07,k[3]/180.,1)
	var shell=n.get_node("Head/Shell")
	var c=[DARK,W,palette[k[2]]][k[5]]
	for i in [0,1,2]: shell.get_child(i).material_override=mat(c)
	shell.get_child(2).scale.z=[.32,.427,.25][k[5]]
	shell.get_child(3).material_override=mat([W,BLUE,"ffc143"][k[5]])
	var gear=n.get_node("Gear")
	for i in [6,7]: gear.get_child(i).material_override=mat(palette[k[2]])
	n.get_node("Goalie").get_child(0).material_override=mat(palette[k[2]])
	n.get_node("Goalie").get_child(3).material_override=mat(palette[k[2]])
	for side in [-1,1]:
		var leg=n.get_node("Leg"+str(side))
		leg.get_child(1).material_override=mat([DARK,W,"455173"][k[7]])
		leg.get_child(1).scale.y=[.16,.205,.135][k[7]]
		leg.get_child(0).scale.z=[.34,.392,.306][k[7]]
		var high=leg.get_node_or_null("High")
		if high==null:
			high=part(leg,Vector3(side*.21,.269,.055),Vector3(.208,.146,.204),W)
			high.name="High"
			var toe=part(leg,Vector3(side*.21,.167,-.195),Vector3(.185,.14,.208),DARK,1)
			toe.name="Toe"
		high.visible=k[7]==1
		leg.get_node("Toe").visible=k[7]==2
		var hand=gear.get_child(2 if side==-1 else 5)
		hand.material_override=mat([DARK,W,"c33837"][k[6]])
		hand.scale=Vector3(.22,.22,.24)*[1.,1.16,.92][k[6]]
		var cuff=gear.get_node_or_null("Cuff"+str(side))
		if cuff==null:
			cuff=part(gear,hand.position+Vector3(0,.034,.086),Vector3(.224,.211,.098),DARK)
			cuff.name="Cuff"+str(side)
			for rib in range(-1,2):
				part(gear,hand.position+Vector3(rib*.066,0,-.09),Vector3(.056,.138,.07),"354764").name="Rib%d_%d"%[side,rib]
		cuff.visible=k[6]==1
		for rib in range(-1,2): gear.get_node("Rib%d_%d"%[side,rib]).visible=k[6]==1
		var glove_node=n.get_node("Arms/"+str(side)+"/Mitt"+str(side))
		glove_node.scale=Vector3.ONE*[1.,1.16,.92][k[6]]
		glove_node.get_child(0).material_override=hand.material_override
func play_pose(n,b,phase,goalie,boxing):
	var fall=clampf(b[7]*3.6,0.,1.)
	n.get_child(0).visible=fall<.1
	if fall>0:
		var head=Vector3(-cos(b[2]),0,sin(b[2]))
		var margin=Vector3(10.49,0,19.46)
		var upper=n.position+head*1.85
		if upper!=upper.clamp(-margin,margin):
			if absf(n.position.x)>9: head=Vector3(-signf(n.position.x)*.36,0,-.933 if n.position.z>0 else .933)
			else: head=Vector3(-.933 if n.position.x>0 else .933,0,-signf(n.position.z)*.36)
			n.rotation.y=lerp_angle(b[2],atan2(head.z,-head.x),fall)
	n.rotation.z=fall*1.38
	n.position.y+=fall*.25
	if b[13]>0: n.rotation.z-=.21*sin(PI*b[13]/preload("res://games/hockey/brawl.gd").CHECK_DURATION)
	n.get_node("Head/Shell").visible=b[10]<=0
	var speed=minf(1.,b[1].length()/7.)
	var stride=sin(phase*10.4)*speed
	for side in [-1,1]:
		var leg=n.get_node("Leg"+str(side))
		leg.rotation.x=side*(stride*.29+fall*.33)
		leg.rotation.z=side*(maxf(0.,stride*side)*.19+fall*.19)
		leg.position=Vector3(0,.84,0)-leg.basis*Vector3(0,.84,0)
	if goalie and not boxing: move_gloves(n.get_node("Goalie"),Goalie.lifts(b))
	if not boxing and not goalie:
		var gear=n.get_node("Gear")
		gear.position.x=b[9]
		gear.rotation.y+=-.64*b[11]+sin(PI*b[12]/.32)*.78
		gear.rotation.x=.27*b[11]
		n.rotation.x=-speed*.07
		n.position.y+=absf(stride)*.043
