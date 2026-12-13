extends "res://simulation/ShiftSimulation.gd"

var first_plan=[]
var original_world={}
var loaded_region=0
var handoff=false

func _init(data:Dictionary):
	first_plan=data.plan.duplicate(true)
	for key in ["homes","layouts","bridges","routes"]:
		original_world[key]=data[key]
	super(data)

func reset():
	super.reset()
	state.merge(defaults())
	state.schema=2
	rebuild()

func defaults():
	return {"day":1,"region":0,"district":0,"areas":[[{"shifts":0,"points":0,"houses":[]}]],
		"spent":0,"earned_before":0,"completed":0,"streak":0,"goals":[],"bonus":0,
		"assistant":false,"reserved":[],"care":false,"lost":false,"history":[]}

func group():
	return catalog.areas[int(state.region)].groups[int(state.district)]

func record():
	return state.areas[int(state.region)][int(state.district)]

func trust():
	var n=0.0
	for h in state.houses:
		n+=h.trust
	return roundi(n/maxi(1,state.houses.size()))

func balance():
	return int(state.points-state.spent)

func limit():
	return mini(group().capacity,3+3*floori(record().points/20.0))

func district_price():
	return 80+20*(state.areas[int(state.region)].size()-1)

func area_price():
	return 300+75*(state.areas.size()-1)

func region_shifts():
	var total=0
	for d in state.areas[int(state.region)]:
		total+=d.shifts
	return total

func can_move():
	return state.phase=="prep" and state.calls.is_empty() and not state.lost

func can_expand(area):
	if not can_move() or trust()<65:
		return false
	var count=state.areas[int(state.region)].size()
	if area:
		return state.region==state.areas.size()-1 and state.areas.size()<20 and count>=3 and region_shifts()>=6 and balance()>=area_price()
	return count<17 and record().shifts>=2 and balance()>=district_price() and state.money>=115000

func expand(area):
	if not can_expand(area):
		return false
	var fresh={"shifts":0,"points":0,"houses":[]}
	if area:
		state.spent+=area_price()
		state.money+=150000
		state.areas.append([fresh])
		return move(state.areas.size()-1,0)
	state.spent+=district_price()
	state.money-=90000
	state.areas[int(state.region)].append(fresh)
	return move(state.region,state.areas[int(state.region)].size()-1)

func move(region:int,district:int):
	if not can_move() or region<0 or region>=state.areas.size() or district<0 or district>=state.areas[region].size():
		return false
	if not load_world(region):
		return false
	record().houses=state.houses
	state.region=region
	state.district=district
	state.houses=record().houses
	record().houses=[]
	if state.houses.is_empty():
		for i in range(3):
			add_house()
	rebuild()
	return true

func add_house():
	for id in group().ids:
		if not state.houses.any(func(h):return h.id==id):
			var h=catalog.initial.operations.houses[state.houses.size()%3].duplicate(true)
			h.id=id
			h.region=state.region
			h.since=state.day
			state.houses.append(h)
			return

func contract():
	if state.phase!="prep" or record().shifts<1 or trust()<65 or state.money<65000 or state.houses.size()>=limit():
		return false
	state.money-=65000
	add_house()
	rebuild()
	return true

func model_of(v):
	return catalog.models.filter(func(m):return m.id==v.model)[0]

func load_world(region:int):
	if region==loaded_region:
		return true
	var world=original_world
	if region!=0:
		var path="res://data/region-%d.json" % region
		if not FileAccess.file_exists(path):
			return false
		world=JSON.parse_string(FileAccess.get_file_as_string(path))
		if not world is Dictionary or not world.has_all(original_world.keys()):
			return false
	catalog.merge(world,true)
	loaded_region=region
	return true

func rebuild():
	load_world(int(state.region))
	catalog.weather=catalog.weathers[(int(state.day)-1)%catalog.weathers.size()]
	catalog.contracts=0
	catalog.expenses=4500+1800*state.region+int(state.assistant)*2500
	for p in state.employees:
		catalog.expenses+=1000+300*p.level
	for v in state.vehicles:
		catalog.expenses+=model_of(v).upkeep
	for i in range(state.houses.size()):
		var h=state.houses[i]
		catalog.contracts+=h.rate
		if i>=3:
			catalog.expenses+=roundi(h.rate*0.65)
	for a in state.areas:
		for d in a:
			for h in d.houses:
				catalog.contracts+=h.rate
				catalog.expenses+=roundi(h.rate*0.92)
	catalog.plan=first_plan.duplicate(true)
	if state.day==1:
		return
	catalog.plan=[]
	var kinds=catalog.secondShift if state.day==2 else catalog.areas[int(state.region)].patterns[int(state.day+state.district)%3]
	var count=5 if state.day==2 else mini(10,6+floori(maxi(0,state.houses.size()-4)/16.0)+mini(2,state.region))
	for i in range(count):
		var kind=kinds[i]
		var home=state.houses[i%state.houses.size()]
		var c=job(kind,home,0)
		c.minute=roundi(i*335.0/(count-1))
		c.id=int(state.day)*100+i
		c.phone=i==0 or c.priority==3 or kind in ["leak","heating"]
		catalog.plan.append(c)

func job(kind,home,index):
	var def=catalog.scenarios[kind]
	var part=def.work[index]
	var site=catalog.homes[int(home.id)]
	var route=catalog.routes[int(home.id)][int(part.service)]
	var c=route.duplicate(true)
	c.merge({"kind":kind,"step":index,"home":home.id,"address":site.name,"point":[site.x,site.y],
		"title":def.title,"brief":def.brief,"service":part.service,"priority":def.priority,
		"deadline":def.deadline,"reward":def.reward,"quantity":part.quantity,"work_minutes":part.duration,
		"work_label":part.label,"damage_rate":def.rate*(1+(70-home[def.system])/100.0),
		"system":def.system,"condition":home[def.system],"rush":2,"return_rush":2,"status":"new",
		"remaining":0,"total":0,"damage":0})
	c.travel=ceili(c.travel*catalog.weather.travel)
	return c

func save_game(path:String=SAVE_PATH) -> bool:
	if not valid(state):
		return false
	return super.save_game(path)

func begin():
	rebuild()
	return super.begin()

func focus(c):
	if state.calls.has(c):
		state.calls.erase(c)
		state.calls.push_front(c)

# Opening dispatch board. Only called when starting the new live map,
# never when loading an existing shift. Keep the original jobs and economics.
func open_board():
	if state.day!=1 or state.minute!=0 or state.cursor!=1:
		return
	while state.cursor<catalog.plan.size():
		var before=state.cursor
		admit(true)
		if before==state.cursor:
			break
	state.calls.sort_custom(func(a,b):return a.priority>b.priority)

func admit(opening=false):
	if state.cursor>=catalog.plan.size() or state.minute>370:
		return
	if not opening and (state.minute<state.next_admission or state.calls.size()>=(1 if state.day==1 else (3 if state.crews.size()>=6 else 2))):
		return
	var c=catalog.plan[int(state.cursor)].duplicate(true)
	if (not opening and state.minute<c.minute) or state.calls.any(func(x):return x.home==c.home):
		return
	if not state.crews.any(func(cr):return cr.status=="idle" and cr.service==c.service and state.vehicles[int(cr.vehicle)].fuel>=c.fuel) or state.stock[int(c.service)]<c.quantity:
		return
	c.status="new"
	c.total=0
	c.remaining=0
	c.damage=0.0
	c.due=state.minute+c.deadline
	c.created=state.minute
	state.calls.push_front(c)
	state.cursor+=1
	state.next_admission=state.minute+(70 if state.day==1 else 35)

func reason(id:int) -> String:
	var problem=super.reason(id)
	if not problem.is_empty():
		return problem
	var current=state.calls[0]
	var available=state.stock[int(current.service)]
	for c in state.calls:
		if c.status=="travel" and c.service==current.service:
			available-=c.quantity
	return "" if available>=current.quantity else "Запасы уже выделены другой бригаде"

func dispatch(id:int):
	if not super.dispatch(id):
		return false
	var c=state.calls[0]
	if state.day>1:
		var cr=state.crews[id]
		var m=model_of(state.vehicles[int(cr.vehicle)])
		var level=0
		for n in cr.members:
			level+=_record(state.employees,n).level
		var special=m.get("kind","") in ["lift","tipper","crane"]
		var efficiency=(1.65 if m.price>=1000000 else (1.4 if m.price>=700000 else 1.25)) if special else 1.0
		var setup=(5 if m.kind=="tipper" else 7) if special else 0
		c.work_minutes=ceili(c.work_minutes/(efficiency*(1+(level*0.5-1)*0.08)))+setup
		c.total=maxi(1,ceili(c.total/m.speed))
		c.remaining=c.total
	return true

func return_crew(c,cr):
	cr.north_home=c.home
	cr.north_end=1.0-c.remaining/maxf(1,c.total) if cr.status=="travel" else 1.0
	super.return_crew(c,cr)

func complete(c:Dictionary,success:bool):
	var step=int(c.get("step",0))+1
	if success and step<catalog.scenarios[c.kind].work.size():
		return_crew(c,state.crews[int(c.crew)])
		var next=job(c.kind,_record(state.houses,c.home),step)
		for k in ["id","due","damage","created","phone","answers"]:
			if c.has(k):
				next[k]=c[k]
		state.calls.erase(c)
		state.calls.push_front(next)
		handoff=true
		return
	super.complete(c,success)
	if success:
		state.completed+=1

func tick():
	handoff=false
	if state.phase!="active":
		return
	if state.assistant:
		var prior=state.calls.front() if not state.calls.is_empty() else null
		for c in state.calls.duplicate():
			if c.status!="new" or c.get("phone",true) or state.minute-c.get("created",0)<6 or catalog.scenarios[c.kind].work.size()!=1:
				continue
			focus(c)
			for cr in state.crews:
				if not state.reserved.has(int(cr.id)) and dispatch(cr.id):
					break
		if prior!=null:
			focus(prior)
	super.tick()

func finish_day():
	state.money-=catalog.expenses
	var clear_day=not state.results.is_empty() and state.calls.is_empty() and state.results.all(func(r):return r.success)
	if clear_day:
		state.points+=8
	state.streak=state.streak+1 if clear_day and state.results.all(func(r):return not r.late) else 0
	state.bonus=10000 if state.streak>0 and int(state.streak)%3==0 else 0
	var values=[state.streak,int(state.care),state.completed,state.houses.size(),state.areas[int(state.region)].size(),state.areas.size(),state.areas.size()]
	for i in range(values.size()):
		var goal=catalog.objectives[i]
		if values[i]>=goal.target and not state.goals.has(goal.id):
			state.bonus+=goal.cash
			state.points+=goal.points
			state.goals.append(goal.id)
	state.money+=state.bonus
	record().shifts+=1
	record().points+=state.points-state.earned_before
	state.lost=state.money<0 or trust()<25
	state.history.append({"day":state.day,"money":state.money,"trust":trust(),"done":state.results.size(),"pending":state.calls.size()})
	state.phase="report"

func next_day():
	if state.phase!="report" or state.lost:
		return false
	state.day+=1
	state.minute=0
	state.cursor=0
	state.next_admission=0
	state.phase="prep"
	state.earned_before=state.points
	state.results=[]
	state.bonus=0
	for p in state.employees:
		p.fatigue=maxi(0,p.fatigue-60)
	for c in state.calls:
		c.due-=480
		c.created=c.get("created",0)-480
	for h in state.houses:
		for k in ["water","electric","structure"]:
			if h.prevention[k]<state.day:
				h[k]=maxi(0,h[k]-1)
	rebuild()
	return true

func valid_route(path):
	return path is Array and path.size()>=2 and path.size()<10000 and path.all(func(p):return p is Array and p.size()==2 and numeric(p[0]) and numeric(p[1]))

func numeric(n):
	return (n is float or n is int) and is_finite(n)

func fields(obj,keys):
	return obj is Dictionary and keys.all(func(k):return numeric(obj.get(k)))

func valid_house(h):
	return fields(h,["id","rate","water","structure","electric","trust"]) and _identifier(h.id) and h.id<999 and fields(h.get("prevention"),["water","structure","electric"])

func valid(s):
	for k in ["care","assistant","lost"]:
		if not s.get(k) is bool:
			return false
	if not fields(s,["day","minute","money","cursor","region","district","next_admission","points","spent","earned_before","bonus","completed","streak"]) or s.get("phase") not in ["prep","active","report"]:
		return false
	for k in ["vehicles","employees","crews","stock","calls","houses","areas","results","history","goals","reserved"]:
		if not s.get(k) is Array:
			return false
	if s.areas.size()>20 or not _identifier(s.region) or s.region>=s.areas.size() or not _identifier(s.district) or s.day<1 or s.minute<0 or s.minute>480 or not _identifier(s.cursor):
		return false
	for entry in s.history:
		if not fields(entry,["day","money","trust","done","pending"]):
			return false
	for a in s.areas:
		if not a is Array or a.is_empty() or a.size()>17:
			return false
		for d in a:
			if not fields(d,["points","shifts"]) or not d.get("houses") is Array or not d.houses.all(valid_house):
				return false
	if s.district>=s.areas[int(s.region)].size() or s.houses.is_empty() or not s.houses.all(valid_house) or s.stock.size()!=3 or not s.stock.all(_identifier):
		return false
	if s.crews.is_empty() or s.crews.size()>12 or s.vehicles.size()>12 or not _saved_roster_valid(s):
		return false
	for v in s.vehicles:
		if not fields(v,["fuel","condition"]) or not catalog.models.any(func(m):return m.id==v.get("model")):
			return false
	for cr in s.crews:
		if not valid_route([cr.get("point"),cr.get("point")]):
			return false
		if cr.status in ["travel","inspection","repair"]:
			var jobs=s.calls.filter(func(c):return c is Dictionary and c.get("status")!="new" and c.get("crew",c.get("service"))==cr.id)
			if jobs.size()!=1:
				return false
		if cr.status=="returning" and (not valid_route(cr.get("return_path")) or not fields(cr,["return_remaining","return_total"]) or cr.return_total<=0):
			return false
	for c in s.calls:
		if not fields(c,["id","home","service","total","remaining","due","quantity","work_minutes","travel","return_minutes","fuel","rush","return_rush","damage","damage_rate","reward","priority"]) or not catalog.scenarios.has(c.get("kind")) or c.get("status") not in ["new","travel","inspection","repair"]:
			return false
		if not valid_route(c.get("out")) or not valid_route(c.get("back")) or not valid_route([c.get("point"),c.get("point")]) or not _identifier(c.service) or c.service>2 or _record(s.houses,c.home).is_empty():
			return false
		if c.get("system") not in ["water","electric","structure"] or not c.get("title") is String or not c.get("address") is String or not c.get("work_label") is String:
			return false
		if c.status!="new":
			var cr=_record(s.crews,int(c.get("crew",c.service)))
			if cr.is_empty() or cr.status!=c.status or cr.service!=c.service or c.total<=0:
				return false
	for r in s.results:
		if not fields(r,["id","damage"]) or not r.get("title") is String or not r.get("success") is bool or not r.get("late") is bool:
			return false
	return true

func convert_web(w):
	var op=w.get("operations")
	if not op is Dictionary or not op.get("territory") is Dictionary or not op.get("career") is Dictionary or not op.get("houses") is Array or not op.houses.all(valid_house):
		return {}
	var career=op.career
	var territory=op.territory
	if not fields(career,["earned","spent"]) or not career.get("areas") is Array or not fields(territory,["current","streak"]) or not fields(w,["region","day","minute","money","cursor"]):
		return {}
	var s=defaults()
	for k in ["crews","employees","vehicles","stock","calls"]:
		if not w.get(k) is Array:
			return {}
	for k in ["day","minute","money","cursor","region","phase","crews","employees","vehicles","stock"]:
		s[k]=w.get(k)
	s.schema=2
	s.phase="report" if w.phase=="lost" else w.phase
	s.lost=w.phase=="lost"
	s.areas=[]
	s.district=territory.current
	s.houses=[]
	s.points=career.earned
	s.spent=career.spent
	s.streak=territory.streak
	s.completed=op.get("completed",0)
	var shift=op.get("shift")
	if not shift is Dictionary:
		shift={}
	if not numeric(shift.get("points",0)) or not territory.get("achievements") is Array:
		return {}
	s.earned_before=s.points-shift.get("points",0)
	s.next_admission=shift.get("nextAdmission",0)
	s.results=shift.get("results",[])
	if not s.results is Array:
		return {}
	for r in s.results:
		if not fields(r,["damage"]) or not catalog.scenarios.has(r.get("kind")):
			return {}
		r.reward=catalog.scenarios[r.kind].reward if r.get("success") else 0
		r.net=r.reward-r.get("damage",0)
	for goal in territory.get("achievements",[]):
		if goal is Dictionary and goal.has("id"):
			s.goals.append(goal.id)
	var count=0
	for area in career.areas:
		if not area is Dictionary or area.get("region")!=s.areas.size() or not area.get("districts") is Array or s.areas.size()>=20:
			return {}
		var districts=[]
		for d in area.districts:
			if not fields(d,["id","shifts","points"]) or d.id!=districts.size() or d.id>=17:
				return {}
			var ids=catalog.areas[int(area.region)].groups[int(d.id)].ids
			var homes=op.houses.filter(func(h):return h.region==area.region and ids.has(h.id))
			count+=homes.size()
			if area.region==s.region and d.id==s.district:
				s.houses=homes
				homes=[]
			districts.append({"houses":homes,"shifts":d.shifts,"points":d.points})
		s.areas.append(districts)
	if count!=op.houses.size():
		return {}
	var mappings=[]
	for arr in [s.employees,s.vehicles,s.crews]:
		var ids={}
		for item in arr:
			if not fields(item,["id"]) or ids.has(item.id):
				return {}
			ids[item.id]=ids.size()
			item.id=ids.size()-1
		mappings.append(ids)
	for cr in s.crews:
		if not cr.get("members") is Array:
			return {}
		cr.members=cr.members.map(func(id):return mappings[0].get(id,-1))
		cr.vehicle=mappings[1].get(cr.get("vehicle"),-1)
		if cr.get("status")=="returning":
			var trip=cr.get("returnTrip")
			if not fields(trip,["remaining","total"]):
				return {}
			cr.return_path=trip.get("path")
			cr.return_remaining=trip.remaining
			cr.return_total=trip.total
	if not _identifier(s.region) or s.region>=s.areas.size() or not load_world(s.region):
		return {}
	var offset=catalog.areas[int(s.region)].origin
	for cr in s.crews:
		if not valid_route([cr.get("point"),cr.get("point")]):
			return {}
		cr.point=catalog.initial.crews[int(cr.id)%3].point.duplicate()
		if cr.has("return_path"):
			if not valid_route(cr.return_path):
				return {}
			for point in cr.return_path:
				point[0]-=offset[0]
				point[1]-=offset[1]
	if career.get("assistant") is Dictionary:
		if not career.assistant.get("reservedCrews") is Array:
			return {}
		s.assistant=career.assistant.get("enabled",false)
		for id in career.assistant.get("reservedCrews",[]):
			if mappings[2].has(id):
				s.reserved.append(mappings[2][id])
	s.calls=[]
	for old in w.calls:
		if not fields(old,["mission","home","due","damage","created"]) or not catalog.scenarios.has(old.get("kind")) or not old.get("assignments") is Array or old.assignments.size()>1 or not old.get("work") is Array:
			return {}
		var h=_record(s.houses,old.home)
		if h.is_empty():
			return {}
		var step=old.work.filter(func(part):return part is Dictionary and part.get("status")=="done").size()
		if step>=catalog.scenarios[old.kind].work.size():
			return {}
		var c=job(old.kind,h,step)
		c.id=old.mission
		c.due=old.due
		c.damage=old.damage
		c.created=old.created
		c.phone=old.get("channel")=="phone"
		c.answers=old.get("answers",[])
		if not old.assignments.is_empty():
			var a=old.assignments[0]
			if not fields(a,["crew","total","remaining"]) or not mappings[2].has(a.crew):
				return {}
			c.crew=mappings[2][a.crew]
			c.out=a.get("path")
			if not valid_route(c.out):
				return {}
			for point in c.out:
				point[0]-=offset[0]
				point[1]-=offset[1]
			c.total=a.total
			c.remaining=a.remaining
			c.status=a.get("status")
		s.calls.append(c)
	return s

func decode(raw):
	var parsed=JSON.parse_string(raw)
	if not parsed is Dictionary:
		return {}
	if parsed.get("version")==9:
		var previous=loaded_region
		parsed=convert_web(parsed)
		load_world(previous)
		if not parsed is Dictionary:
			return {}
	elif parsed.get("schema")==1:
		if not parsed.get("phase") in ["active","prep","report"] or not parsed.get("crews") is Array or parsed.crews.size()!=3 or not parsed.get("vehicles") is Array or parsed.vehicles.size()!=3 or not _saved_roster_valid(parsed):
			return {}
		parsed.merge(defaults())
		parsed.schema=2
		if not valid(parsed):
			return {}
		if parsed.phase=="report":
			parsed.areas[0][0].shifts=1
			parsed.areas[0][0].points=parsed.points
			if parsed.points>=10 and parsed.results.all(func(r):return r.success and not r.late):
				parsed.goals.append("reliable")
	if parsed.get("schema")!=2 or not valid(parsed):
		return {}
	# JSON parses numeric IDs as floats. Array.has/erase require matching types.
	var reserved=[]
	for id in parsed.reserved:
		if not _identifier(id) or id>=parsed.crews.size() or reserved.has(int(id)):
			return {}
		reserved.append(int(id))
	parsed.reserved=reserved
	return parsed

func restore(path:String=SAVE_PATH):
	var file=FileAccess.open(path,FileAccess.READ)
	if file==null or file.get_length()>67108864:
		return false
	var parsed=decode(file.get_as_text())
	if parsed.is_empty():
		return false
	if path==SAVE_PATH and not FileAccess.file_exists(path+".original"):
		if DirAccess.copy_absolute(ProjectSettings.globalize_path(path),ProjectSettings.globalize_path(path+".original"))!=OK:
			return false
	if not load_world(parsed.region):
		return false
	state=parsed
	rebuild()
	return true

func import_company(path:String):
	var prior=state
	if not restore(path):
		return false
	if FileAccess.file_exists(SAVE_PATH) and DirAccess.copy_absolute(ProjectSettings.globalize_path(SAVE_PATH),ProjectSettings.globalize_path(SAVE_PATH+".backup"))!=OK:
		state=prior
		rebuild()
		return false
	if not save_game():
		state=prior
		rebuild()
		return false
	return true
