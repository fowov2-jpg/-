extends "res://ui/Screen.gd"
const VehicleStage = preload("res://scenes/prep/VehicleStage.gd")
var prep_tab=0
var selected_crew=0
var editor_crew=-1
var editor_person=-1
var notice: Label
var pending_notice=""
var notice_success=false

func qa(control: Button, action: String) -> Button:
	control.set_meta("qa_action",action)
	return control

func emit_android_layout():
	if OS.is_debug_build() and OS.has_feature("android"):
		app.debug_buttons_after_layout(self)

func compact_root():
	clear("prep")
	root.offset_left=12
	root.offset_right=-12
	root.offset_top=12
	root.offset_bottom=-12
	root.add_theme_constant_override("separation",8)

func prep_header():
	var h=row(9)
	h.add_child(qa(icon_button("back",app.district),"prep_back_district"))
	var title=column(1)
	fill(title)
	title.add_child(label("УК «УЮТ» · ДЕНЬ "+str(int(sim.state.day))+"",10,GREEN))
	title.add_child(label("Подготовка",21))
	h.add_child(title)
	var budget=column(3)
	var amount=inline_label(money(sim.state.money),15,WHITE)
	amount.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	budget.add_child(amount)
	var time=inline_label("08:00 — 16:00",11,MUTED)
	time.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	budget.add_child(time)
	h.add_child(budget)
	root.add_child(h)

func select_prep_tab(n: int):
	prep_tab=clampi(n,0,3)
	app.prep_tab=prep_tab
	editor_crew=-1
	pending_notice=""
	prep()

func prep():
	compact_root()
	topbar("Подготовка к смене",app.district)
	var tabs=row(3)
	for i in [0,3,1,2]:
		var b=icon_tab(["Экипажи","Люди","Материалы","Гараж"][i],["people","people","box","car"][i],select_prep_tab.bind(i),i==prep_tab)
		tabs.add_child(qa(b,"prep_tab_"+str(i)))
	root.add_child(tabs)
	var list=scroll_content(root)
	list.add_theme_constant_override("separation",7)
	if prep_tab==0:
		var heading=row()
		var caption=bold("МОИ ЭКИПАЖИ",13)
		fill(caption)
		heading.add_child(caption)
		var count=sim.state.crews.filter(func(cr):return readiness(cr).is_empty()).size()
		heading.add_child(inline_label("%d из %d готовы" % [count,sim.state.crews.size()],12,GREEN))
		list.add_child(heading)
		for cr in sim.state.crews:
			var issue=readiness(cr)
			var ok=issue.is_empty()
			var msg="Готов к выезду" if ok else issue
			if cr.status!="idle":
				msg=STATUS[cr.status]
			var card=crew_tile(cr,open_staff_editor.bind(int(cr.id),-1),msg,ok)
			list.add_child(qa(card,"prep_edit_crew_"+str(int(cr.id))))
		var supplies=panel(list,PANEL,LINE,10)
		supplies.add_child(bold("ОСНАЩЕНИЕ И МАТЕРИАЛЫ",12))
		for service in range(3):
			var line=row(6)
			line.add_child(service_icon(service,22))
			var meter_box=column(1)
			fill(meter_box)
			meter(meter_box,ROLE_SHORT[service],minf(100,sim.state.stock[service]*2.5),COLORS[service])
			line.add_child(meter_box)
			supplies.add_child(line)
	elif prep_tab==3:
		crew_selector(list)
		crew_card(list,sim.state.crews[selected_crew])
	elif prep_tab==1:
		var heading=row(8)
		var title=label("Штат компании",17)
		fill(title)
		heading.add_child(title)
		var reserve=0
		for person in sim.state.employees:
			if sim.employee_crew(int(person.id))<0:
				reserve+=1
		heading.add_child(inline_label(str(reserve)+" в резерве" if reserve>0 else str(sim.state.employees.size())+" сотрудников",12,GOLD if reserve>0 else MUTED))
		list.add_child(heading)
		list.add_child(label("Два специалиста одного профиля на экипаж.",11,MUTED))
		for person in sim.state.employees:
			person_card(list,person)
	else:
		var heading=row(8)
		var title=label("Материалы к смене",17)
		fill(title)
		heading.add_child(title)
		heading.add_child(inline_label("3 службы",11,MUTED))
		list.add_child(heading)
		for service in range(3):
			material_card(list,service)
	list.add_child(button("Управление компанией   ›",app.office.bind(2)))
	show_notice(root)
	var start_problem=start_reason()
	var ready_count=0
	for cr in sim.state.crews:
		if readiness(cr).is_empty():
			ready_count+=1
	var all_ready=ready_count==sim.state.crews.size() and start_problem.is_empty()
	var status=row(7)
	status.add_child(icon("check" if all_ready else "warning",17))
	var text=label("Готовы к выезду: "+str(ready_count)+" из "+str(sim.state.crews.size()) if start_problem.is_empty() else start_problem,12,GREEN if all_ready else GOLD)
	fill(text)
	status.add_child(text)
	root.add_child(status)
	status.visible=not all_ready
	var start=qa(button("Начать смену",app.start_game,true,50),"prep_start_shift")
	start.disabled=not start_problem.is_empty()
	root.add_child(start)
	emit_android_layout()

func crew_selector(parent: Container, editing=false):
	var choices=row(5)
	for cr in sim.state.crews:
		var id=int(cr.id)
		var active=id==(editor_crew if editing else selected_crew)
		var callback=choose_editor_crew.bind(id) if editing else choose_crew.bind(id)
		var b=qa(button("",callback,false,50),("prep_editor_crew_" if editing else "prep_select_crew_")+str(id))
		fill(b)
		var s=style(Color("#223f43") if active else Color("#142630"),Color.TRANSPARENT,6,7)
		s.border_width_bottom=2 if active else 0
		s.border_color=COLORS[int(cr.service)]
		b.add_theme_stylebox_override("normal",s)
		var inside=MarginContainer.new()
		inside.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		for side in ["left","right","top","bottom"]:
			inside.add_theme_constant_override("margin_"+side,7)
		inside.mouse_filter=Control.MOUSE_FILTER_IGNORE
		b.add_child(inside)
		var content=row(6)
		content.mouse_filter=Control.MOUSE_FILTER_IGNORE
		inside.add_child(content)
		content.add_child(service_icon(int(cr.service),20))
		var c=column(1)
		fill(c)
		c.mouse_filter=Control.MOUSE_FILTER_IGNORE
		c.add_child(label("Б"+str(id+1),16,WHITE))
		c.add_child(label(str(cr.members.size())+" / 2",10,GREEN if readiness(cr).is_empty() else GOLD))
		content.add_child(c)
		choices.add_child(b)
	crew_strip(parent,choices)

func choose_crew(id: int):
	selected_crew=id
	prep_tab=3
	pending_notice=""
	prep()

func service_plan(service: int) -> Dictionary:
	var quantity=0
	var fuel=0.0
	for task in sim.catalog.plan:
		if int(task.service)==service:
			quantity+=int(task.quantity)
			fuel+=float(task.fuel)
	return {"quantity":quantity,"fuel":fuel}

func readiness(cr: Dictionary) -> String:
	var composition=sim.crew_readiness_reason(int(cr.id))
	if not composition.is_empty():
		return composition
	var vehicle=sim.state.vehicles[int(cr.vehicle)]
	var need=service_plan(int(cr.service))
	if vehicle.condition<20:
		return "Требуется обслуживание машины"
	if vehicle.fuel<need.fuel:
		return "Не хватает топлива на смену"
	if sim.state.stock[int(cr.service)]<need.quantity:
		return "Пополните запас материалов"
	for member in cr.members:
		if sim.state.employees[int(member)].fatigue>90:
			return "Сотрудникам нужен отдых"
	return ""

func start_reason() -> String:
	# Fuel, stock, fatigue and condition remain readiness warnings. Only the
	# engine's preparation rule blocks starting, preserving existing saves.
	return sim.begin_reason()

func crew_card(list: Container, cr: Dictionary):
	var service=int(cr.service)
	var vehicle=sim.state.vehicles[int(cr.vehicle)]
	var model=sim.catalog.models.filter(func(item):return item.id==vehicle.model)[0]
	var hero=row(13)
	var stage=VehicleStage.new()
	stage.texture=art(int(cr.vehicle))
	stage.accent=COLORS[service]
	stage.custom_minimum_size=Vector2(108,162)
	hero.add_child(stage)
	var detail=column(8)
	fill(detail)
	detail.add_child(label(ROLE_SHORT[service].to_upper(),11,COLORS[service]))
	detail.add_child(label(model.name,16,WHITE))
	stretch(detail)
	meter(detail,"Топливо",vehicle.fuel,GREEN)
	meter(detail,"Состояние",vehicle.condition,COLORS[service])
	hero.add_child(detail)
	list.add_child(hero)
	if vehicle.fuel<100 or vehicle.condition<100:
		var service_button=qa(button("ТО и заправка · "+money(sim.maintenance_cost(int(cr.vehicle))),maintain.bind(int(cr.vehicle)),false,44),"prep_maintain_"+str(int(cr.vehicle)))
		service_button.disabled=sim.state.money<sim.maintenance_cost(int(cr.vehicle))
		list.add_child(service_button)
	var heading=row(8)
	var title=label("Состав",15)
	fill(title)
	heading.add_child(title)
	var edit=qa(button("Изменить состав",open_staff_editor.bind(int(cr.id),-1),false,44),"prep_edit_crew_"+str(int(cr.id)))
	edit.add_theme_font_size_override("font_size",12)
	edit.add_theme_stylebox_override("normal",style(Color("#1a333f"),Color("#31505a"),6,8))
	heading.add_child(edit)
	list.add_child(heading)
	var members=column(7)
	list.add_child(members)
	for member in cr.members:
		crew_member(members,sim.state.employees[int(member)])
	for slot in range(cr.members.size(),2):
		var add=qa(button("+  Назначить сотрудника",open_staff_editor.bind(int(cr.id),-1),false,56),"prep_fill_crew_"+str(int(cr.id))+"_slot_"+str(slot))
		add.add_theme_font_size_override("font_size",13)
		add.add_theme_stylebox_override("normal",style(Color("#142a34"),Color("#39565d"),6,9))
		members.add_child(add)
	var supplies=row(8)
	supplies.add_child(service_icon(service,20))
	var stock=column(2)
	fill(stock)
	stock.add_child(label("Материалы · "+str(int(sim.state.stock[service]))+" компл.",13))
	stock.add_child(label("На смену нужно "+str(service_plan(service).quantity),11,MUTED))
	supplies.add_child(stock)
	var store=qa(button("Пополнить",select_prep_tab.bind(2),false,44),"prep_open_materials")
	store.add_theme_font_size_override("font_size",12)
	supplies.add_child(store)
	list.add_child(supplies)

func crew_member(parent: Container, person: Dictionary):
	var line=row(10)
	line.add_child(portrait(int(person.id),48,57))
	var text=column(2)
	fill(text)
	text.add_child(label(person.name,15))
	text.add_child(label(sim.catalog.roles[int(person.service)],12,COLORS[int(person.service)]))
	text.add_child(label("Уровень "+str(int(person.level))+"/5 · усталость "+str(int(person.fatigue))+"%",11,MUTED if person.fatigue<=30 else GOLD))
	line.add_child(text)
	parent.add_child(line)

func person_card(parent: Container, person: Dictionary):
	var crew=sim.employee_crew(int(person.id))
	var target=crew if crew>=0 else crew_for_service(int(person.service))
	var b=qa(button("",open_staff_editor.bind(target,int(person.id)),false,80),"prep_employee_"+str(int(person.id)))
	b.add_theme_stylebox_override("normal",style(Color("#142731"),Color.TRANSPARENT,6,8))
	parent.add_child(b)
	var inside=MarginContainer.new()
	inside.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left","right","top","bottom"]:
		inside.add_theme_constant_override("margin_"+side,8)
	inside.mouse_filter=Control.MOUSE_FILTER_IGNORE
	b.add_child(inside)
	var line=row(10)
	line.mouse_filter=Control.MOUSE_FILTER_IGNORE
	inside.add_child(line)
	line.add_child(portrait(int(person.id),48,57))
	var text=column(2)
	fill(text)
	text.mouse_filter=Control.MOUSE_FILTER_IGNORE
	text.add_child(label(person.name,15))
	text.add_child(label(sim.catalog.roles[int(person.service)],11,COLORS[int(person.service)]))
	text.add_child(label(("В резерве" if crew<0 else "Экипаж Б"+str(crew+1))+" · усталость "+str(int(person.fatigue))+"%",11,GOLD if crew<0 else MUTED))
	line.add_child(text)
	var arrow_holder=Control.new()
	arrow_holder.custom_minimum_size=Vector2(16,16)
	arrow_holder.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	arrow_holder.mouse_filter=Control.MOUSE_FILTER_IGNORE
	line.add_child(arrow_holder)
	var arrow=icon("chevron",16)
	arrow.size=Vector2(16,16)
	arrow.pivot_offset=Vector2(8,8)
	arrow.rotation=-PI/2
	arrow_holder.add_child(arrow)

func material_card(parent: Container, service: int):
	var section=column(7)
	parent.add_child(section)
	var heading=row(9)
	heading.add_child(service_icon(service,28))
	var title=column(2)
	fill(title)
	title.add_child(label(ROLE_SHORT[service],16,COLORS[service]))
	title.add_child(label("На смену: "+str(service_plan(service).quantity)+" компл.",11,MUTED))
	heading.add_child(title)
	heading.add_child(inline_label(str(int(sim.state.stock[service]))+" / 200",17,WHITE))
	section.add_child(heading)
	var bar=ProgressBar.new()
	bar.max_value=200
	bar.value=sim.state.stock[service]
	bar.show_percentage=false
	bar.custom_minimum_size.y=4
	bar.add_theme_stylebox_override("background",style(Color("#172f3a"),Color.TRANSPARENT,2,0))
	bar.add_theme_stylebox_override("fill",style(COLORS[service],Color.TRANSPARENT,2,0))
	section.add_child(bar)
	var buy=qa(button("Купить 20 · "+money(sim.supply_cost(service)),buy_materials.bind(service),false,44),"prep_buy_materials_"+str(service))
	buy.add_theme_stylebox_override("normal",style(Color("#203b47"),Color("#355460"),6,8))
	buy.disabled=sim.state.stock[service]>180 or sim.state.money<sim.supply_cost(service)
	section.add_child(buy)
	var separator=HSeparator.new()
	separator.add_theme_stylebox_override("separator",style(Color("#203640"),Color.TRANSPARENT,0,0))
	separator.custom_minimum_size.y=8
	section.add_child(separator)

func crew_for_service(service: int) -> int:
	for crew in sim.state.crews:
		if int(crew.service)==service:
			return int(crew.id)
	return 0

func open_staff_editor(crew_id: int, person_id=-1):
	editor_crew=crew_id
	selected_crew=crew_id
	editor_person=person_id
	pending_notice=""
	staff_editor()

func close_staff_editor():
	editor_crew=-1
	editor_person=-1
	pending_notice=""
	prep()

func choose_editor_crew(crew_id: int):
	editor_crew=crew_id
	selected_crew=crew_id
	pending_notice=""
	if editor_person>=0 and sim.employee_crew(editor_person)!=crew_id:
		pending_notice=sim.assignment_reason(editor_person,crew_id)
		notice_success=false
	staff_editor()

func staff_editor():
	compact_root()
	var crew: Dictionary=sim.state.crews[editor_crew]
	var heading=row(9)
	heading.add_child(qa(icon_button("back",close_staff_editor),"prep_back_editor"))
	var title=column(2)
	fill(title)
	title.add_child(label("Состав экипажа",21))
	title.add_child(label("Б"+str(editor_crew+1)+" · "+ROLE_SHORT[int(crew.service)],12,COLORS[int(crew.service)]))
	heading.add_child(title)
	heading.add_child(inline_label(str(crew.members.size())+" / 2",21,GREEN if crew.members.size()==2 else GOLD))
	root.add_child(heading)
	crew_selector(root,true)
	var problem=sim.crew_readiness_reason(editor_crew)
	root.add_child(label("Штат: %d сотрудников · два человека на экипаж." % sim.state.employees.size() if problem.is_empty() else problem,12,MUTED if problem.is_empty() else GOLD))
	var list=scroll_content(root)
	list.add_theme_constant_override("separation",7)
	var people=sim.state.employees.duplicate()
	people.sort_custom(func(a,b):return person_order(a,crew)<person_order(b,crew))
	for person in people:
		editor_person_row(list,person,crew)
	show_notice(root)
	root.add_child(qa(button("Готово",close_staff_editor,true,46),"prep_close_editor"))
	emit_android_layout()

func person_order(person: Dictionary, crew: Dictionary) -> int:
	if int(person.id)==editor_person:
		return -1
	if int(person.id) in crew.members:
		return int(person.id)
	if int(person.service)==int(crew.service):
		return 10+int(person.id)
	return 20+int(person.id)

func editor_person_row(parent: Container, person: Dictionary, crew: Dictionary):
	var id=int(person.id)
	var assigned=sim.employee_crew(id)
	var member=assigned==int(crew.id)
	var reason=sim.unassignment_reason(id,int(crew.id)) if member else sim.assignment_reason(id,int(crew.id))
	var section=panel(parent,Color("#18323c") if id==editor_person else Color("#132630"),Color.TRANSPARENT,8)
	var line=row(8)
	line.add_child(portrait(id,44,52))
	var text=column(2)
	fill(text)
	text.add_child(label(person.name,14))
	text.add_child(label(sim.catalog.roles[int(person.service)],11,COLORS[int(person.service)]))
	var state="В этом экипаже" if member else ("В резерве" if assigned<0 else "В экипаже Б"+str(assigned+1))
	if int(person.service)!=int(crew.service):
		state+=" · другой профиль"
	text.add_child(label(state,10,GREEN if member else (GOLD if assigned<0 else MUTED)))
	line.add_child(text)
	var action=qa(button("Снять" if member else "Назначить",remove_employee.bind(id,int(crew.id)) if member else assign_employee.bind(id,int(crew.id)),false,44),("prep_remove_employee_"+str(id)) if member else ("prep_assign_employee_"+str(id)+"_crew_"+str(int(crew.id))))
	action.add_theme_font_size_override("font_size",12)
	action.add_theme_stylebox_override("normal",style(Color("#27444d") if member else Color("#21533f"),Color.TRANSPARENT,6,7))
	action.disabled=not reason.is_empty()
	action.tooltip_text=reason
	line.add_child(action)
	section.add_child(line)

func show_notice(parent: Container):
	notice=label(pending_notice,12,GREEN if notice_success else GOLD)
	notice.visible=not pending_notice.is_empty()
	parent.add_child(notice)

func show_start_error(reason: String):
	# The persistent start status already shows this exact engine rejection.
	pending_notice="" if reason==sim.begin_reason() else reason
	notice_success=false
	editor_crew=-1
	prep()

func assign_employee(employee_id: int, crew_id: int):
	var reason=sim.assignment_reason(employee_id,crew_id)
	if not reason.is_empty() or not sim.assign_employee(employee_id,crew_id):
		pending_notice=reason if not reason.is_empty() else sim.assignment_reason(employee_id,crew_id)
		notice_success=false
	else:
		var saved=sim.save_game()
		pending_notice="Сотрудник назначен в Б"+str(crew_id+1) if saved else "Состав изменён. Не удалось сохранить прогресс."
		notice_success=saved
	editor_person=employee_id
	staff_editor()

func remove_employee(employee_id: int, crew_id: int):
	var reason=sim.unassignment_reason(employee_id,crew_id)
	if not reason.is_empty() or not sim.unassign_employee(employee_id,crew_id):
		pending_notice=reason if not reason.is_empty() else sim.unassignment_reason(employee_id,crew_id)
		notice_success=false
	else:
		var saved=sim.save_game()
		pending_notice="Сотрудник переведён в резерв" if saved else "Состав изменён. Не удалось сохранить прогресс."
		notice_success=saved
	editor_person=employee_id
	staff_editor()

func buy_materials(service: int):
	if sim.procure(service):
		var saved=sim.save_game()
		pending_notice="Материалы поступили на склад" if saved else "Закупка выполнена. Не удалось сохранить прогресс."
		notice_success=saved
		prep()

func maintain(id: int):
	if sim.maintain(id):
		var saved=sim.save_game()
		pending_notice="Машина обслужена и заправлена" if saved else "Машина обслужена. Не удалось сохранить прогресс."
		notice_success=saved
		prep()
