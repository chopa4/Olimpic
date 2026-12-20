extends RefCounted
# Per-player: fighting, swing, hand, hits, stick drop, yaw, challenger, punches received, reply window, recoil
const CHECK_DURATION=.34
const CHECK_BUFFER=.15
var queued=[0.,0.,0.,0.,0.,0.,0.]
var box=[]
var left=0.
var cooldown=0.
var time=0.
var ko=-1
func _init():
	for i in 7: box.append([false,0.,0,0,Vector2.ZERO,0.,-1,0,0.,0.])
func snapshot(): return [left,cooldown,box,time,ko]
func receive(d):
	left=d[0]
	cooldown=d[1]
	box=d[2]
	time=d[3]
	ko=d[4]
func nearest(g,j,limit,front,only_in):
	var best=-1
	var p=g.people[j]
	for k in g.count:
		if k%2==j%2 or (only_in and not box[k][0]) or (not only_in and g.keeper(k)): continue
		var d=g.people[k][0]-p[0]
		if d.length()>=limit or (front and g.forward(p[2]).dot(d.normalized())<(.42 if only_in else .64)): continue
		limit=d.length()
		best=k
	return best
func enter(g,j):
	var b=box[j]
	b[0]=true
	b[4]=g.people[j][0]
	b[5]=g.people[j][2]
	b[1]=0.
	b[2]=0
	g.people[j][1]*=.18
	g.people[j][7]=0.
func act(g,j,hand):
	if j<0 or j>=g.count or g.freeze>0 or ko>=0: return
	var b=box[j]
	if b[1]>0: return
	if left>0:
		if not b[0]:
			if hand==0 and nearest(g,j,4.5,false,true)>=0: enter(g,j)
			return
		if hand==0: return
		b[2]=hand
		b[1]=.43
		var k=nearest(g,j,1.94,true,true)
		if k>=0:
			b[3]+=1
			box[k][7]+=1
			box[k][9]=.23
			g.people[k][1]+=g.forward(g.people[j][2])*3.7
			if box[k][7]==4: g.people[k][10]=9.
			if box[k][7]>=10 and box[k][7]-box[k][3]>=3:
				ko=k
				left=2.
				g.people[k][7]=2.2
				g.people[k][10]=5.
				g.people[k][1]=g.forward(g.people[j][2])*5
		return
	if hand!=0: return
	if b[8]>0 and b[6]>=0 and cooldown<=0:
		var rival=b[6]
		left=20.
		g.carrier=-1
		g.vel=Vector2.ZERO
		g.alt=0.
		g.vz=0.
		for x in box:
			x[6]=-1
			x[7]=0
			x[8]=0.
			x[3]=0
		enter(g,j)
		enter(g,rival)
		return
	var p=g.people[j]
	if g.keeper(j) or g.carrier==j or p[5]<30 or p[6]>0 or p[7]>0: return
	queued[j]=CHECK_BUFFER
	try_check(g,j,0.)

func try_check(g,j,dt):
	var p=g.people[j]
	queued[j]=maxf(0,queued[j]-dt)
	if left>0 or g.freeze>0 or g.carrier==j or p[7]>0 or p[6]>0 or p[5]<30:
		queued[j]=0.
		return
	var face=g.forward(p[2])
	if p[1].length_squared()<3.5*3.5 or p[1].normalized().dot(face)<.42: return
	queued[j]=0.
	p[6]=2.8
	p[5]-=30.
	p[13]=CHECK_DURATION
	p[1]+=face*1.9

func impact(g,j):
	var p=g.people[j]
	if p[13]<=0 or left>0: return
	if p[7]>0 or g.carrier==j:
		p[13]=0.
		return
	var face=g.forward(p[2])
	var best=1.75*1.75
	var k=-1
	var dir=Vector2.ZERO
	var relative=0.
	for i in range(1-j%2,g.count,2):
		if g.keeper(i): continue
		var candidate=g.people[i]
		if candidate[8]>0 or candidate[7]>0: continue
		var d=candidate[0]-p[0]
		var dist=d.length_squared()
		if dist>best or (g.carrier!=i and candidate[0].distance_squared_to(g.pos)>3.4*3.4): continue
		var normal=d.normalized()
		if face.dot(normal)<.45: continue
		var closing=(p[1]-candidate[1]).dot(normal)
		if closing<1.5: continue
		best=dist
		k=i
		dir=normal
		relative=closing
	if k<0: return
	var v=g.people[k]
	var force=clampf(relative*.63+p[1].length()*.37,4.,12.)
	if g.forward(v[2]).dot(dir)>.65: force*=.72
	p[13]=0.
	p[1]*=.45
	v[1]=dir*force
	v[7]=1.25 if force>7.7 else .35
	v[8]=3.4
	v[14]=force
	if force>10.2: v[10]=6.
	if g.carrier==k:
		g.carrier=-1
		g.loose=.34
		g.vel=dir*force*.83
		g.shooter=-1
	g.stats[j][3]+=1
	g.event("check",k)
	if cooldown<=0:
		box[k][6]=j
		box[k][8]=5.
func update(g,dt):
	time+=dt
	cooldown=maxf(0,cooldown-dt)
	for b in box:
		if b[1]>0: b[1]=maxf(0,b[1]-dt)
		if b[8]>0: b[8]=maxf(0,b[8]-dt)
		if b[9]>0: b[9]=maxf(0,b[9]-dt)
		if b[8]==0: b[6]=-1
	if left>0:
		left=maxf(0,left-dt)
		if left<=0:
			cooldown=60.
			ko=-1
			for b in box:
				b[0]=false
				b[1]=0.
				b[9]=0.
				b[7]=0
			g.reset()
			return true
	return false
func ai(g,j):
	var b=box[j]
	var p=g.people[j]
	if left<=0:
		if b[8]>2.5 and b[8]<3.45 and int(time+j)%3==0: act(g,j,0)
		return g.bot(j)
	if not b[0] or ko>=0: return [Vector2.ZERO,p[2],0,1,0]
	var target=nearest(g,j,100,false,true)
	if target<0: return [Vector2.ZERO,p[2],0,1,0]
	var diff=g.people[target][0]-p[0]
	var a=rotate_toward(p[2],atan2(-diff.x,-diff.y),.16)
	if diff.length()<1.84 and b[1]<=0 and g.tick%13==0: act(g,j,1 if g.tick%2==0 else -1)
	return [diff.normalized()*.76 if diff.length()>1.3 else Vector2.ZERO,a,0,0,0]
func totals(n):
	var points=[0,0]
	for j in n: points[j%2]+=box[j][3]
	return points
func arrive(j):
	queued[j]=0.
	box[j]=[false,0.,0,0,Vector2.ZERO,0.,-1,0,0.,0.]
	for x in box:
		if x[6]==j: x[6]=-1; x[8]=0.
