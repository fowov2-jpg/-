extends Control
# The illustrated district uses its own projected street network. Simulation
# clocks and saved progress stay common to both map views.
const TOWN=preload("res://assets/north/north.png")
const UI=preload("res://ui/Screen.gd")
const DEPOT=Vector2(482,1000)
const START=Vector2(214,957)
const GATE=Vector2(132,1005)
const CROSS=Vector2(401,738)
const WEST=Vector2(57,555)
const COURT=Vector2(786,930)
const EAST=Vector2(819,489)
const NORTH=Vector2(187,415)
const ROADS=[
	[CROSS,Vector2(589,584),Vector2(667,506),Vector2(612,465),Vector2(562,438)],
	[CROSS,Vector2(273,668),Vector2(180,615)],
	[CROSS,COURT,Vector2(915,797)],
	[CROSS,WEST,NORTH,Vector2(325,308)],
	[CROSS,Vector2(585,597),EAST,Vector2(907,391)],
	[CROSS,Vector2(585,597),EAST,Vector2(542,351),Vector2(443,210)],
	[CROSS,COURT,Vector2(998,1065),Vector2(850,1214)],
	[CROSS,Vector2(530,806)],
	[CROSS,WEST,NORTH,Vector2(93,354)],
	[Vector2(57,1100),Vector2(187,1187),Vector2(406,1327)]]
const COLORS=[Color("#149bfc"),Color("#ff4557"),Color("#ff7f25")]
const GLYPHS=[preload("res://assets/ui/water.svg"),preload("res://assets/ui/power.svg"),preload("res://assets/ui/repair.svg")]
var screen
var sim
var zoom=1.0
var center=Vector2(512,768)
var down=Vector2.ZERO
var last=Vector2.ZERO
var dragging=false
var fingers={}
var pinch=false
var fraction=0.0

func setup(owner_view):
	screen=owner_view
	sim=screen.sim
	clip_contents=true
	mouse_filter=Control.MOUSE_FILTER_STOP
	resized.connect(bound)

func factor():
	return maxf(size.x/1024.0,size.y/1536.0)*zoom

func bound():
	var half=size/(2*maxf(factor(),0.001))
	center=center.clamp(half,Vector2(1024,1536)-half)
	queue_redraw()

func project(p):
	return (p-center)*factor()+size*0.5

func change_zoom(mult,anchor):
	var before=(anchor-size/2)/factor()
	zoom=clampf(zoom*mult,1,3)
	center+=before-(anchor-size/2)/factor()
	bound()

func fit_dispatch():
	center=Vector2(512,768)
	zoom=1
	bound()

func route(home):
	var index=sim.group().ids.find(float(home))
	var nodes=PackedVector2Array([START,GATE])
	for p in ROADS[maxi(0,index)%ROADS.size()]:
		nodes.append(p)
	return nodes

func point_at(nodes,t):
	var distance=0.0
	for i in range(1,nodes.size()):
		distance+=nodes[i].distance_to(nodes[i-1])
	var left=clampf(t,0,1)*distance
	for i in range(1,nodes.size()):
		var length=nodes[i].distance_to(nodes[i-1])
		if left<=length:
			return nodes[i-1].lerp(nodes[i],left/length)
		left-=length
	return nodes[-1]

func marker(c):
	return project(route(c.home)[-1])-Vector2(0,25)

func vehicle_pos(c):
	return point_at(route(c.home),1.0-(c.remaining-fraction)/maxf(1,c.total)) if c.status=="travel" else route(c.home)[-1]

func focus_unit(id):
	center=DEPOT
	for c in sim.state.calls:
		if c.get("crew")==id:
			center=vehicle_pos(c)
	zoom=1.6
	bound()

func pin(p,color,tex):
	var core=p-Vector2(0,25)
	for i in [28,22,18]:
		draw_circle(core,i,Color(color,0.15))
	draw_colored_polygon(PackedVector2Array([core+Vector2(-13,8),core+Vector2(13,8),p]),Color.WHITE)
	draw_circle(core,18,Color.WHITE,true,-1,true)
	draw_circle(core,16,color,true,-1,true)
	draw_colored_polygon(PackedVector2Array([core+Vector2(-11,8),core+Vector2(11,8),p-Vector2(0,3)]),color)
	draw_texture_rect(tex,Rect2(core-Vector2(10,10),Vector2(20,20)),false)

func _draw():
	if sim==null:
		return
	draw_texture_rect(TOWN,Rect2(project(Vector2.ZERO),Vector2(1024,1536)*factor()),false,Color("#dde5ea"))
	var time=sim.state.minute+fraction
	for i in range(3):
		var nodes=route(sim.state.houses[i].id)
		var point=project(nodes[-1])
		if not sim.state.calls.any(func(c):return c.home==sim.state.houses[i].id):
			draw_circle(point,11,Color("#092635dc"),true,-1,true)
			draw_circle(point,9,COLORS[i],true,-1,true)
			draw_texture_rect(GLYPHS[i],Rect2(point-Vector2(7,7),Vector2(14,14)),false)
	for c in sim.state.calls:
		var path=PackedVector2Array()
		for p in route(c.home):
			path.append(project(p))
		for width in [14,9,5,2]:
			var tint=Color(UI.GREEN,0.23) if width>5 else (UI.GREEN if width==5 else Color.WHITE)
			draw_polyline(path,tint,width,true)
		if c.status!="new":
			truck(vehicle_pos(c),c.crew)
	for cr in sim.state.crews:
		if cr.status=="returning" and cr.has("north_home"):
			var t=clampf((cr.return_remaining-fraction)/maxf(1,cr.return_total),0,1)
			truck(point_at(route(cr.north_home),t*cr.get("north_end",1.0)),cr.id)
	for c in sim.state.calls:
		var point=project(route(c.home)[-1])
		draw_arc(point-Vector2(0,25),22+6*fposmod(time,1),0,TAU,40,Color(1,1,1,0.55),1.4,true)
		pin(point,COLORS[int(c.service)],GLYPHS[int(c.service)])
	pin(project(DEPOT),Color("#00ab75"),preload("res://assets/ui/home.svg"))
	if sim.catalog.weather.id in ["rain","cold"]:
		for i in range(64):
			var pos=Vector2(fposmod(i*83.6-time*21,maxf(size.x,1)),fposmod(i*59.3+time*124,maxf(size.y,1)))
			if sim.catalog.weather.id=="rain":
				draw_line(pos,pos+Vector2(-1,6),Color(0.8,0.92,1,0.27),1,true)
			else:
				draw_circle(pos,1.6,Color(1,1,1,0.65))

func truck(pt,id):
	var pos=project(pt)
	draw_circle(pos,16,Color("#032234dd"),true,-1,true)
	draw_arc(pos,16,0,TAU,40,UI.GREEN,2,true)
	draw_texture_rect(screen.ride(sim.state.crews[int(id)]),Rect2(pos-Vector2(18,12),Vector2(36,24)),false)

func tap(p):
	for c in sim.state.calls:
		if p.distance_to(marker(c))<=26 or p.distance_to(marker(c)+Vector2(0,24))<18:
			sim.focus(c)
			screen.open_ticket()
			return
	if p.distance_to(project(DEPOT)-Vector2(0,25))<26:
		screen.app.office.call_deferred(2)
		return
	for c in sim.state.calls:
		if c.status!="new" and p.distance_to(project(vehicle_pos(c)))<=24:
			screen.select_crew(c.crew)
			return

func _gui_input(event):
	if event is InputEventScreenTouch:
		if event.pressed:
			fingers[event.index]=event.position
			pinch=fingers.size()>1
		else:
			fingers.erase(event.index)
	elif event is InputEventScreenDrag and fingers.size()==2 and fingers.has(event.index):
		var keys=fingers.keys()
		var other=fingers[keys[1] if keys[0]==event.index else keys[0]]
		var old=fingers[event.index].distance_to(other)
		fingers[event.index]=event.position
		if old>4:
			change_zoom(event.position.distance_to(other)/old,(other+event.position)*0.5)
	elif event is InputEventMouseButton:
		if event.button_index==MOUSE_BUTTON_LEFT:
			dragging=event.pressed
			if dragging:
				down=event.position
				last=down
				if fingers.size()<2:
					pinch=false
			elif not pinch and down.distance_to(event.position)<7:
				tap(event.position)
		elif event.pressed:
			change_zoom(1.15 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1/1.15,event.position)
	elif event is InputEventMouseMotion and dragging and not pinch:
		center-=(event.position-last)/factor()
		last=event.position
		bound()
