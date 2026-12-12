extends RefCounted
# Original road paths and times are authoritative. Only presentation is rounded
# within 14 world units of the existing junctions, as in web/vehicle-motion.js.
static func with_parking_clearance(path: Array, bays: PackedVector2Array) -> Array:
	# Preserve the source endpoints and road axes. On long straight sections,
	# pass the original curbside bays within the same 46-unit-wide road.
	# These presentation waypoints never enter the simulation's route or ETA.
	if path.size()<2 or bays.is_empty():
		return path
	var result: Array=[path[0]]
	for i in range(1,path.size()):
		var a=Vector2(float(path[i-1][0]),float(path[i-1][1]))
		var b=Vector2(float(path[i][0]),float(path[i][1]))
		var distance=a.distance_to(b)
		var direction=(b-a).normalized()
		var normal=Vector2(-direction.y,direction.x)
		var passes: Array=[]
		# Only the authored straight road sections, never junctions or bay exits.
		if distance>188 and (absf(direction.x)<0.001 or absf(direction.y)<0.001):
			for bay in bays:
				var along=(bay-a).dot(direction)
				var across=(bay-a).dot(normal)
				if along>94 and along<distance-94 and absf(across)>=10 and absf(across)<=18:
					passes.append({"start":along-94,"end":along+94,"side":-signf(across)})
		passes.sort_custom(func(left,right): return left.start<right.start)
		var merged: Array=[]
		for pass_by in passes:
			if not merged.is_empty() and merged[-1].side==pass_by.side and pass_by.start<=merged[-1].end:
				merged[-1].end=maxf(merged[-1].end,pass_by.end)
			else:
				merged.append(pass_by.duplicate())
		for pass_by in merged:
			for step in [[pass_by.start,0.0],[pass_by.start+50,10.0],[pass_by.end-50,10.0],[pass_by.end,0.0]]:
				var point=a+direction*float(step[0])+normal*(float(step[1])*float(pass_by.side))
				result.append([point.x,point.y])
		result.append(path[i])
	return result

static func bake_road(path: Array, bays: PackedVector2Array) -> Dictionary:
	var curve=bake(with_parking_clearance(path,bays))
	# A short curb connector describes translation, not a 90-degree rotation of
	# the whole vehicle. Blend the body back into its original parked heading.
	if not path.is_empty():
		var first=Vector2(float(path[0][0]),float(path[0][1]))
		var last=Vector2(float(path[-1][0]),float(path[-1][1]))
		if bays.has(first):
			curve.start_heading=-PI/2
		if bays.has(last):
			curve.end_heading=-PI/2
			var before=Vector2(float(path[-2][0]),float(path[-2][1])) if path.size()>1 else last+Vector2.DOWN
			curve.end_turn_direction=signf(angle_difference(float(curve.end_heading),(last-before).angle()))
	return curve

static func bake(path: Array) -> Dictionary:
	var raw=PackedVector2Array()
	for p in path:
		var v=Vector2(float(p[0]),float(p[1]))
		if raw.is_empty() or raw[-1].distance_to(v)>0.001:
			raw.append(v)
	var points=PackedVector2Array()
	if raw.is_empty():
		raw.append(Vector2.ZERO)
	points.append(raw[0])
	for i in range(1,raw.size()-1):
		var a=raw[i-1]
		var b=raw[i]
		var c=raw[i+1]
		var u=(b-a).normalized()
		var v=(c-b).normalized()
		if absf(u.cross(v))<0.001:
			points.append(b)
			continue
		var r=minf(14.0,minf(a.distance_to(b),b.distance_to(c))/3.0)
		var p=b-u*r
		var q=b+v*r
		points.append(p)
		for k in range(1,13):
			var t=k/12.0
			points.append(p*(1.0-t)*(1.0-t)+b*(2.0*t*(1.0-t))+q*t*t)
	if raw.size()>1:
		points.append(raw[-1])
	var lengths: Array[float]=[0.0]
	var total=0.0
	for i in range(1,points.size()):
		total+=points[i-1].distance_to(points[i])
		lengths.append(total)
	return {"points":points,"lengths":lengths,"length":total}
static func point_at(curve: Dictionary,distance: float) -> Vector2:
	var pts: PackedVector2Array=curve.points
	var at=clampf(distance,0.0,curve.length)
	for i in range(1,pts.size()):
		if at<=curve.lengths[i]:
			var span: float=curve.lengths[i]-curve.lengths[i-1]
			return pts[i-1].lerp(pts[i],(at-curve.lengths[i-1])/maxf(span,0.0001))
	return pts[-1]
static func pose(curve: Dictionary,progress: float) -> Dictionary:
	var length: float=curve.length
	var d=length*clampf(progress,0.0,1.0)
	var p=point_at(curve,d)
	var tangent=point_at(curve,d+1.5)-point_at(curve,d-1.5)
	var angle=tangent.angle() if tangent.length_squared()>0.00001 else -PI/2
	if curve.has("start_heading"):
		angle=lerp_angle(float(curve.start_heading),angle,smoothstep(0.0,30.0,d))
	if curve.has("end_heading"):
		var heading=float(curve.end_heading)
		var difference=angle_difference(heading,angle)
		# Keep one turning direction when the approach is exactly opposite to
		# the parked heading; float noise around PI must not flip the whole body.
		if curve.end_turn_direction>=0 and difference<-PI/2:
			difference+=TAU
		elif curve.end_turn_direction<0 and difference>PI/2:
			difference-=TAU
		angle=heading+difference*smoothstep(0.0,30.0,length-d)
	return {"point":p,"angle":angle}
static func tail(curve: Dictionary,progress: float) -> PackedVector2Array:
	var d: float=curve.length*clampf(progress,0.0,1.0)
	var result=PackedVector2Array([point_at(curve,d)])
	for i in range(1,curve.points.size()):
		if curve.lengths[i]>d+0.001:
			result.append(curve.points[i])
	return result
