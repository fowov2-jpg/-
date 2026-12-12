extends RefCounted
# Original road paths and times are authoritative. Only presentation is rounded
# within 14 world units of the existing junctions, as in web/vehicle-motion.js.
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
	return {"point":p,"angle":tangent.angle() if tangent.length_squared()>0.00001 else -PI/2}
static func tail(curve: Dictionary,progress: float) -> PackedVector2Array:
	var d: float=curve.length*clampf(progress,0.0,1.0)
	var result=PackedVector2Array([point_at(curve,d)])
	for i in range(1,curve.points.size()):
		if curve.lengths[i]>d+0.001:
			result.append(curve.points[i])
	return result
