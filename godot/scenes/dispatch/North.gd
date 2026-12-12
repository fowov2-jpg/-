extends "res://scenes/dispatch/Dispatch.gd"
const Map=preload("res://scenes/dispatch/NorthMap.gd")
var counters=[]
var wallet
var ticket=false
var speed_button
var crew_panel
var map_holder
var last_jobs=-1
var last_phase=""
var marker_hit
var selected_job=-1

func dispatch_screen():
	clear("dispatch")
	ticket=false
	call_open=false
	counters=[]
	root.offset_left=0
	root.offset_right=0
	root.offset_top=0
	root.offset_bottom=0
	root.add_theme_constant_override("separation",0)
	var hud=panel(root,Color("#031927"),Color.TRANSPARENT,8)
	hud.add_theme_constant_override("separation",5)
	var heading=row(5)
	hud.add_child(heading)
	var district=flat_button("Северный  ▾",app.office.bind(3),0)
	district.custom_minimum_size.y=36
	district.alignment=HORIZONTAL_ALIGNMENT_LEFT
	district.add_theme_font_size_override("font_size",17)
	district.add_theme_stylebox_override("normal",style(Color.TRANSPARENT,Color.TRANSPARENT,0,2))
	fill(district)
	heading.add_child(district)
	wallet=flat_button("",app.office.bind(4),110)
	wallet.custom_minimum_size.y=36
	wallet.add_theme_font_size_override("font_size",13)
	heading.add_child(wallet)
	var line=row(4)
	hud.add_child(line)
	var time=column(-2)
	time.custom_minimum_size.x=89
	time.add_child(label("День %d   ·   %+d°" % [sim.state.day,sim.catalog.weather.temperature],10,MUTED))
	clock=bold("",25)
	time.add_child(clock)
	time.add_child(label("Смена 08–16",10,MUTED))
	line.add_child(time)
	for name_text in ["Заявок","Активных","Свободно"]:
		var box=panel(line,Color("#092234"),LINE,4)
		fill(box.get_parent())
		box.add_child(bold(name_text,10,MUTED,true))
		var number=bold("",20,WHITE,true)
		box.add_child(number)
		counters.append(number)
	map_holder=Control.new()
	map_holder.size_flags_vertical=Control.SIZE_EXPAND_FILL
	map_holder.clip_contents=true
	root.add_child(map_holder)
	city=Map.new()
	map_holder.add_child(city)
	city.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	city.setup(self)
	var tools=column(3)
	map_holder.add_child(tools)
	tools.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	tools.grow_vertical=Control.GROW_DIRECTION_BEGIN
	tools.offset_left=8
	tools.offset_bottom=-101
	tools.offset_top=-101
	speed_button=flat_button("",cycle,44)
	tools.add_child(speed_button)
	tools.add_child(icon_button("plus",func():city.change_zoom(1.25,city.size/2)))
	tools.add_child(icon_button("minus",func():city.change_zoom(0.8,city.size/2)))
	tools.add_child(icon_button("center",city.fit_dispatch))
	var switch_view=icon_button("base",app.change_map)
	map_holder.add_child(switch_view)
	switch_view.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	switch_view.offset_left=-52
	switch_view.offset_right=-8
	switch_view.offset_top=8
	switch_view.offset_bottom=52
	switch_view.tooltip_text="План улиц"
	call_summary=flat_button("",open_ticket,0)
	map_holder.add_child(call_summary)
	call_summary.clip_text=true
	call_summary.add_theme_font_size_override("font_size",12)
	call_summary.add_theme_stylebox_override("normal",style(Color("#042234e9"),LINE,9,5))
	call_summary.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	call_summary.offset_left=8
	call_summary.offset_right=243
	call_summary.offset_top=8
	call_summary.offset_bottom=52
	crew_panel=MarginContainer.new()
	map_holder.add_child(crew_panel)
	crew_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	crew_panel.offset_top=-87
	crew_panel.offset_bottom=-9
	crew_panel.offset_left=8
	crew_panel.offset_right=-8
	var nav=row(1)
	root.add_child(nav)
	for i in range(5):
		var cb=[city.fit_dispatch,app.office.bind(1),app.office.bind(2),app.office.bind(3),save_exit][i]
		nav.add_child(icon_tab(["Карта","Заявки","Экипажи","База","Меню"][i],["map","jobs","people","bank","gear"][i],cb,i==0))
	if selected<0:
		selected=best()
	last_phase=""
	refresh()

func best():
	for cr in sim.state.crews:
		if sim.reason(cr.id)=="":
			return int(cr.id)
	if not sim.state.calls.is_empty():
		return int(sim.state.calls[0].get("crew",0))
	return 0

func cycle():
	if not playing:
		set_speed(1)
	elif speed==4:
		set_speed(0)
	else:
		set_speed(speed*2)

func update_speed():
	if is_instance_valid(speed_button):
		speed_button.text=str(speed)+"×" if playing else "▷"
		speed_button.add_theme_color_override("font_color",GREEN)

func select_crew(id:int):
	selected=id
	last_phase=""
	refresh()

func next_unit():
	select_crew((selected+1)%sim.state.crews.size())
	city.focus_unit(selected)

func refresh():
	if ticket:
		return
	if call_open:
		open_ticket()
		return
	var s=sim.state
	var minute=int(s.minute)
	clock.text="%02d:%02d" % [8+floori(minute/60.0),minute%60]
	wallet.text=money(s.money)+"   +"
	counters[0].text=str(s.calls.size())
	counters[1].text=str(s.calls.filter(func(c):return c.status!="new").size())
	counters[2].text=str(s.crews.filter(func(cr):return cr.status=="idle").size())
	call_summary.visible=not s.calls.is_empty()
	if call_summary.visible:
		var c=s.calls[0]
		call_summary.text=c.title+"   ·   %d мин" % (c.due-s.minute)
	var cr=s.crews[selected]
	if cr.status!=last_phase:
		last_phase=cr.status
		for item in crew_panel.get_children():
			crew_panel.remove_child(item)
			item.queue_free()
		crew_panel.add_child(crew_tile(cr,next_unit,STATUS[cr.status]+"   ·   Сменить экипаж",true,true))
	update_speed()
	city.queue_redraw()

func keep_incident_visible():
	if not ticket and is_instance_valid(city):
		city.fit_dispatch()

func open_ticket():
	if sim.state.calls.is_empty():
		return
	set_speed(0)
	ticket=true
	call_open=true
	var c=sim.state.calls[0]
	if sim.reason(selected)!="":
		selected=best()
	show_ticket()

func show_ticket():
	clear("incident")
	var c=sim.state.calls[0]
	var def=sim.catalog.scenarios[c.kind]
	root.offset_top=10
	root.add_theme_constant_override("separation",7)
	topbar("Заявка № %04d" % (c.id+1),dispatch_screen)
	var list=scroll_content(root)
	list.add_theme_constant_override("separation",7)
	var art_index={"water":0,"electric":1,"structure":2}.get(c.system,2)
	list.add_child(image(event_art(art_index),0,170,true))
	var urgency=row()
	var badge=panel(urgency,Color("#d62e49") if c.priority>1 else Color("#996021"),Color.TRANSPARENT,5)
	badge.add_child(inline_label("  Срочно  " if c.priority>1 else "  Плановая  ",12))
	stretch(urgency)
	var remaining=int(c.due-sim.state.minute)
	urgency.add_child(inline_label("До срока %d мин" % remaining if remaining>=0 else "Опоздание %d мин" % -remaining,12,MUTED))
	list.add_child(urgency)
	list.add_child(bold(c.title,22))
	list.add_child(label(c.address+"   ·   Жилой дом",13,MUTED))
	var desc=panel(list)
	desc.add_child(label(c.brief,13))
	var type_line=row()
	type_line.add_child(service_icon(c.service,18))
	var work_type=bold(ROLE_SHORT[int(c.service)]+"   /   "+c.work_label,11,MUTED)
	fill(work_type)
	type_line.add_child(work_type)
	list.add_child(type_line)
	var stats=row()
	list.add_child(stats)
	for pair in [["Награда",money(c.reward),GREEN],["Приоритет",["Обычный","Высокий","Срочный"][clampi(c.priority-1,0,2)],Color("#ff6775")],["Работы","~ %d мин" % c.work_minutes,WHITE]]:
		var block=column(1)
		fill(block)
		block.add_child(label(pair[0],11,MUTED))
		block.add_child(bold(pair[1],13,pair[2]))
		stats.add_child(block)
	list.add_child(bold("ТРЕБУЕМЫЙ СОСТАВ",11))
	var team=panel(list,PANEL,LINE,8)
	team.add_child(bold("%s   ·   2 сотрудника   ·   %d компл." % [ROLE_SHORT[int(c.service)],c.quantity],13))
	list.add_child(bold("ПОДХОДЯЩИЕ ЭКИПАЖИ" if c.status=="new" else "ИСПОЛНИТЕЛЬ",11))
	for cr in sim.state.crews:
		if cr.service!=c.service or (c.status!="new" and c.crew!=cr.id):
			continue
		var problem=sim.reason(cr.id)
		var eta=c.travel+(c.rush if sim.state.minute<90 or sim.state.minute>390 else 0)
		var detail="%d мин  ·  на базе" % eta if problem=="" else problem
		if c.status!="new":
			detail=STATUS[cr.status]+"   ·   %d мин" % sim.stage_remaining(c)
		var item=crew_tile(cr,pick_crew.bind(cr.id),detail,selected==cr.id,true)
		list.add_child(item)
	list.add_child(button("Разговор с жителем",app.office.bind(1)))
	if c.status=="new":
		var valid=sim.reason(selected)==""
		action=action_icon(button("Отправить АВР-%02d" % (selected+1) if valid else "Нет свободной бригады",send_crew,true,55),"send")
		action.disabled=not valid
		root.add_child(action)
	else:
		root.add_child(button("Вернуться на карту",dispatch_screen,true,55))

func pick_crew(id):
	selected=id
	show_ticket()

func send_crew():
	if sim.dispatch(selected):
		var saved=sim.save_game()
		dispatch_screen()
		if saved:
			set_speed(1)
		else:
			call_summary.text="Не удалось сохранить выезд"
		if OS.is_debug_build() and OS.has_feature("android"):
			app.debug_buttons_after_layout(self)

func _process(delta):
	if not playing or ticket:
		return
	elapsed+=delta*speed
	while elapsed>=1:
		elapsed-=1
		var previous=sim.state.cursor
		sim.tick()
		if sim.state.phase=="report":
			sim.save_game()
			app.report()
			return
		if previous!=sim.state.cursor or sim.handoff:
			set_speed(0)
			notify_call()
			selected=best()
			last_phase=""
			city.fit_dispatch()
			sim.save_game()
		refresh()
		if not playing:
			break
	city.fraction=elapsed
	city.queue_redraw()
