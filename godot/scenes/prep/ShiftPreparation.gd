extends "res://ui/Screen.gd"
const VehicleStage = preload("res://scenes/prep/VehicleStage.gd")
var prep_tab=0
var selected_crew=0
var notice: Label
var pending_notice=""

func select_prep_tab(n: int):
	app.select_prep_tab(n)

func prep():
	clear("prep")
	header("Подготовка смены","УК «УЮТ»  /  ДЕНЬ 01",app.district)
	var stats=row(6)
	var c=column(1)
	fill(c)
	c.add_child(label("Средства компании",11,MUTED))
	c.add_child(label(money(sim.state.money),22,WHITE))
	stats.add_child(c)
	var time=column(1)
	time.add_child(inline_label("08:00 — 16:00",14,WHITE))
	time.add_child(inline_label("Смена · 8 часов",11,MUTED))
	stats.add_child(time)
	root.add_child(stats)
	var tabs=row(2)
	var names=["Экипажи","Персонал","Материалы"]
	for i in range(3):
		var b=tab_button(names[i],select_prep_tab.bind(i),i==prep_tab)
		fill(b)
		tabs.add_child(b)
	root.add_child(tabs)
	if prep_tab==0:
		crew_selector(root)
	var list=scroll_content(root)
	list.add_theme_constant_override("separation",12)
	if prep_tab==0:
		crew_card(list,sim.state.crews[selected_crew])
	elif prep_tab==1:
		var h=row()
		var title=label("Команда смены",18)
		fill(title)
		h.add_child(title)
		h.add_child(inline_label(str(sim.state.employees.size())+" человек",12,MUTED))
		list.add_child(h)
		for p in sim.state.employees:
			person_card(list,p)
	else:
		list.add_child(label("Склад материалов",18))
		list.add_child(label("Запас каждой службы — до 200 комплектов.",12,MUTED))
		for service in range(3):
			material_card(list,service)
	var ready_count=0
	for cr in sim.state.crews:
		if readiness(cr).is_empty():
			ready_count+=1
	notice=label(pending_notice,12,GOLD)
	notice.visible=not pending_notice.is_empty()
	root.add_child(notice)
	var foot=row(8)
	foot.add_child(icon("check" if ready_count==sim.state.crews.size() else "warning",18))
	var ready_label=label("Готовы к выезду: "+str(ready_count)+" из "+str(sim.state.crews.size()),12,GREEN if ready_count==sim.state.crews.size() else GOLD)
	fill(ready_label)
	foot.add_child(ready_label)
	root.add_child(foot)
	root.add_child(button("Начать смену",app.start_game,true,52))

func crew_selector(list: Container):
	var choices=row(6)
	for cr in sim.state.crews:
		var id=int(cr.id)
		var selected=id==selected_crew
		var b=button("",choose_crew.bind(id),false,62)
		fill(b)
		var box_style=style(Color("#243f45") if selected else Color("#172934"),Color.TRANSPARENT,8,7)
		box_style.border_width_bottom=2 if selected else 0
		box_style.border_color=COLORS[int(cr.service)]
		b.add_theme_stylebox_override("normal",box_style)
		var m=MarginContainer.new()
		m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		m.add_theme_constant_override("margin_left",9)
		m.add_theme_constant_override("margin_right",7)
		m.add_theme_constant_override("margin_top",8)
		m.add_theme_constant_override("margin_bottom",8)
		m.mouse_filter=Control.MOUSE_FILTER_IGNORE
		b.add_child(m)
		var r=row(7)
		r.mouse_filter=Control.MOUSE_FILTER_IGNORE
		m.add_child(r)
		r.add_child(service_icon(int(cr.service),22))
		var info=column(1)
		info.mouse_filter=Control.MOUSE_FILTER_IGNORE
		fill(info)
		info.add_child(label("Б"+str(id+1),17,WHITE))
		info.add_child(label("Готова" if readiness(cr).is_empty() else "Проверить",10,GREEN if readiness(cr).is_empty() else GOLD))
		r.add_child(info)
		choices.add_child(b)
	list.add_child(choices)

func choose_crew(id: int):
	selected_crew=id
	pending_notice=""
	prep()

func readiness(cr: Dictionary) -> String:
	var v=sim.state.vehicles[int(cr.vehicle)]
	if v.condition<20:
		return "Требуется обслуживание машины"
	var quantity=0
	var fuel=0.0
	for task in sim.catalog.plan:
		if int(task.service)==int(cr.service):
			quantity+=int(task.quantity)
			fuel+=float(task.fuel)
	if v.fuel<fuel:
		return "Не хватает топлива на смену"
	if sim.state.stock[int(cr.service)]<quantity:
		return "Пополните запас материалов"
	if cr.members.is_empty():
		return "В бригаде нет сотрудников"
	for id in cr.members:
		var person=sim.state.employees[int(id)]
		if person.fatigue>90:
			return "Сотрудникам нужен отдых"
		if int(person.service)!=int(cr.service):
			return "Проверьте специализацию сотрудников"
	return ""

func crew_card(list: Container, cr: Dictionary):
	var id=int(cr.service)
	var v=sim.state.vehicles[int(cr.vehicle)]
	var m=sim.catalog.models.filter(func(x):return x.id==v.model)[0]
	var title=row(8)
	title.add_child(service_icon(id,24))
	var heading=label(ROLE_SHORT[id],23,WHITE)
	fill(heading)
	title.add_child(heading)
	title.add_child(inline_label("БРИГАДА Б"+str(int(cr.id)+1),11,COLORS[id]))
	list.add_child(title)
	var vehicle=panel(list,Color("#192d37"),Color.TRANSPARENT,12)
	var body=row(15)
	var stage=VehicleStage.new()
	stage.texture=art(int(cr.vehicle))
	stage.accent=COLORS[id]
	stage.custom_minimum_size=Vector2(124,196)
	body.add_child(stage)
	var detail=column(10)
	fill(detail)
	detail.add_child(label(m.name,17,WHITE))
	detail.add_child(label("МАШИНА Б"+str(int(cr.id)+1),10,MUTED))
	var readiness_text=readiness(cr)
	detail.add_child(label("Готова к выезду" if readiness_text.is_empty() else readiness_text,13,GREEN if readiness_text.is_empty() else GOLD))
	stretch(detail)
	var indicators=column(10)
	meter(indicators,"Топливо",v.fuel,GREEN)
	meter(indicators,"Состояние",v.condition,COLORS[id])
	detail.add_child(indicators)
	body.add_child(detail)
	vehicle.add_child(body)
	if v.fuel<100 or v.condition<100:
		var b=button("ТО и заправка · "+money(sim.maintenance_cost(int(cr.vehicle))),maintain.bind(int(cr.vehicle)),false,44)
		b.disabled=sim.state.money<sim.maintenance_cost(int(cr.vehicle))
		vehicle.add_child(b)
	var crew_heading=row(8)
	var crew_title=label("Состав экипажа",16)
	fill(crew_title)
	crew_heading.add_child(crew_title)
	crew_heading.add_child(inline_label(str(cr.members.size())+" сотрудника",11,MUTED))
	list.add_child(crew_heading)
	var crew_list=column(8)
	list.add_child(crew_list)
	for member in cr.members:
		var person=sim.state.employees[int(member)]
		var r=row(10)
		r.add_child(portrait(int(member),47,56))
		var c=column(3)
		fill(c)
		c.add_child(label(person.name,16))
		c.add_child(label(sim.catalog.roles[int(person.service)]+" · ур. "+str(int(person.level))+"/5",12,COLORS[id]))
		c.add_child(label("Усталость "+str(int(person.fatigue))+"%",11,MUTED if person.fatigue<=30 else GOLD))
		r.add_child(c)
		crew_list.add_child(r)
	var supplies=panel(list,Color("#152832"),Color.TRANSPARENT,10)
	var sr=row(8)
	var stock_label=label("Материалы для выезда",12,MUTED)
	fill(stock_label)
	sr.add_child(stock_label)
	sr.add_child(inline_label(str(int(sim.state.stock[id]))+" компл.",15,COLORS[id]))
	supplies.add_child(sr)
	# Actual shared service stock. This is not a fictional vehicle inventory.

func person_card(list: Container, person: Dictionary):
	var p=panel(list,Color("#192d37"),Color.TRANSPARENT,12)
	var h=row(12)
	h.add_child(portrait(int(person.id),68,81))
	var c=column(5)
	fill(c)
	c.add_child(label(person.name,18))
	c.add_child(label(sim.catalog.roles[int(person.service)],13,COLORS[int(person.service)]))
	c.add_child(label("Стаж "+str(int(sim.catalog.people[int(person.id)][4]))+" лет · уровень "+str(int(person.level))+"/5",12,MUTED))
	var crew_name="Без бригады"
	for cr in sim.state.crews:
		if person.id in cr.members:
			crew_name="Бригада Б"+str(int(cr.id)+1)
			break
	c.add_child(label(crew_name,12,GREEN))
	h.add_child(c)
	p.add_child(h)
	var status=row(8)
	var text=label("Готов к смене" if person.fatigue<=90 else "Нужен отдых",12,GREEN if person.fatigue<=90 else GOLD)
	fill(text)
	status.add_child(text)
	status.add_child(inline_label("Усталость "+str(int(person.fatigue))+"%",11,MUTED))
	p.add_child(status)

func material_card(list: Container, service: int):
	var p=panel(list,Color("#192d37"),Color.TRANSPARENT,13)
	var h=row(10)
	h.add_child(service_icon(service,30))
	var c=column(2)
	fill(c)
	c.add_child(label(ROLE_SHORT[service],18,COLORS[service]))
	c.add_child(label("Комплекты материалов",11,MUTED))
	h.add_child(c)
	var quantity=row(4)
	quantity.add_child(inline_label(str(int(sim.state.stock[service])),25,WHITE))
	quantity.add_child(inline_label("/ 200",11,MUTED))
	h.add_child(quantity)
	p.add_child(h)
	var supply_bar=ProgressBar.new()
	supply_bar.max_value=200
	supply_bar.value=sim.state.stock[service]
	supply_bar.show_percentage=false
	supply_bar.custom_minimum_size.y=4
	supply_bar.add_theme_stylebox_override("background",style(Color("#0b1821"),Color.TRANSPARENT,2,0))
	supply_bar.add_theme_stylebox_override("fill",style(COLORS[service],Color.TRANSPARENT,2,0))
	p.add_child(supply_bar)
	var buy=button("Купить 20  ·  "+money(sim.supply_cost(service)),buy_materials.bind(service),false,44)
	buy.add_theme_stylebox_override("normal",style(Color("#223e4b"),Color("#365665"),6,8))
	buy.add_theme_stylebox_override("hover",style(Color("#2b5060"),Color("#527583"),6,8))
	buy.disabled=sim.state.stock[service]>180 or sim.state.money<sim.supply_cost(service)
	p.add_child(buy)

func buy_materials(service: int):
	if sim.procure(service):
		var saved=sim.save_game()
		pending_notice="Материалы поступили на склад" if saved else "Закупка выполнена. Не удалось сохранить прогресс."
		prep()

func maintain(id: int):
	if sim.maintain(id):
		var saved=sim.save_game()
		pending_notice="Машина обслужена и заправлена" if saved else "Машина обслужена. Не удалось сохранить прогресс."
		prep()
