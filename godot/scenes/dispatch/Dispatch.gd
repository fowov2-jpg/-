extends "res://ui/Screen.gd"

var clock: Label
var budget: Label
var call_title: Label
var call_detail: Label
var call_work: Label
var call_icon: TextureRect
var action: Button
var rack_labels: Array = []
var rack_buttons: Array = []
var speed_buttons: Array = []
var call_sheet: PanelContainer
var progress: ProgressBar
var status_line: Label
var call_summary: Button
var call_open=false
var selected=-1
var playing=false
var speed=1
var elapsed=0.0

func set_speed(n: int):
	playing=n!=0
	speed=maxi(1,n)
	update_speed()

func update_speed():
	for i in range(speed_buttons.size()):
		var active=(not playing and i==0) or (playing and [0,1,2,4][i]==speed)
		speed_buttons[i].add_theme_stylebox_override("normal",style(Color("#2b7356") if active else Color("#192d38"),Color.TRANSPARENT,5,5))

func save_exit():
	set_speed(0)
	var d=ConfirmationDialog.new()
	d.title="Смена на паузе"
	d.dialog_text="Сохранить смену и выйти в главное меню?"
	d.ok_button_text="Сохранить и выйти"
	d.cancel_button_text="Остаться"
	add_child(d)
	d.confirmed.connect(func():
		if sim.save_game():
			app.menu()
		else:
			var error=AcceptDialog.new()
			error.title="Сохранение не удалось"
			error.dialog_text="Смена остаётся открытой. Повторите сохранение."
			add_child(error)
			error.confirmed.connect(error.queue_free)
			error.popup_centered()
		d.queue_free())
	d.canceled.connect(d.queue_free)
	d.popup_centered()

func dispatch_screen():
	clear("dispatch")
	root.offset_left=0
	root.offset_right=0
	root.offset_top=0
	root.offset_bottom=0
	root.add_theme_constant_override("separation",0)

	# Single compact clock/budget bar. Playback and camera controls float on the map.
	var top=panel(root,Color("#101e29"),Color.TRANSPARENT,7)
	var h=row(12)
	var left=column(0)
	fill(left)
	var weather=sim.catalog.weather
	left.add_child(inline_label("СМЕНА 01  ·  "+weather.label.to_upper()+" "+("%+d" % int(weather.temperature))+"°",10,MUTED))
	clock=inline_label("",24)
	left.add_child(clock)
	h.add_child(left)
	var right=column(1)
	right.add_child(inline_label("БЮДЖЕТ",10,MUTED))
	budget=inline_label("",17)
	right.add_child(budget)
	h.add_child(right)
	h.add_child(icon_button("menu",save_exit))
	top.add_child(h)

	var map_holder=Control.new()
	map_holder.size_flags_vertical=Control.SIZE_EXPAND_FILL
	map_holder.custom_minimum_size.y=300
	root.add_child(map_holder)
	city=CityMap.new()
	city.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	map_holder.add_child(city)
	city.setup(sim)
	city.crew_selected.connect(select_crew)
	city.incident_selected.connect(on_incident_tap)
	city.fit_dispatch()
	city.resized.connect(city.fit_dispatch,CONNECT_ONE_SHOT)

	var controls=PanelContainer.new()
	controls.add_theme_stylebox_override("panel",style(Color("#142832f2"),Color.TRANSPARENT,7,3))
	map_holder.add_child(controls)
	controls.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	controls.offset_left=8
	controls.offset_top=8
	var control=row(2)
	controls.add_child(control)
	speed_buttons=[]
	for n in [0,1,2,4]:
		var b=icon_button("pause",set_speed.bind(n),44,44) if n==0 else flat_button(str(n)+"×",set_speed.bind(n),44)
		speed_buttons.append(b)
		control.add_child(b)
	update_speed()

	var tools_panel=PanelContainer.new()
	tools_panel.add_theme_stylebox_override("panel",style(Color("#142832f2"),Color.TRANSPARENT,7,3))
	map_holder.add_child(tools_panel)
	tools_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	tools_panel.offset_left=-58
	tools_panel.offset_right=-8
	tools_panel.offset_top=8
	var map_tools=column(2)
	tools_panel.add_child(map_tools)
	map_tools.add_child(icon_button("plus",func():city.change_zoom(1.25,city.size/2)))
	map_tools.add_child(icon_button("minus",func():city.change_zoom(0.8,city.size/2)))
	map_tools.add_child(icon_button("center",func():city.fit_dispatch()))

	# One continuous dock, no stack of framed cards.
	var stack=panel(root,Color("#111f2a"),Color.TRANSPARENT,5)
	stack.add_theme_constant_override("separation",3)
	call_summary=button("",toggle_call,false,44)
	call_summary.alignment=HORIZONTAL_ALIGNMENT_LEFT
	call_summary.clip_text=true
	call_summary.add_theme_font_size_override("font_size",14)
	call_summary.add_theme_stylebox_override("normal",style(Color("#1b303a"),Color.TRANSPARENT,5,8))
	call_summary.add_theme_constant_override("icon_max_width",19)
	stack.add_child(call_summary)
	var rack=row(2)
	rack_buttons=[]
	rack_labels=[]
	for cr in sim.state.crews:
		var id=int(cr.id)
		var b=button("",select_crew.bind(id),false,57)
		fill(b)
		var body=row(5)
		body.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		body.offset_left=6
		body.offset_right=-6
		body.offset_top=5
		body.offset_bottom=-5
		body.mouse_filter=Control.MOUSE_FILTER_IGNORE
		b.add_child(body)
		body.add_child(image(art(int(cr.vehicle)),27,44))
		var texts=column(2)
		texts.mouse_filter=Control.MOUSE_FILTER_IGNORE
		fill(texts)
		texts.add_child(inline_label("Б"+str(id+1),15,COLORS[int(cr.service)]))
		var sl=label("",11,MUTED)
		rack_labels.append(sl)
		texts.add_child(sl)
		body.add_child(texts)
		rack.add_child(b)
		rack_buttons.append(b)
	stack.add_child(rack)

	call_sheet=PanelContainer.new()
	call_sheet.add_theme_stylebox_override("panel",style(Color("#142934"),Color("#52716e"),10,12))
	map_holder.add_child(call_sheet)
	call_sheet.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	call_sheet.offset_left=8
	call_sheet.offset_right=-8
	call_sheet.offset_bottom=-8
	call_sheet.offset_top=-216
	call_sheet.grow_vertical=Control.GROW_DIRECTION_BEGIN
	var sheet=column(5)
	call_sheet.add_child(sheet)
	var head=row(8)
	call_icon=image(load("res://assets/ui/power.svg"),30,30)
	call_icon.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	head.add_child(call_icon)
	var titles=column(2)
	fill(titles)
	status_line=label("",10,GREEN)
	titles.add_child(status_line)
	call_title=label("",19)
	titles.add_child(call_title)
	head.add_child(titles)
	head.add_child(icon_button("close",toggle_call))
	sheet.add_child(head)
	call_detail=label("",13,WHITE)
	sheet.add_child(call_detail)
	call_work=label("",12,MUTED)
	call_work.max_lines_visible=2
	sheet.add_child(call_work)
	progress=ProgressBar.new()
	progress.max_value=100
	progress.show_percentage=false
	progress.custom_minimum_size.y=5
	progress.add_theme_stylebox_override("background",style(Color("#0b1821"),Color.TRANSPARENT,2,0))
	progress.add_theme_stylebox_override("fill",style(GREEN,Color.TRANSPARENT,2,0))
	sheet.add_child(progress)
	action=button("Назначить",send_crew,true,46)
	sheet.add_child(action)
	refresh()

func toggle_call():
	if sim.state.calls.is_empty():
		return
	call_open=not call_open
	refresh()

func on_incident_tap():
	call_open=true
	if sim.reason(selected)=="":
		send_crew()
	else:
		refresh()

func select_crew(id: int):
	if id<0 or id>=sim.state.crews.size():
		return
	selected=id if sim.state.crews[id].status=="idle" else -1
	city.selected=selected
	refresh()

func send_crew():
	if sim.dispatch(selected):
		selected=-1
		city.selected=-1
		call_open=true
		sim.save_game()
	refresh()

func refresh():
	var minute=int(sim.state.minute)
	clock.text="%02d:%02d" % [8+floori(minute/60.0),minute%60]
	budget.text=money(sim.state.money)
	for i in range(rack_buttons.size()):
		var cr=sim.state.crews[i]
		rack_labels[i].text=STATUS[cr.status]
		rack_labels[i].add_theme_color_override("font_color",GREEN if cr.status=="idle" else (GOLD if cr.status=="repair" else WHITE))
		var s=style(Color("#27463f") if selected==i else Color("#192c37"),Color.TRANSPARENT,5,4)
		s.border_color=COLORS[int(cr.service)]
		s.border_width_bottom=2 if selected==i else 0
		rack_buttons[i].add_theme_stylebox_override("normal",s)
	if sim.state.calls.is_empty():
		call_summary.icon=load("res://assets/ui/check.svg")
		call_summary.text="Завершено "+str(sim.state.results.size())+"/"+str(sim.catalog.plan.size())+"  ·  Ожидание"
		call_sheet.visible=false
		action.disabled=true
	else:
		var c=sim.state.calls[0]
		var status={"new":"ОЖИДАЕТ","travel":"В ПУТИ","repair":"РАБОТЫ"}
		var normative=int(c.due-sim.state.minute)
		var service=int(c.service)
		var role_icon=load("res://assets/ui/"+["water","power","repair"][service]+".svg")
		call_summary.icon=role_icon
		call_summary.text=c.title+"  ·  "+(str(maxi(0,normative))+" мин" if c.status=="new" else status[c.status])
		call_sheet.visible=call_open
		call_icon.texture=role_icon
		call_title.text=c.title
		status_line.text=status[c.status]+"  /  ПРИОРИТЕТ "+str(int(c.priority))
		status_line.add_theme_color_override("font_color",GOLD if normative<=0 or c.priority>=3 else COLORS[service])
		call_detail.text=c.address+"\n"+sim.catalog.roles[service]+" · "+str(int(c.quantity))+" компл."
		call_work.text=c.work_label
		call_work.visible=true
		progress.visible=c.status!="new"
		action.visible=c.status=="new"
		if c.status=="new":
			var eta=int(c.travel+(c.rush if minute<90 or minute>390 else 0))
			var eligible=[]
			for cr in sim.state.crews:
				if sim.reason(int(cr.id))=="":
					eligible.append("Б"+str(int(cr.id)+1))
			call_detail.text+="\n"+("Готова "+", ".join(eligible)+"  ·  ETA "+str(eta)+" мин" if not eligible.is_empty() else "Нет подходящего экипажа")
			call_detail.text+="  ·  "+("Срок "+str(normative) if normative>=0 else "Просрочка "+str(-normative))+" мин"
			var reason=sim.reason(selected)
			action.disabled=reason!=""
			action.text="Назначить Б"+str(selected+1) if reason=="" else reason
		else:
			call_detail.text+="\n"+("Прибытие через " if c.status=="travel" else "Осталось работы ")+str(int(c.remaining))+" мин"
			progress.value=100.0*clampf(1.0-float(c.remaining)/maxf(1.0,c.total),0.0,1.0)
	city.queue_redraw()

func _process(delta):
	if not playing:
		return
	elapsed+=delta*speed
	while elapsed>=1.0:
		elapsed-=1.0
		var previous_cursor=sim.state.cursor
		sim.tick()
		if sim.state.cursor>previous_cursor:
			playing=false
			elapsed=0
			call_open=false
			sim.save_game()
			update_speed()
		if sim.state.phase=="report":
			sim.save_game()
			app.report()
			return
		city.fraction=elapsed
		refresh()
		if not playing:
			break
	if city!=null:
		city.fraction=elapsed
		city.queue_redraw()
