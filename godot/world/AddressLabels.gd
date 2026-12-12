extends RefCounted
# Screen-space labels belong to real catalog homes, never to guessed street
# axes. They yield to dispatch controls, calls, vehicles and route geometry.
const FONT_SIZE=12
const BIN_SIZE=512.0
var homes_by_id: Dictionary={}
var bins: Dictionary={}
var last_layout: Array=[]

func setup(homes: Array):
	homes_by_id.clear()
	bins.clear()
	for home in homes:
		var id=int(home.id)
		var point=Vector2(float(home.x),float(home.y))
		var parts=String(home.name).trim_prefix("ул. ").split(", ")
		var address=String(home.name)
		var number=String(home.name)
		if parts.size()>=3:
			var block=String(parts[2]).trim_prefix("корп. ")
			address=parts[0]+", "+parts[1]+" · к. "+block
			number=parts[1]+" · к. "+block
		var record={"home_id":id,"anchor_world":point,"address":address,"number":number}
		homes_by_id[id]=record
		var bin=Vector2i(floori(point.x/BIN_SIZE),floori(point.y/BIN_SIZE))
		if not bins.has(bin):
			bins[bin]=[]
		bins[bin].append(id)

func layout(map,occupied: Array,segments: Array,hidden_anchors: Array=[]) -> Array:
	last_layout=[]
	if map.overview or map.zoom<0.20:
		return last_layout
	var bounds=Rect2(Vector2(6,6),Vector2(map.size.x-12,maxf(0.0,map.size.y-map.bottom_occlusion-12)))
	if bounds.size.x<80 or bounds.size.y<40:
		return last_layout
	var owned={}
	var active={}
	for house in map.sim.state.houses:
		owned[int(house.id)]=true
	for call in map.sim.state.calls:
		active[int(call.home)]=true
	var ids: Array=[]
	for id in active:
		ids.append(id)
	for id in owned:
		if not ids.has(id):
			ids.append(id)
	# Neighbouring house numbers only appear in a close-up. A spatial index
	# keeps the per-frame work proportional to visible homes, not all 999.
	if map.zoom>=0.68:
		var half=map.size/(2.0*map.zoom)
		var first=Vector2i(floori((map.center.x-half.x)/BIN_SIZE),floori((map.center.y-half.y)/BIN_SIZE))
		var last=Vector2i(floori((map.center.x+half.x)/BIN_SIZE),floori((map.center.y+half.y)/BIN_SIZE))
		for x in range(first.x,last.x+1):
			for y in range(first.y,last.y+1):
				for id in bins.get(Vector2i(x,y),[]):
					if not ids.has(id):
						ids.append(id)
	var avoid=occupied.duplicate()
	var avoid_lines=segments.duplicate()
	var font=ThemeDB.fallback_font
	var count_owned=0
	for id in ids:
		if not homes_by_id.has(id):
			continue
		var home: Dictionary=homes_by_id[id]
		var anchor: Vector2=map.project(home.anchor_world)
		if not bounds.has_point(anchor):
			continue
		var anchor_hidden=false
		for mask in hidden_anchors:
			if mask.has_point(anchor):
				anchor_hidden=true
				break
		if anchor_hidden:
			continue
		var important=owned.has(id) or active.has(id)
		if last_layout.size()>=8 or (important and count_owned>=4):
			continue
		var label=String(home.address if important else home.number)
		var extent=Vector2(ceilf(font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,FONT_SIZE).x)+14.0,22.0)
		var chosen=Rect2()
		var leader=[]
		for candidate in candidates(anchor,extent,active.has(id)):
			if not fits(candidate,bounds,avoid,avoid_lines):
				continue
			var target=Vector2(clampf(anchor.x,candidate.position.x,candidate.end.x),clampf(anchor.y,candidate.position.y,candidate.end.y))
			var gap=anchor.distance_to(target)
			var start=anchor+(target-anchor).normalized()*(27.0 if active.has(id) else 5.0)
			var has_leader=gap>(29.0 if active.has(id) else 8.0)
			var blocked=false
			if has_leader:
				for obstacle in avoid:
					# The call owns its own address leader's starting point.
					if obstacle.has_point(anchor):
						continue
					if segment_hits_rect(start,target,obstacle.grow(2)):
						blocked=true
						break
			if blocked:
				continue
			chosen=candidate
			if has_leader:
				leader=[start,target]
			break
		if not chosen.has_area():
			continue
		var item={"home_id":id,"text":label,"rect":chosen,"anchor":anchor,"anchor_world":home.anchor_world,
			"owned":owned.has(id),"active":active.has(id),"leader":leader,
			"kind":"call_address" if active.has(id) else ("owned_address" if owned.has(id) else "house_number")}
		last_layout.append(item)
		avoid.append(chosen.grow(5))
		if not leader.is_empty():
			avoid_lines.append(leader)
		if important:
			count_owned+=1
	return last_layout

func candidates(anchor: Vector2,extent: Vector2,active: bool) -> Array[Rect2]:
	# Every option remains near its home; unlike a floating unit chip a house
	# label is hidden when crowded, never sent to another part of the district.
	var side=30.0 if active else 11.0
	var below=30.0 if active else 12.0
	var above=53.0 if active else 12.0
	var offsets=[Vector2(side,-extent.y/2),Vector2(-extent.x/2,below),
		Vector2(-extent.x-side,-extent.y/2),Vector2(-extent.x/2,-extent.y-above),
		Vector2(side,below),Vector2(-extent.x-side,below),
		Vector2(side,-extent.y-above),Vector2(-extent.x-side,-extent.y-above)]
	var result: Array[Rect2]=[]
	for offset in offsets:
		result.append(Rect2(anchor+offset,extent))
	return result

func fits(rect: Rect2,bounds: Rect2,occupied: Array,segments: Array) -> bool:
	if not bounds.encloses(rect):
		return false
	for other in occupied:
		if rect.grow(3).intersects(other):
			return false
	for segment in segments:
		if segment_hits_rect(segment[0],segment[1],rect.grow(4)):
			return false
	return true

static func segment_hits_rect(a: Vector2,b: Vector2,rect: Rect2) -> bool:
	if rect.has_point(a) or rect.has_point(b):
		return true
	var corners=[rect.position,Vector2(rect.end.x,rect.position.y),rect.end,Vector2(rect.position.x,rect.end.y)]
	for i in range(4):
		if Geometry2D.segment_intersects_segment(a,b,corners[i],corners[(i+1)%4])!=null:
			return true
	return false

func draw_labels(map,labels: Array):
	for label in labels:
		if not label.leader.is_empty():
			map.draw_line(label.leader[0],label.leader[1],Color("#122932"),2.0,true)
			map.draw_line(label.leader[0],label.leader[1],Color("#9bbcafb0"),0.8,true)
	for label in labels:
		var background=Color("#132c35ee") if label.owned else Color("#172d34df")
		var color=Color("#dcf1e4") if label.owned else Color("#c8d3ce")
		map.rounded_box(label.rect,background,Color("#77988b80") if label.owned else Color.TRANSPARENT,4)
		map.draw_string(ThemeDB.fallback_font,label.rect.position+Vector2(7,15.5),label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,FONT_SIZE,color)
