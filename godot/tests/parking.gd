extends SceneTree

# Exercise the exact first-shift routes and the renderer's full, rotated atlas
# bounds. These checks are independent of the waypoint-avoidance algorithm.
const Motion = preload("res://world/units/RouteMotion.gd")
const CityMap = preload("res://city_map.gd")
const MIN_INTERVALS = 2000
const MAX_SAMPLE_DISTANCE = 0.25
const BODY_PADDING = 1.0 # Expand both bodies: at least two world units apart.
const CURB_HALF_WIDTH = 26.0
const ASPHALT_HALF_WIDTH = 23.0
const EPSILON = 0.001
const MAX_ANGLE_STEP = 0.2

var failures: Array[String] = []

func check(condition: bool, message: String):
	if not condition:
		failures.append(message)

func vector(point: Array) -> Vector2:
	return Vector2(float(point[0]), float(point[1]))

func model_for(data: Dictionary, crew: Dictionary) -> Dictionary:
	var vehicle: Dictionary = data.initial.vehicles[int(crew.vehicle)]
	for model: Dictionary in data.models:
		if model.id == vehicle.model:
			return model
	return {}

func dimensions(model: Dictionary) -> Vector2:
	var source: Array = model.art.rect
	var body_length: float = float(model.length) * CityMap.MAP_VEHICLE_SCALE
	return Vector2(body_length * float(source[2]) / float(source[3]), body_length)

func body_polygon(point: Vector2, angle: float, size: Vector2, padding: float = 0.0) -> PackedVector2Array:
	var half_size: Vector2 = size / 2.0 + Vector2.ONE * padding
	var heading: float = angle + PI / 2.0 # Same top-down atlas transform as draw_unit.
	var result = PackedVector2Array()
	for local: Vector2 in [Vector2(-half_size.x, -half_size.y), Vector2(half_size.x, -half_size.y), Vector2(half_size.x, half_size.y), Vector2(-half_size.x, half_size.y)]:
		result.append(point + local.rotated(heading))
	return result

# Positive means disjoint; negative is penetration along the least-overlapping
# separating axis. Include both rectangles' axes, not axis-aligned bounds.
func sat_separation(a: PackedVector2Array, b: PackedVector2Array) -> float:
	var separation: float = -INF
	for polygon: PackedVector2Array in [a, b]:
		for i in range(2):
			var edge: Vector2 = polygon[i + 1] - polygon[i]
			var axis: Vector2 = Vector2(-edge.y, edge.x).normalized()
			var a_min: float = INF
			var a_max: float = -INF
			var b_min: float = INF
			var b_max: float = -INF
			for point: Vector2 in a:
				var projection: float = point.dot(axis)
				a_min = minf(a_min, projection)
				a_max = maxf(a_max, projection)
			for point: Vector2 in b:
				var projection: float = point.dot(axis)
				b_min = minf(b_min, projection)
				b_max = maxf(b_max, projection)
			separation = maxf(separation, maxf(b_min - a_max, a_min - b_max))
	return separation

func segment_distance(point: Vector2, a: Vector2, b: Vector2) -> float:
	var edge: Vector2 = b - a
	var t: float = clampf((point - a).dot(edge) / maxf(edge.length_squared(), 0.000001), 0.0, 1.0)
	return point.distance_to(a + edge * t)

# Exact Euclidean distance between the unpadded rectangular bodies, so the
# reported clearance is not confused with an SAT projection or center gap.
func body_distance(a: PackedVector2Array, b: PackedVector2Array) -> float:
	if sat_separation(a, b) <= 0.0:
		return 0.0
	var nearest: float = INF
	for i in range(4):
		for j in range(4):
			nearest = minf(nearest, segment_distance(a[i], b[j], b[(j + 1) % 4]))
			nearest = minf(nearest, segment_distance(b[i], a[j], a[(j + 1) % 4]))
	return nearest

func axis_distance(value: float, spacing: float, offset: float = 0.0) -> float:
	var nearest: float = roundf((value - offset) / spacing) * spacing + offset
	return absf(value - nearest)

# Union of the authored straight road strips: x=708*k, y=874*k,
# and y=874*k+434. Intersections are a union, never a diagonal shortcut.
func road_distance(point: Vector2) -> float:
	return minf(axis_distance(point.x, 708.0), minf(axis_distance(point.y, 874.0), axis_distance(point.y, 874.0, 434.0)))

func location(progress: float, point: Vector2, extra: Dictionary = {}) -> Dictionary:
	var result: Dictionary = {"progress": progress, "point": [point.x, point.y]}
	result.merge(extra)
	return result

func check_route(data: Dictionary, call: Dictionary, crew: Dictionary, direction: String, parked: Array, bays: PackedVector2Array) -> Dictionary:
	var label: String = "B%d %s call%d" % [int(crew.id) + 1, direction, int(call.id)]
	var source: Array = call[direction]
	var original: String = JSON.stringify(source)
	var presented: Array = Motion.with_parking_clearance(source, bays)
	var curve: Dictionary = Motion.bake_road(source, bays)
	var source_start: Vector2 = vector(source[0])
	var source_end: Vector2 = vector(source[-1])
	var start_pose: Dictionary = Motion.pose(curve, 0.0)
	var end_pose: Dictionary = Motion.pose(curve, 1.0)
	check(JSON.stringify(source) == original, label + ": changed the source route")
	check(vector(presented[0]).is_equal_approx(source_start) and vector(presented[-1]).is_equal_approx(source_end), label + ": changed waypoint endpoints")
	check(start_pose.point.distance_to(source_start) <= EPSILON and end_pose.point.distance_to(source_end) <= EPSILON, label + ": changed baked endpoints")
	if bays.has(source_start):
		check(absf(angle_difference(float(start_pose.angle), -PI / 2.0)) <= 0.000001, label + ": initial parking heading changed")
	if bays.has(source_end):
		check(absf(angle_difference(float(end_pose.angle), -PI / 2.0)) <= 0.000001, label + ": final parking heading changed")
	check(float(curve.length) > 0.0, label + ": empty curve")
	var size: Vector2 = dimensions(model_for(data, crew))
	var intervals: int = maxi(MIN_INTERVALS, int(ceil(float(curve.length) / MAX_SAMPLE_DISTANCE)))
	var arc_step: float = float(curve.length) / intervals
	var own_bay: Vector2 = vector(crew.point)
	# Asphalt-only measurement excludes just the end parking connector and the
	# distance needed for the full body to clear it. The 26-unit curb check and
	# collision test still include EVERY sample, including both endpoints.
	var start_parking_span: float = source_start.distance_to(vector(source[1])) + size.length() / 2.0 if source_start.distance_to(own_bay) <= EPSILON else 0.0
	var end_parking_span: float = source_end.distance_to(vector(source[-2])) + size.length() / 2.0 if source_end.distance_to(own_bay) <= EPSILON else 0.0
	var min_body_gap: float = INF
	var min_expanded_gap: float = INF
	var min_curb_margin: float = INF
	var min_asphalt_margin: float = INF
	var nearest_body: Dictionary = {}
	var worst_expanded: Dictionary = {}
	var worst_curb: Dictionary = {}
	var worst_asphalt: Dictionary = {}
	var collisions: int = 0
	var curb_outside: int = 0
	var asphalt_outside: int = 0
	var asphalt_samples: int = 0
	var max_position_step: float = 0.0
	var max_angle_step: float = 0.0
	var worst_heading_step: Dictionary = {}
	var previous: Dictionary = start_pose
	for i in range(intervals + 1):
		var progress: float = float(i) / intervals
		var pose: Dictionary = Motion.pose(curve, progress)
		var point: Vector2 = pose.point
		var angle: float = float(pose.angle)
		if not point.is_finite() or not is_finite(angle):
			check(false, label + ": non-finite pose at " + str(progress))
			break
		if i > 0:
			max_position_step = maxf(max_position_step, point.distance_to(previous.point))
			var heading_step: float = absf(angle_difference(float(previous.angle), angle))
			if heading_step > max_angle_step:
				max_angle_step = heading_step
				worst_heading_step = location(progress, point, {"previous_heading": previous.angle, "heading": angle, "arc_to_end": float(curve.length) * (1.0 - progress)})
		previous = pose
		var body: PackedVector2Array = body_polygon(point, angle, size)
		var expanded: PackedVector2Array = body_polygon(point, angle, size, BODY_PADDING)
		for other: Dictionary in parked:
			if int(other.id) == int(crew.id):
				continue
			var expanded_gap: float = sat_separation(expanded, other.expanded)
			if expanded_gap < min_expanded_gap:
				min_expanded_gap = expanded_gap
				worst_expanded = location(progress, point, {"other": int(other.id) + 1, "heading": angle})
			if expanded_gap < -EPSILON:
				collisions += 1
			# Circumscribed-circle bound avoids needless exact distance work far
			# from a parked body, without skipping any overlap tests above.
			var lower_bound: float = point.distance_to(other.point) - size.length() / 2.0 - float(other.radius)
			if lower_bound < min_body_gap:
				var gap: float = body_distance(body, other.body)
				if gap < min_body_gap:
					min_body_gap = gap
					nearest_body = location(progress, point, {"other": int(other.id) + 1})
		var traveled: float = float(curve.length) * progress
		var asphalt_scope: bool = (start_parking_span == 0.0 or traveled > start_parking_span) and (end_parking_span == 0.0 or float(curve.length) - traveled > end_parking_span)
		if asphalt_scope:
			asphalt_samples += 1
		for corner_index in range(body.size()):
			var corner: Vector2 = body[corner_index]
			var distance: float = road_distance(corner)
			var curb_margin: float = CURB_HALF_WIDTH - distance
			if curb_margin < min_curb_margin:
				min_curb_margin = curb_margin
				worst_curb = location(progress, point, {"corner": [corner.x, corner.y], "heading": angle})
			if curb_margin < -EPSILON:
				curb_outside += 1
			if asphalt_scope:
				var asphalt_margin: float = ASPHALT_HALF_WIDTH - distance
				if asphalt_margin < min_asphalt_margin:
					min_asphalt_margin = asphalt_margin
					worst_asphalt = location(progress, point, {"corner": [corner.x, corner.y], "heading": angle})
				if asphalt_margin < -EPSILON:
					asphalt_outside += 1
	check(max_position_step <= arc_step + EPSILON, label + ": discontinuous center motion")
	check(max_angle_step <= MAX_ANGLE_STEP, label + ": discontinuous heading (" + str(max_angle_step) + " rad/sample); " + JSON.stringify(worst_heading_step))
	check(collisions == 0, label + ": padded bodies overlap; min SAT clearance " + str(min_expanded_gap) + ", raw body gap " + str(min_body_gap) + "; " + JSON.stringify(worst_expanded))
	check(curb_outside == 0, label + ": full body leaves road/curb; min margin " + str(min_curb_margin) + "; " + JSON.stringify(worst_curb))
	check(asphalt_samples > 0, label + ": no non-parking asphalt samples")
	# Asphalt margin is reported independently; the strict road containment
	# gate above includes the authored curb, as requested.
	var summary: Dictionary = {
		"route": label, "samples": intervals + 1, "source_unchanged": JSON.stringify(source) == original,
		"body_size": [size.x, size.y], "curve_length": curve.length,
		"endpoint_headings": [start_pose.angle, end_pose.angle],
		"max_position_step": max_position_step, "max_angle_step": max_angle_step,
		"worst_heading_step": worst_heading_step,
		"min_body_gap": min_body_gap, "nearest_body": nearest_body,
		"min_expanded_sat_gap": min_expanded_gap, "overlap_samples": collisions,
		"curb26_min_margin": min_curb_margin, "curb26_outside_corners": curb_outside, "curb26_worst": worst_curb,
		"asphalt23_min_margin": min_asphalt_margin, "asphalt23_outside_corners": asphalt_outside, "asphalt23_worst": worst_asphalt,
		"asphalt_samples": asphalt_samples, "parking_excluded_arc": [start_parking_span, end_parking_span]
	}
	print("PARKING ROUTE ", JSON.stringify(summary))
	return summary

func _initialize():
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/first_shift.json"))
	if not parsed is Dictionary:
		push_error("PARKING: cannot read the real first-shift catalog")
		quit(1)
		return
	var data: Dictionary = parsed
	var bays = PackedVector2Array()
	var parked: Array = []
	for crew: Dictionary in data.initial.crews:
		var model: Dictionary = model_for(data, crew)
		if model.is_empty() or str(model.art.kind) != "topdown":
			push_error("PARKING: initial crew must use its real top-down vehicle model")
			quit(1)
			return
		var size: Vector2 = dimensions(model)
		var point: Vector2 = vector(crew.point)
		bays.append(point)
		# city_map.pose renders an idle crew facing north.
		parked.append({"id": int(crew.id), "point": point, "radius": size.length() / 2.0, "body": body_polygon(point, -PI / 2.0, size), "expanded": body_polygon(point, -PI / 2.0, size, BODY_PADDING)})
	var route_count: int = 0
	var sample_count: int = 0
	var services: Dictionary = {}
	var global_body_gap: float = INF
	var global_curb_margin: float = INF
	var global_asphalt_margin: float = INF
	for call: Dictionary in data.plan:
		var matching: Array = data.initial.crews.filter(func(crew: Dictionary): return int(crew.service) == int(call.service))
		check(matching.size() == 1, "PARKING: each first-shift call must select exactly its actual crew")
		if matching.size() != 1:
			continue
		var crew: Dictionary = matching[0]
		services[int(crew.service)] = true
		for direction: String in ["out", "back"]:
			var result: Dictionary = check_route(data, call, crew, direction, parked, bays)
			route_count += 1
			sample_count += int(result.samples)
			global_body_gap = minf(global_body_gap, float(result.min_body_gap))
			global_curb_margin = minf(global_curb_margin, float(result.curb26_min_margin))
			global_asphalt_margin = minf(global_asphalt_margin, float(result.asphalt23_min_margin))
	check(route_count == 6 and services.size() == 3, "PARKING: coverage must include out/back for all three real crews")
	print("NATIVE PARKING: routes=", route_count, " samples=", sample_count, " minimum_body_gap=", global_body_gap, " curb26_margin=", global_curb_margin, " asphalt23_nonparking_margin=", global_asphalt_margin, " failures=", failures.size())
	for failure: String in failures:
		push_error(failure)
	quit(0 if failures.is_empty() else 1)
