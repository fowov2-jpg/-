extends SceneTree
const Shift=preload("res://simulation/ShiftSimulation.gd")
const Catalog=preload("res://data/GameCatalog.gd")
const SAVE="user://parity-native-test.json"
var failures: Array[String]=[]
func check(condition: bool,message: String):
	if not condition:
		failures.append(message)
func axis(value: float,step: float,offsets: Array) -> bool:
	for n in offsets:
		if absf(fposmod(value,step)-float(n))<.01:
			return true
	return false
func route_ok(path: Array) -> bool:
	if path.is_empty():
		return false
	for i in range(1,path.size()):
		var p=Vector2(path[i-1][0],path[i-1][1])
		var q=Vector2(path[i][0],path[i][1])
		if absf(p.x-q.x)>.01 and absf(p.y-q.y)>.01:
			return false
		if p.distance_to(q)<=22.0 and (i==1 or i==path.size()-1):
			continue
		if absf(p.x-q.x)<.01:
			if not axis(p.x,1416,[0,708]):
				return false
		elif not axis(p.y,874,[0,434]):
			return false
	return true
# Godot JSON restores integers as floating-point numbers. Compare the
# semantic tree, not its serialized formatting; preserve sub-cent precision.
func equal_value(a,b) -> bool:
	var ta=typeof(a)
	var tb=typeof(b)
	if ta in [TYPE_INT,TYPE_FLOAT] and tb in [TYPE_INT,TYPE_FLOAT]:
		return absf(float(a)-float(b))<=0.00000001
	if ta!=tb:
		return false
	if a is Dictionary:
		if a.size()!=b.size():
			return false
		for k in a:
			if not b.has(k) or not equal_value(a[k],b[k]):
				return false
		return true
	if a is Array:
		if a.size()!=b.size():
			return false
		for i in range(a.size()):
			if not equal_value(a[i],b[i]):
				return false
		return true
	return a==b
func equal_state(a: Dictionary,b: Dictionary) -> bool:
	return equal_value(a,b)
func roundtrip(sim,data) -> bool:
	if not sim.save_game(SAVE):
		return false
	var loaded=Shift.new(data)
	return loaded.restore(SAVE) and equal_state(loaded.state,sim.state)
func _initialize():
	var data=Catalog.load_catalog()
	if data.is_empty():
		quit(1)
		return
	for call in data.plan:
		check(route_ok(call.out),"Invalid outbound "+str(call.id))
		check(route_ok(call.back),"Invalid return "+str(call.id))
		var bay=data.initial.crews[int(call.service)].point
		check(call.out[0]==bay and call.back[-1]==bay,"Parking endpoint changed")
	var sim=Shift.new(data)
	sim.begin()
	var raw=JSON.stringify(sim.state)
	check(not sim.dispatch(0),"Wrong specialization accepted")
	check(JSON.stringify(sim.state)==raw,"Rejected assignment changed state")
	check(sim.dispatch(1),"Correct crew not dispatched")
	sim.tick()
	check(roundtrip(sim,data),"Save while en route lost state")
	var loaded=Shift.new(data)
	check(loaded.restore(SAVE),"Save restore failed")
	var saw_inspection=false
	var saw_repair=false
	var saw_return=false
	while sim.state.minute<480:
		if not sim.state.calls.is_empty() and sim.state.calls[0].status=="new":
			var id=int(sim.state.calls[0].service)
			check(sim.dispatch(id)==loaded.dispatch(id),"Assignment diverged after restore")
		sim.tick()
		loaded.tick()
		if not equal_state(sim.state,loaded.state):
			if not failures.any(func(msg):return msg.begins_with("Replay diverged")):
				for key in sim.state:
					if not equal_value(sim.state[key],loaded.state.get(key)):
						print("Replay difference in ",key,": ",JSON.stringify(sim.state[key])," / ",JSON.stringify(loaded.state.get(key)))
				failures.append("Replay diverged at minute "+str(sim.state.minute))
		if not saw_inspection and not sim.state.calls.is_empty() and sim.state.calls[0].status=="inspection":
			saw_inspection=true
			check(roundtrip(sim,data),"Save during inspection lost state")
		if not saw_repair and not sim.state.calls.is_empty() and sim.state.calls[0].status=="repair":
			saw_repair=true
			check(roundtrip(sim,data),"Save during repair lost state")
		if not saw_return and sim.state.crews.any(func(cr):return cr.status=="returning"):
			saw_return=true
			check(roundtrip(sim,data),"Save on return trip lost state")
	check(saw_inspection and saw_repair and saw_return,"Missing inspection, repair or return phase")
	check(sim.state.money==data.reference.money and sim.state.points==data.reference.points,"Corrected v9 reference balance mismatch")
	check(sim.state.results.size()==3 and sim.state.results.all(func(r):return r.success and not r.late),"First shift did not complete")
	var prior=JSON.stringify(loaded.state)
	var bad=FileAccess.open(SAVE,FileAccess.WRITE)
	bad.store_string('{"schema":99}')
	bad.close()
	check(not loaded.restore(SAVE),"Invalid version accepted")
	check(JSON.stringify(loaded.state)==prior,"Invalid save replaced current progress")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	if not failures.is_empty():
		for error in failures:
			push_error(error)
		quit(1)
		return
	print("NATIVE PARITY: road geometry, 480-minute deterministic replay, en-route/inspection/repair/return saves, rejected input and invalid save rejection")
	quit(0)
