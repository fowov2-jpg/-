extends SceneTree
const Shift=preload("res://simulation/ShiftSimulation.gd")
const Catalog=preload("res://data/GameCatalog.gd")
const SAVE="user://crew-assignment-native-test.json"
var failures: Array[String]=[]

func check(condition: bool,message: String):
	if not condition:
		failures.append(message)

func encoded(value) -> String:
	return JSON.stringify(value,"",true,true)

func reject_without_changes(sim,operation: Callable,message: String):
	var before=encoded(sim.state)
	check(not operation.call(),message+" was accepted")
	check(encoded(sim.state)==before,message+" changed the state")

func write_state(value: Dictionary):
	var file=FileAccess.open(SAVE,FileAccess.WRITE)
	check(file!=null,"Could not write save fixture")
	if file!=null:
		file.store_string(encoded(value))
		file.close()

func finish_shift(sim):
	check(sim.begin(),"Complete roster could not begin")
	for minute in range(480):
		if not sim.state.calls.is_empty() and sim.state.calls[0].status=="new":
			check(sim.dispatch(int(sim.state.calls[0].service)),"Complete roster failed dispatch")
		sim.tick()

func _initialize():
	var data=Catalog.load_catalog()
	if data.is_empty():
		quit(1)
		return
	var sim=Shift.new(data)
	var original=sim.state.duplicate(true)
	for person in sim.state.employees:
		check(sim.employee_crew(int(person.id))==int(person.service),"Initial employee ownership is wrong")
	check(sim.begin_reason().is_empty(),"Original roster is not ready")
	reject_without_changes(sim,func():return sim.assign_employee(0,0),"Duplicate same-crew assignment")
	reject_without_changes(sim,func():return sim.assign_employee(0,1),"Cross-crew assignment without release")
	reject_without_changes(sim,func():return sim.assign_employee(99,0),"Unknown employee")
	reject_without_changes(sim,func():return sim.assign_employee(0,99),"Unknown crew")
	reject_without_changes(sim,func():return sim.unassign_employee(0,1),"Release from wrong crew")
	check(sim.unassign_employee(0,0),"Could not release original employee")
	check(sim.employee_crew(0)==-1 and sim.state.crews[0].members.size()==1,"Release did not create a real vacancy")
	check(not sim.begin_reason().is_empty(),"One-person crew does not block start")
	reject_without_changes(sim,sim.begin,"Start with one-person crew")
	check(sim.state.money==original.money and sim.state.calls.is_empty(),"Rejected start credited contracts or admitted a call")
	check(sim.unassign_employee(1,0),"Could not empty the crew in preparation")
	check(sim.state.crews[0].members.is_empty(),"Empty crew was not retained as a fixed service slot")
	reject_without_changes(sim,func():return sim.assign_employee(0,1),"Free employee with wrong specialization")
	reject_without_changes(sim,func():return sim.unassign_employee(0,0),"Release of an already free employee")
	check(sim.save_game(SAVE),"Incomplete preparation save failed")
	var loaded=Shift.new(data)
	check(loaded.restore(SAVE),"Incomplete preparation restore failed")
	check(loaded.state.schema==1 and loaded.state.crews[0].members.is_empty(),"Incomplete preparation changed schema or members")
	check(loaded.state.size()==original.size() and original.keys().all(func(key):return loaded.state.has(key)),"Crew editing added required save fields")
	check(loaded.employee_crew(0)==-1 and loaded.employee_crew(1)==-1,"Reserve employees did not survive restore")
	check(loaded.assign_employee(1,0) and loaded.assign_employee(0,0),"Could not reassign existing specialists")
	check(loaded.crew_readiness_reason(0).is_empty() and loaded.begin_reason().is_empty(),"Reassembled crew stayed unavailable")
	check(loaded.state.employees.size()==original.employees.size(),"Crew editing created employees")
	check(encoded(loaded.state.employees)==encoded(original.employees),"Crew editing changed employee attributes")
	check(loaded.state.money==original.money and loaded.state.stock==original.stock,"Crew editing changed money or stock")
	check(loaded.save_game(SAVE),"Reassembled roster save failed")
	var reloaded=Shift.new(data)
	check(reloaded.restore(SAVE) and reloaded.employee_crew(0)==0 and reloaded.employee_crew(1)==0,"Reassembled roster did not restore")

	var busy=Shift.new(data)
	busy.state.crews[0].status="travel"
	reject_without_changes(busy,func():return busy.unassign_employee(0,0),"Crew on a trip")
	busy.state.crews[0].status="idle"
	busy.state.crews[1].vehicle=0
	reject_without_changes(busy,func():return busy.unassign_employee(0,0),"Vehicle shared with another crew")
	var capacity=Shift.new(data)
	check(capacity.unassign_employee(2,1),"Capacity fixture release failed")
	# Only a negative fixture changes this existing person's profile; no new
	# people or recruitment data are introduced into the game/catalog.
	capacity.state.employees[2].service=0
	check(capacity.assignment_reason(2,0)=="В бригаде уже два сотрудника","Crew size was confused with vehicle cargo capacity")
	reject_without_changes(capacity,func():return capacity.assign_employee(2,0),"Third employee")

	var active=Shift.new(data)
	check(active.begin(),"Original roster start failed")
	reject_without_changes(active,active.begin,"Second begin")
	reject_without_changes(active,func():return active.unassign_employee(2,1),"Active-shift release")
	reject_without_changes(active,func():return active.assign_employee(2,1),"Active-shift assignment")
	for members in [[],[2],[2,2],[2,0],[2,99],[2,3,0]]:
		active.state.crews[1].members=members.duplicate()
		check(not active.reason(1).is_empty(),"Invalid dispatch roster was declared ready: "+str(members))
		reject_without_changes(active,func():return active.dispatch(1),"Dispatch with invalid roster "+str(members))
	active.state.crews[1].members=[2,3]
	active.state.crews[0].members=[0,2]
	reject_without_changes(active,func():return active.dispatch(1),"Employee assigned to two crews")
	active.state.crews[0].members=[0,1]
	check(active.dispatch(1),"Valid restored composition could not dispatch")
	active.state.phase="report"
	reject_without_changes(active,func():return active.unassign_employee(2,1),"Report-phase release")

	# Fuel, supplies and fatigue were advisory at shift start in Dev5; editing
	# composition must not silently add a new economic start gate.
	var warned=Shift.new(data)
	warned.state.stock[1]=0
	warned.state.vehicles[1].fuel=0
	warned.state.vehicles[1].condition=0
	warned.state.employees[2].fatigue=100
	check(warned.begin(),"Existing resource warnings became a new shift-start restriction")

	var legacy=Shift.new(data)
	write_state(original)
	check(legacy.restore(SAVE),"Untouched Dev5 schema-1 roster did not load")
	var unchanged=encoded(legacy.state)
	for kind in ["duplicate","profile","missing","too_many","active_partial"]:
		var broken=original.duplicate(true)
		match kind:
			"duplicate":broken.crews[0].members=[0,0]
			"profile":broken.crews[0].members=[0,2]
			"missing":broken.crews[0].members=[0,99]
			"too_many":broken.crews[0].members=[0,1,2]
			"active_partial":
				broken.phase="active"
				broken.crews[0].members=[0]
		write_state(broken)
		check(not legacy.restore(SAVE),"Invalid saved roster accepted: "+kind)
		check(encoded(legacy.state)==unchanged,"Failed restore replaced live state: "+kind)

	var reference=Shift.new(data)
	var edited=Shift.new(data)
	for cr in edited.state.crews:
		var members: Array=cr.members.duplicate()
		for member in members:
			check(edited.unassign_employee(int(member),int(cr.id)),"Replay release failed")
		members.reverse()
		for member in members:
			check(edited.assign_employee(int(member),int(cr.id)),"Replay assignment failed")
	finish_shift(reference)
	finish_shift(edited)
	for key in ["money","points","results","stock","vehicles","employees","houses","minute","phase"]:
		check(encoded(reference.state[key])==encoded(edited.state[key]),"Roster roundtrip changed full-shift outcome: "+key)
	check(edited.state.results.size()==3 and edited.state.results.all(func(item):return item.success),"Edited roster did not complete the original three jobs")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	if not failures.is_empty():
		for failure in failures:
			push_error(failure)
		quit(1)
		return
	print("NATIVE CREW ASSIGNMENT PASSED: real reserve/reassignment, two distinct specialists, prep/idle restrictions, atomic rejection, dispatch validation, schema-1 save compatibility, unchanged full-shift outcome.")
	quit(0)
