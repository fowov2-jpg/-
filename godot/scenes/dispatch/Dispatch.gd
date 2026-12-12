extends "res://ui/Screen.gd"

var clock: Label
var budget: Label
var call_title: Label
var call_detail: Label
var action: Button
var rack: HBoxContainer
var rack_labels: Array = []
var rack_buttons: Array = []
var speed_buttons: Array = []
var call_sheet: PanelContainer
var call_summary: Button
var call_open = true
var selected = -1
var playing = false
var speed = 1
var elapsed = 0.0

func set_speed(n: int):
	playing=n!=0
	speed=maxi(1,n)
	update_speed()

func update_speed():
	for i in range(speed_buttons.size()):
		var active=(not playing and i==0) or (playing and [0,1,2,4][i]==speed)
		speed_buttons[i].add_theme_stylebox_override("normal",style(Color("#245b49") if active else PANEL,GREEN if active else LINE,7,5))

func save_exit():
	sim.save_game()
	app.menu()

func dispatch_screen():
	clear("dispatch")
	root.offset_left=0
	root.offset_right=0
	root.offset_top=0
	root.offset_bottom=-8
	root.add_theme_constant_override("separation",5)
	var top=panel(root,Color("#122332"),Color("#2a4555"),9)
	var h=row(8)
	var left=column(0)
	fill(left)
	left.add_child(label("ДЕНЬ 01 · ДИСПЕТЧЕРСКАЯ",10,GREEN))
	clock=label("",24)
	left.add_child(clock)
	h.add_child(left)
	var right=column(0)
	right.custom_minimum_size.x=125
	right.add_child(inline_label("БЮДЖЕТ",10,MUTED))
	budget=inline_label("",16)
	right.add_child(budget)
	h.add_child(right)
	h.add_child(flat_button("≡",save_exit,42))
	top.add_child(h)
	var control=row(5)
	var wet=label("Дождь  +8°",12,MUTED)
	fill(wet)
	control.add_child(wet)
	speed_buttons=[]
	for n in [0,1,2,4]:
		var b=flat_button("Ⅱ" if n==0 else str(n)+"×",set_speed.bind(n),44)
		b.custom_minimum_size.y=38
		speed_buttons.append(b)
		control.add_child(b)
	top.add_child(control)
	update_speed()
	var map_holder=Control.new()
	map_holder.size_flags_vertical=Control.SIZE_EXPAND_FILL
	map_holder.custom_minimum_size.y=260
	root.add_child(map_holder)
	city=CityMap.new()
	city.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	map_holder.add_child(city)
	city.setup(sim)
	city.crew_selected.connect(select_crew)
	city.incident_selected.connect(on_incident_tap)
	city.fit_dispatch()
	city.resized.connect(city.fit_dispatch,CONNECT_ONE_SHOT)
	var map_tools=column(5)
	map_tools.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	map_tools.offset_left=-54
	map_tools.offset_right=-7
	map_tools.offset_top=8
	map_tools.add_child(flat_button("+",func():city.change_zoom(1.25,city.size/2)))
	map_tools.add_child(flat_button("−",func():city.change_zoom(0.8,city.size/2)))
	map_tools.add_child(flat_button("Ц",func():city.fit_dispatch()))
	map_holder.add_child(map_tools)
	var bottom=MarginContainer.new()
	bottom.add_theme_constant_override("margin_left",8)
	bottom.add_theme_constant_override("margin_right",8)
	root.add_child(bottom)
	var stack=column(6)
	bottom.add_child(stack)
	var rh=row(6)
	var available=label("ЭКИПАЖИ",10,MUTED)
	fill(available)
	rh.add_child(available)
	rh.add_child(inline_label("Машина → заявка",11,MUTED))
	stack.add_child(rh)
	rack=row(5)
	rack_buttons=[]
	rack_labels=[]
	for cr in sim.state.crews:
		var id=int(cr.id)
		var b=button("",select_crew.bind(id),false,62)
		fill(b)
		var b_body=row(5)
		b_body.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		b_body.offset_left=5
		b_body.offset_right=-5
		b_body.offset_top=5
		b_body.offset_bottom=-5
		b_body.mouse_filter=Control.MOUSE_FILTER_IGNORE
		b.add_child(b_body)
		b_body.add_child(image(art(int(cr.vehicle)),30,44))
		var texts=column(3)
		texts.mouse_filter=Control.MOUSE_FILTER_IGNORE
		fill(texts)
		texts.add_child(label("Б"+str(id+1),14,COLORS[id]))
		var status_label=label("",11)
		rack_labels.append(status_label)
		texts.add_child(status_label)
		b_body.add_child(texts)
		rack.add_child(b)
		rack_buttons.append(b)
	stack.add_child(rack)
	call_summary=button("Заявка",toggle_call,false,40)
	stack.add_child(call_summary)
	call_sheet=PanelContainer.new()
	call_sheet.add_theme_stylebox_override("panel",style(Color("#152b39"),Color("#456477"),10,10))
	stack.add_child(call_sheet)
	var sheet=column(7)
	call_sheet.add_child(sheet)
	call_title=label("",19)
	sheet.add_child(call_title)
	call_detail=label("",12,MUTED)
	sheet.add_child(call_detail)
	action=button("Назначить",send_crew,true,46)
	sheet.add_child(action)
	refresh()

func toggle_call():
	call_open=not call_open
	refresh()

func on_incident_tap():
	call_open=true
	if sim.reason(selected)=="":
		send_crew()
	else:
		refresh()

func select_crew(id: int):
	selected=id
	city.selected=id
	refresh()

func send_crew():
	if sim.dispatch(selected):
		sim.save_game()
	refresh()

func refresh():
	var minute=int(sim.state.minute)
	clock.text="%02d:%02d" % [8+floori(minute/60.0),minute%60]
	budget.text=money(sim.state.money)
	for i in range(rack_buttons.size()):
		var cr=sim.state.crews[i]
		rack_labels[i].text=STATUS[cr.status]
		rack_buttons[i].add_theme_stylebox_override("normal",style(Color("#244a40") if selected==i else PANEL,COLORS[i] if selected==i else LINE,8,4))
	if sim.state.calls.is_empty():
		call_summary.text="Нет активных заявок   •   "+str(sim.state.results.size())+"/3 выполнено"
		call_sheet.visible=false
		action.disabled=true
	else:
		var c=sim.state.calls[0]
		var status={"new":"ОЖИДАЕТ","travel":"В ПУТИ","repair":"РАБОТЫ"}
		call_summary.text=("▾  " if call_open else "▸  ")+status[c.status]+"  ·  "+ROLE_SHORT[int(c.service)]
		call_sheet.visible=call_open
		call_title.text=c.title
		var normative=maxi(0,int(c.due-sim.state.minute))
		call_detail.text=c.address+"\n"+sim.catalog.roles[int(c.service)]+" · срок "+str(normative)+" мин"
		if c.status!="new":
			call_detail.text+=" · осталось "+str(int(c.remaining))+" мин"
		else:
			var eta=int(c.travel+(c.rush if minute<90 or minute>390 else 0))
			call_detail.text+="\nПриоритет "+str(int(c.priority))+"/3 · "+str(int(c.quantity))+" компл. · ETA "+str(eta)+" мин"
		var reason=sim.reason(selected)
		action.disabled=reason!=""
		action.text="НАЗНАЧИТЬ Б"+str(selected+1)+"   ›" if reason=="" else reason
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
			call_open=true
			sim.save_game()
			update_speed()
		if sim.state.phase=="report":
			sim.save_game()
			app.report()
			return
		refresh()
		if not playing:
			break
	if city!=null:
		city.fraction=elapsed
		city.queue_redraw()

