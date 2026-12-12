extends Node2D
# Preserve the source road axes and widths; improve only their presentation.
const ASPHALT_WIDTH=46.0
const CURB_WIDTH=52.0
const JUNCTION_CLEARANCE=47.0
const ASPHALT=Color("#495355")
const CURB=Color("#92998e")
const PAINT=Color("#d7d8c8")
var catalog: Dictionary={}
var xs: Array[float]=[]
var ys: Array[float]=[]
var view_rect=Rect2()
var view_zoom=0.3
var roads: Array=[]
var lane_segments: Array=[]
var junctions: Array[Vector2]=[]
var bridges: Array=[]
var marking_opacity=0.0
var crossing_opacity=0.0

func setup(data: Dictionary):
	catalog=data
	xs.clear()
	ys.clear()
	# Exactly the original city-layout.js axes; no decorative streets are added.
	for i in range(17):
		xs.append(i*708.0)
	for i in range(8):
		ys.append(i*874.0)
		ys.append(i*874.0+434.0)
	ys.append(float(catalog.height))
	set_view(Vector2(catalog.width,catalog.height)/2,0.04,Vector2(360,800))

func set_view(center: Vector2,zoom: float,viewport_size: Vector2):
	view_zoom=maxf(zoom,0.001)
	view_rect=Rect2(center-viewport_size/(2.0*view_zoom),viewport_size/view_zoom).grow(60.0)
	marking_opacity=smoothstep(0.10,0.24,view_zoom)
	crossing_opacity=smoothstep(0.16,0.31,view_zoom)
	rebuild_geometry()
	queue_redraw()

func segment_visible(a: Vector2,b: Vector2,margin=30.0) -> bool:
	return Rect2(a,b-a).abs().grow(margin).intersects(view_rect)

func rebuild_geometry():
	roads.clear()
	lane_segments.clear()
	junctions.clear()
	bridges.clear()
	if catalog.is_empty():
		return
	# Adjacent source tiles both describe a bridge on their shared edge.
	# Keep the catalog untouched, but never accumulate its translucent shadow.
	var seen_bridges={}
	for bridge in catalog.bridges:
		var key=Vector4(float(bridge.x),float(bridge.y),float(bridge.angle),float(bridge.length))
		if seen_bridges.has(key):
			continue
		seen_bridges[key]=true
		var point=Vector2(float(bridge.x),float(bridge.y))
		var horizontal=absf(cos(float(bridge.angle)))>0.5
		var extent=Vector2(float(bridge.length),56.0) if horizontal else Vector2(56.0,float(bridge.length))
		var bounds=Rect2(point-extent/2,extent)
		if bounds.intersects(view_rect):
			bridges.append({"point":point,"angle":float(bridge.angle),"length":float(bridge.length),"rect":bounds})
	for x in xs:
		if x<view_rect.position.x-30 or x>view_rect.end.x+30:
			continue
		roads.append({"a":Vector2(x,maxf(0.0,view_rect.position.y)),"b":Vector2(x,minf(float(catalog.height),view_rect.end.y)),"vertical":true})
		for i in range(1,ys.size()):
			var a=Vector2(x,ys[i-1]+JUNCTION_CLEARANCE)
			var b=Vector2(x,ys[i]-JUNCTION_CLEARANCE)
			if segment_visible(a,b):
				lane_segments.append({"a":a,"b":b,"vertical":true})
	for y in ys:
		if y<view_rect.position.y-30 or y>view_rect.end.y+30:
			continue
		roads.append({"a":Vector2(maxf(0.0,view_rect.position.x),y),"b":Vector2(minf(float(catalog.width),view_rect.end.x),y),"vertical":false})
		for i in range(1,xs.size()):
			var a=Vector2(xs[i-1]+JUNCTION_CLEARANCE,y)
			var b=Vector2(xs[i]-JUNCTION_CLEARANCE,y)
			if segment_visible(a,b):
				lane_segments.append({"a":a,"b":b,"vertical":false})
	for x in xs:
		for y in ys:
			var point=Vector2(x,y)
			if view_rect.has_point(point) and not junction_on_bridge(point):
				junctions.append(point)

func junction_on_bridge(point: Vector2) -> bool:
	for bridge in bridges:
		if bridge.rect.grow(JUNCTION_CLEARANCE).has_point(point):
			return true
	return false

func render_metadata() -> Dictionary:
	return {"view_rect":view_rect,"zoom":view_zoom,"asphalt_width":ASPHALT_WIDTH,"curb_width":CURB_WIDTH,
		"marking_opacity":marking_opacity,"crossing_opacity":crossing_opacity,
		"marking_screen_width":marking_width()*view_zoom,"marking_antialiased":true,
		"junction_clearance":JUNCTION_CLEARANCE,"roads":roads.duplicate(),
		"lane_segments":lane_segments.duplicate(),"junctions":junctions.duplicate(),"bridges":bridges.duplicate()}

func marking_width() -> float:
	# A thin un-antialiased world-space line can fall entirely between pixels
	# at fractional camera scales. Keep its coverage stable while panning.
	return maxf(1.0,0.9/view_zoom)

func _draw():
	if catalog.is_empty():
		return
	# All curbs precede all asphalt: no later street paints a curb through a
	# junction. The painted 46-world-unit road surface remains unchanged.
	for road in roads:
		draw_line(road.a,road.b,CURB,CURB_WIDTH)
	for road in roads:
		draw_line(road.a,road.b,ASPHALT,ASPHALT_WIDTH)
	if marking_opacity>0.0:
		var line_width=marking_width()
		var paint=Color(PAINT,0.76*marking_opacity)
		for segment in lane_segments:
			# Endpoints belong to junctions, so dash phase stays fixed on pan.
			draw_dashed_line(segment.a,segment.b,paint,line_width,12.0,true,true)
			if view_zoom>=0.38:
				var edge=Vector2(22.5,0) if segment.vertical else Vector2(0,22.5)
				for side in [-1,1]:
					draw_line(segment.a+edge*side,segment.b+edge*side,Color("#283c3e70"),1.0,true)
	if crossing_opacity>0.0:
		for point in junctions:
			draw_crossing(point)
	for bridge in bridges:
		draw_bridge(bridge)

func draw_crossing(point: Vector2):
	var paint=Color(PAINT,0.86*crossing_opacity)
	var extent=Vector2(float(catalog.width),float(catalog.height))
	for side in [-1,1]:
		# Paint the actual approaches, outside the junction's turning square.
		if point.y+side*38.0>0 and point.y+side*38.0<extent.y:
			for k in range(-15,16,5):
				draw_rect(Rect2(point+Vector2(k-1.5,side*34.0-4.0),Vector2(3.0,8.0)),paint)
		if point.x+side*38.0>0 and point.x+side*38.0<extent.x:
			for k in range(-15,16,5):
				draw_rect(Rect2(point+Vector2(side*34.0-4.0,k-1.5),Vector2(8.0,3.0)),paint)
	# Directional stop lines only become useful at close range.
	if view_zoom>=0.48:
		var width=clampf(0.65/view_zoom,1.0,1.7)
		for side in [-1,1]:
			if point.y+side*43.0>0 and point.y+side*43.0<extent.y:
				draw_line(point+Vector2(side*2,side*43),point+Vector2(side*20,side*43),paint,width,true)
			if point.x+side*43.0>0 and point.x+side*43.0<extent.x:
				draw_line(point+Vector2(side*43,-side*2),point+Vector2(side*43,-side*20),paint,width,true)

func draw_bridge(bridge: Dictionary):
	draw_set_transform(bridge.point,bridge.angle)
	var half=float(bridge.length)/2.0
	draw_rect(Rect2(-half,-28,half*2,56),Color("#243c4350"))
	draw_rect(Rect2(-half,-26,half*2,52),Color("#929e98"))
	draw_rect(Rect2(-half,-22,half*2,44),ASPHALT)
	var rail_width=clampf(0.65/view_zoom,1.2,3.0)
	for side in [-1,1]:
		draw_line(Vector2(-half,side*24),Vector2(half,side*24),Color("#d0d5c7"),rail_width,true)
		if view_zoom>=0.30:
			var x=-half+8.0
			while x<half:
				draw_rect(Rect2(x-1,side*24-2,2,4),Color("#dce0d2"))
				x+=16.0
	if marking_opacity>0:
		draw_dashed_line(Vector2(-half,0),Vector2(half,0),Color(PAINT,marking_opacity*0.76),marking_width(),12.0,true,true)
	draw_set_transform(Vector2.ZERO)
