extends Control
const TOWN=preload("res://assets/north/north.png")
const UI=preload("res://ui/Screen.gd")
const WORLD=Vector2(1024,1536)
const DEPOT=Vector2(536,1140)
# Pixel survey of the three cross streets, west/east streets and diagonal.
const JUNCTIONS=[
	Vector2(68,250),Vector2(830,250),Vector2(955,250),
	Vector2(68,780),Vector2(493,780),Vector2(955,780),
	Vector2(68,1386),Vector2(137,1386),Vector2(955,1386),
	Vector2(445,1386),Vector2(445,1314)]
const EDGES=[[0,1],[1,2],[0,3],[1,4],[2,5],[3,4],[4,5],[3,6],[4,7],[5,8],[6,7],[7,9],[9,8],[9,10]]
# Each entrance has its own curb stop. Four entrances per building frontage.
const FRONTAGES=[[0,.21],[3,.24],[5,.50],[0,.52],[0,.79],[2,.34],[2,.65],[3,.60],[4,.25],[4,.50],[4,.78],[6,.67],[8,.27],[8,.57],[9,.54]]
const GLYPHS=[preload("res://assets/ui/water.svg"),preload("res://assets/ui/power.svg"),preload("res://assets/ui/repair.svg")]
const COLORS=[Color("#0589ed"),Color("#eaa100"),Color("#0b94db")]
const RED=Color("#ed253c")
var screen
var sim
var zoom=1.0
var center=WORLD/2
var down=Vector2.ZERO
var last=Vector2.ZERO
var dragging=false
var fingers={}
var pinch=false
var fraction=0.0
var cover=0.0
var paths={}
var trucks={}
var alert_rect=Rect2()

func setup(owner_view):
	screen=owner_view
	sim=screen.sim
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	clip_contents=true
	mouse_filter=Control.MOUSE_FILTER_STOP
	resized.connect(bound)
	var graph=AStar2D.new()
	for i in range(JUNCTIONS.size()):
		graph.add_point(i,JUNCTIONS[i])
	for edge in EDGES:
		graph.connect_points(edge[0],edge[1])
	var ids=sim.group().ids
	for i in range(ids.size()):
		var front=FRONTAGES[i%FRONTAGES.size()]
		var edge=EDGES[front[0]]
		var stop=JUNCTIONS[edge[0]].lerp(JUNCTIONS[edge[1]],front[1]+[0.0,-.044,.044,.088][floori(i/15.0)])
		graph.add_point(11,stop)
		for end in edge:
			graph.connect_points(end,11)
		var nodes=graph.get_point_path(10,11)
		graph.remove_point(11)
		paths[int(ids[i])]=street_curve(nodes)
	for cr in sim.state.crews:
		var model=sim.model_of(sim.state.vehicles[int(cr.vehicle)])
		trucks[int(cr.id)]=preload("res://assets/north/utility.svg") if "uaz" in model.id else screen.art(int(cr.vehicle))

func street_curve(nodes):
	var curve=Curve2D.new()
	curve.bake_interval=2.0
	curve.add_point(nodes[0])
	for i in range(1,nodes.size()-1):
		var a=nodes[i]
		var incoming=nodes[i-1]-a
		var outgoing=nodes[i+1]-a
		var r=minf(17,minf(incoming.length(),outgoing.length())*.35)
		var u=incoming.normalized()*r
		var v=outgoing.normalized()*r
		curve.add_point(a+u,Vector2.ZERO,-u*.55)
		curve.add_point(a+v,-v*.55)
	curve.add_point(nodes[-1])
	return curve

func factor():
	return (size-Vector2(0,cover))/WORLD*zoom

func bound():
	center=center.clamp(WORLD/(2*zoom),WORLD-WORLD/(2*zoom))
	queue_redraw()

func project(p):
	return (p-center)*factor()+(size-Vector2(0,cover))*.5

func change_zoom(mult,anchor):
	if screen.ticket:
		return
	var before=(anchor-size/2)/factor()
	zoom=clampf(zoom*mult,1,3)
	center+=before-(anchor-size/2)/factor()
	bound()

func fit_dispatch():
	zoom=1
	center=WORLD/2
	bound()

func route(home):
	return paths.get(int(home))

func stop_at(c):
	var path=route(c.home)
	return project(path.get_point_position(path.point_count-1))

func marker(c):
	var point=stop_at(c)-Vector2(0,26)
	var occupied=[]
	for job in sim.state.calls:
		var p=stop_at(job)-Vector2(0,26)
		if zoom==1:
			p=p.clamp(Vector2(27,27),size-Vector2(27,38))
			if p.x<79 and p.y>size.y-244:
				p.x=83
		for attempt in range(8):
			if not occupied.any(func(other):return other.distance_to(p)<49):
				break
			p.y+=50 if (stop_at(job).y-26)<size.y*.5 else -50
		if job.id==c.id:
			return p
		occupied.append(p)
	return point

func vehicle_pos(c):
	var t=1.0-(c.remaining-fraction)/maxf(1,c.total) if c.status=="travel" else 1.0
	var path=route(c.home)
	return path.sample_baked(path.get_baked_length()*t)

func pin(core,color,tex,tip,active=false):
	var tail=core+Vector2(0,25)
	if tip.distance_to(tail)>4:
		draw_line(tail,tip,Color.WHITE,2,true)
		draw_circle(tip,3,color)
	if active:
		draw_circle(core,29,Color(color,.23),true,-1,true)
		draw_arc(core,28,0,TAU,48,Color(1,1,1,.55),1.3,true)
	for radius in [24,21]:
		draw_circle(core,radius,Color(color,.25))
	draw_colored_polygon(PackedVector2Array([core+Vector2(-15,9),core+Vector2(15,9),tail+Vector2(0,3)]),Color.WHITE)
	draw_circle(core,19,Color.WHITE,true,-1,true)
	draw_circle(core,17,color,true,-1,true)
	draw_colored_polygon(PackedVector2Array([core+Vector2(-12,9),core+Vector2(12,9),tail]),color)
	if tex==null:
		draw_string(UI.HEAVY,core+Vector2(-10,8),"!",HORIZONTAL_ALIGNMENT_CENTER,20,24,Color.WHITE)
	else:
		draw_texture_rect(tex,Rect2(core-Vector2(12,12),Vector2(24,24)),false,Color(2.8,2.8,2.8))

func _draw():
	if not sim:
		return
	draw_texture_rect(TOWN,Rect2(project(Vector2.ZERO),WORLD*factor()),false)
	var jobs=sim.state.calls
	for c in jobs:
		if c.status!="travel":
			continue
		var pts=PackedVector2Array()
		for p in route(c.home).get_baked_points():
			pts.append(project(p))
		for width in [14,9,5,2]:
			draw_polyline(pts,Color(UI.GREEN,.25) if width>5 else (UI.GREEN if width==5 else Color.WHITE),width,true)
	pin(project(DEPOT)-Vector2(0,25),Color("#009e66"),preload("res://assets/ui/home.svg"),project(DEPOT))
	for c in jobs:
		if c.status!="new":
			var t=1.0-(c.remaining-fraction)/maxf(1,c.total) if c.status=="travel" else 1.0
			truck(route(c.home),t,c.crew,false)
	for cr in sim.state.crews:
		if cr.status=="returning" and cr.has("north_home") and route(cr.north_home)!=null:
			var t=clampf((cr.return_remaining-fraction)/maxf(1,cr.return_total),0,1)
			truck(route(cr.north_home),t*cr.get("north_end",1.0),cr.id,true)
	alert_rect=Rect2()
	for c in jobs:
		var urgent=c.priority>=2
		var color=RED if urgent else COLORS[int(c.service)]
		var active=c==jobs[0]
		if screen.ticket and not active:
			color=color.darkened(.4)
		pin(marker(c),color,null if urgent else GLYPHS[int(c.service)],stop_at(c),active)
	if jobs.size() and jobs[0].status=="new" and not screen.ticket:
		var c=jobs[0]
		var pos=marker(c)
		var remaining=int(c.due-sim.state.minute)
		var txt=c.title+" · "+(str(remaining)+" мин" if remaining>=0 else "Просрочено")
		var w=minf(size.x-16,UI.BOLD.get_string_size(txt,HORIZONTAL_ALIGNMENT_LEFT,-1,13).x+20)
		var box=Rect2(clampf(pos.x-w/2,8,size.x-w-8),pos.y+32,w,29)
		if box.end.y<size.y-70 and pos.y>0 and pos.x>0 and pos.x<size.x and not jobs.any(func(j):return box.grow(23).has_point(marker(j))):
			alert_rect=box
			draw_style_box(screen.style(Color("#bf172aed") if c.priority>=2 else UI.PANEL,Color.WHITE,9,1),box)
			draw_string(UI.BOLD,box.position+Vector2(0,19),txt,HORIZONTAL_ALIGNMENT_CENTER,w,13,Color.WHITE)

func truck(path,t,id,returning):
	var d=clampf(t,0,1)*path.get_baked_length()
	var pos=project(path.sample_baked(d))
	var delta=project(path.sample_baked(minf(d+5,path.get_baked_length())))-project(path.sample_baked(maxf(0,d-5)))
	var angle=delta.angle()+PI/2+(PI if returning else 0)
	var tex=trucks[int(id)]
	var length=clampf(36*zoom,36,62)
	var dims=Vector2(length*tex.get_width()/tex.get_height(),length)
	draw_circle(pos,length*.61,Color("#00304088"),true,-1,true)
	draw_arc(pos,length*.61,0,TAU,48,UI.GREEN,1.6,true)
	draw_set_transform(pos,angle)
	draw_texture_rect(tex,Rect2(-dims*.5,dims),false)
	var lamp=Vector2(0,-length*.17)
	draw_circle(lamp,5,Color(1,.52,.04,.35))
	draw_circle(lamp,2.3,Color.ORANGE if fraction<.5 else Color.YELLOW)
	draw_set_transform(Vector2.ZERO)

func tap(p):
	for c in sim.state.calls:
		if p.distance_to(marker(c))<=24 or (c==sim.state.calls[0] and alert_rect.has_point(p)):
			sim.focus(c)
			screen.open_ticket()
			return
	for c in sim.state.calls:
		if c.status!="new" and p.distance_to(project(vehicle_pos(c)))<23:
			sim.focus(c)
			screen.open_ticket()
			return
	if screen.ticket:
		screen.close_ticket()
	elif p.distance_to(project(DEPOT)-Vector2(0,25))<24:
		screen.app.office.call_deferred(2)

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
