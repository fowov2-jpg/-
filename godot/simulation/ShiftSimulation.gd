extends RefCounted
# Initial native slice. No JavaScript runs on the device.
var catalog: Dictionary
var state: Dictionary
const SAVE_PATH = "user://native-first-shift.json"
func _init(data: Dictionary):
	catalog = data
	reset()
func reset():
	var initial: Dictionary = catalog.initial
	state = {"schema":1,"minute":0,"phase":"prep","money":initial.money,"stock":initial.stock.duplicate(true),"crews":initial.crews.duplicate(true),"vehicles":initial.vehicles.duplicate(true),"employees":initial.employees.duplicate(true),"houses":initial.operations.houses.duplicate(true),"calls":[],"cursor":0,"results":[],"points":0,"next_admission":0}
func begin():
	if state.phase != "prep":
		return
	state.phase = "active"
	state.money += catalog.contracts
	admit()
func admit():
	if state.cursor >= catalog.plan.size() or state.calls.size() > 0 or state.minute > 370 or state.minute < state.next_admission:
		return
	var spec: Dictionary = catalog.plan[int(state.cursor)]
	if state.minute < spec.minute:
		return
	var cr: Dictionary = state.crews[int(spec.service)]
	if cr.status != "idle" or state.stock[int(spec.service)] < spec.quantity:
		return
	var call = spec.duplicate(true)
	call["status"] = "new"
	call["due"] = state.minute + spec.deadline
	call["damage"] = 0.0
	call["remaining"] = 0
	call["total"] = 0
	state.calls.append(call)
	state.cursor += 1
	state.next_admission = state.minute + 70
func reason(crew_id: int) -> String:
	if state.phase != "active" or state.calls.is_empty():
		return "Нет активной заявки"
	if crew_id < 0 or crew_id >= state.crews.size():
		return "Выберите бригаду"
	var call: Dictionary = state.calls[0]
	var cr: Dictionary = state.crews[crew_id]
	var v: Dictionary = state.vehicles[int(cr.vehicle)]
	if call.status != "new" or cr.status != "idle":
		return "Бригада или заявка занята"
	if cr.service != call.service:
		return "Нужна другая специализация"
	if state.stock[crew_id] < call.quantity:
		return "Недостаточно материалов"
	if v.fuel < call.fuel or v.condition < 20:
		return "Машина не готова к выезду"
	for id in cr.members:
		if state.employees[int(id)].fatigue > 90:
			return "Бригаде нужен отдых"
	return ""
func dispatch(crew_id: int) -> bool:
	if reason(crew_id) != "":
		return false
	var c: Dictionary = state.calls[0]
	var cr: Dictionary = state.crews[crew_id]
	c.total = c.travel + (c.rush if state.minute < 90 or state.minute > 390 else 0)
	c.remaining = c.total
	c.status = "travel"
	cr.status = "travel"
	state.vehicles[int(cr.vehicle)].fuel -= c.fuel
	return true
func complete(c: Dictionary, success: bool):
	var service: int = int(c.service)
	var cr: Dictionary = state.crews[service]
	var late: bool = state.minute > c.due
	var damage: int = roundi(c.damage * 380.0)
	state.money += (c.reward if success else 0) - damage
	for house in state.houses:
		if house.id == c.home:
			house[c.system] = clampf(house[c.system]+(9 if success else -12)-roundi(c.damage/6.0),0,100)
			var delta: int = ((-2 if late else 2)-floori(c.damage/12.0)) if success else -9
			house.trust = clampf(house.trust+delta,0,100)
	if success:
		state.points += 3 if late else 4+2*c.priority
	state.results.append({"id":c.id,"title":c.title,"success":success,"late":late,"damage":damage})
	if cr.status != "idle":
		var path: Array = c.back
		# The partial first-shift port only supports normal return from an arrived job.
		# For an en-route failure, truncate the outbound path at actual progress.
		if cr.status == "travel":
			path = reverse_travel(c.out,1.0-float(c.remaining)/maxf(1.0,c.total))
		cr["return_path"] = path
		cr["return_total"] = c.return_minutes+(c.return_rush if state.minute < 90 or state.minute > 390 else 0)
		cr["return_remaining"] = cr.return_total
		cr.status = "returning"
		state.vehicles[int(cr.vehicle)].condition = max(0,state.vehicles[int(cr.vehicle)].condition-2)
		for id in cr.members:
			state.employees[int(id)].fatigue = min(100,state.employees[int(id)].fatigue+10)
	state.calls.clear()
func reverse_travel(route: Array,progress: float) -> Array:
	var distance=0.0
	for i in range(1,route.size()):
		distance+=Vector2(route[i][0],route[i][1]).distance_to(Vector2(route[i-1][0],route[i-1][1]))
	var remain=distance*clampf(progress,0,1)
	var visited: Array=[route[0]]
	for i in range(1,route.size()):
		var a=Vector2(route[i-1][0],route[i-1][1])
		var b=Vector2(route[i][0],route[i][1])
		var d=a.distance_to(b)
		if d>0 and remain<d:
			var p=a.lerp(b,remain/d)
			visited.append([p.x,p.y])
			break
		visited.append(route[i])
		remain-=d
	visited.reverse()
	return visited
func tick():
	if state.phase != "active":
		return
	state.minute += 1
	for cr in state.crews:
		if cr.status == "returning":
			cr.return_remaining -= 1
			if cr.return_remaining <= 0:
				cr.status = "idle"
				cr.erase("return_path")
	if not state.calls.is_empty():
		var c: Dictionary = state.calls[0]
		c.damage += c.damage_rate
		if c.status == "travel":
			c.remaining -= 1
			if c.remaining <= 0:
				c.status = "repair"
				state.crews[int(c.service)].status = "repair"
				c.total = c.work_minutes
				c.remaining = c.total
				state.stock[int(c.service)] -= c.quantity
		elif c.status == "repair":
			c.remaining -= 1
			if c.remaining <= 0:
				complete(c,true)
		if not state.calls.is_empty() and (state.minute > c.due+150 or c.damage >= 100):
			complete(c,false)
	admit()
	if state.minute >= 480:
		state.money -= catalog.expenses
		if not state.results.is_empty() and state.calls.is_empty() and state.results.all(func(r): return r.success):
			state.points += 8
		if not state.results.is_empty() and state.calls.is_empty() and state.results.all(func(r): return r.success and not r.late):
			state.money += catalog.reliable_reward.cash
			state.points += catalog.reliable_reward.points
		state.phase = "report"
func save_game(path: String=SAVE_PATH) -> bool:
	var file = FileAccess.open(path+".tmp",FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(state,"",true,true))
	file.close()
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(path+".tmp"),ProjectSettings.globalize_path(path)) == OK
func restore(path: String=SAVE_PATH) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not parsed is Dictionary or parsed.get("schema") != 1:
		return false
	for key in state.keys():
		if not parsed.has(key):
			return false
	if not parsed.crews is Array or parsed.crews.size()!=3 or not parsed.vehicles is Array or parsed.vehicles.size()!=3 or not parsed.calls is Array or parsed.calls.size()>1 or not parsed.phase in ["prep","active","report"]:
		return false
	state = parsed
	return true

# Same prices and capacity limits as the original campaign. No save schema change.
func supply_cost(service: int) -> int:
	return [1400,1100,1800][service]*20
func procure(service: int) -> bool:
	if state.phase!="prep" or service<0 or service>2 or state.stock[service]>180 or state.money<supply_cost(service):
		return false
	state.money-=supply_cost(service)
	state.stock[service]+=20
	return true
func maintenance_cost(id: int) -> int:
	var v=state.vehicles[id]
	if v.fuel==100 and v.condition==100:
		return 0
	return 750+ceili((100-v.fuel)*35+(100-v.condition)*100)
func maintain(id: int) -> bool:
	if state.phase!="prep" or id<0 or id>=state.vehicles.size() or state.crews[id].status!="idle":
		return false
	var cost=maintenance_cost(id)
	if cost<=0 or state.money<cost:
		return false
	state.money-=cost
	state.vehicles[id].fuel=100
	state.vehicles[id].condition=100
	return true
