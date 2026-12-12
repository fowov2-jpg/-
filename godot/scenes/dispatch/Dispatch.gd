extends "res://ui/Screen.gd"

var clock: Label
var budget: Label
var call_title: Label
var call_detail: Label
var call_work: Label
var call_icon: TextureRect
var action: Button
var rack_labels: Array=[]
var rack_buttons: Array=[]
var speed_buttons: Array=[]
var stage_labels: Array=[]
var call_sheet: PanelContainer
var crew_sheet: PanelContainer
var crew_title: Label
var crew_detail: Label
var crew_image: TextureRect
var progress: ProgressBar
var status_line: Label
var stage_time: Label
var response: Label
var candidate: Button
var call_summary: Button
var toast: PanelContainer
var toast_title: Label
var toast_detail: Label
var toast_seconds=0.0
var seen_results=0
var call_open=false
var selected=-1
var playing=false
var speed=1
var elapsed=0.0
var layout_pending=false
var layout_focus_pending=false

func set_speed(n: int):
	playing=n!=0
	speed=maxi(1,n)
	update_speed()

func update_speed():
	for i in range(speed_buttons.size()):
		var active=(not playing and i==0) or (playing and [0,1,2,4][i]==speed)
		speed_buttons[i].add_theme_stylebox_override("normal",style(Color("#287c5b") if active else Color("#172b37"),Color.TRANSPARENT,5,4))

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
			show_notice("Не удалось сохранить","Смена остаётся открытой. Попробуйте ещё раз.",false)
		d.queue_free(),CONNECT_DEFERRED)
	d.canceled.connect(d.queue_free)
	d.popup_centered()

func dispatch_screen():
	clear("dispatch")
	root.offset_left=0
	root.offset_right=0
	root.offset_top=0
	root.offset_bottom=0
	root.add_theme_constant_override("separation",0)
	seen_results=sim.state.results.size()

	var top=panel(root,Color("#10232d"),Color.TRANSPARENT,7)
	var h=row(8)
	var left=column(0)
	fill(left)
	left.add_child(inline_label("СМЕНА "+str(int(sim.state.day))+" · "+sim.catalog.weather.label.to_upper()+" "+("%+d" % int(sim.catalog.weather.temperature))+"°",9,MUTED))
	clock=inline_label("",23)
	left.add_child(clock)
	h.add_child(left)
	var right=column(0)
	right.add_child(inline_label("СРЕДСТВА УК",9,MUTED))
	budget=inline_label("",16)
	right.add_child(budget)
	h.add_child(right)
	h.add_child(icon_button("menu",save_exit,42,44))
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
	city.resized.connect(initial_camera,CONNECT_ONE_SHOT)
	call_deferred("initial_camera")

	var controls=PanelContainer.new()
	controls.add_theme_stylebox_override("panel",style(Color("#142a35f5"),Color("#3d535e"),8,3))
	map_holder.add_child(controls)
	controls.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	controls.offset_left=8
	controls.offset_top=8
	var control=row(1)
	controls.add_child(control)
	for n in [0,1,2,4]:
		var b=icon_button("pause",set_speed.bind(n),42,44) if n==0 else flat_button(str(n)+"×",set_speed.bind(n),42)
		speed_buttons.append(b)
		control.add_child(b)
	update_speed()

	var map_tools=column(3)
	map_holder.add_child(map_tools)
	map_tools.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	map_tools.offset_left=-52
	map_tools.offset_right=-8
	map_tools.offset_top=8
	map_tools.add_child(icon_button("plus",func():city.change_zoom(1.25,city.size/2)))
	map_tools.add_child(icon_button("minus",func():city.change_zoom(0.8,city.size/2)))
	map_tools.add_child(icon_button("center",func():city.fit_dispatch()))
	if sim.state.region==0 and sim.state.district==0:
		map_tools.add_child(icon_button("base",app.change_map))

	# The compact dock always names the active task and each crew's real phase.
	var stack=panel(root,Color("#10232d"),Color.TRANSPARENT,5)
	stack.add_theme_constant_override("separation",3)
	call_summary=button("",toggle_call,false,44)
	call_summary.alignment=HORIZONTAL_ALIGNMENT_LEFT
	call_summary.clip_text=true
	call_summary.add_theme_font_size_override("font_size",13)
	call_summary.add_theme_stylebox_override("normal",style(Color("#1a3540"),Color.TRANSPARENT,6,9))
	call_summary.add_theme_constant_override("icon_max_width",18)
	map_holder.add_child(call_summary)
	call_summary.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	call_summary.offset_left=8
	call_summary.offset_top=64
	call_summary.offset_right=284
	call_summary.offset_bottom=108
	call_summary.visible=true
	var rack=row(4)
	for cr in sim.state.crews:
		var id=int(cr.id)
		var b=button("",select_crew.bind(id),false,54)
		fill(b)
		var body=row(5)
		body.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		body.offset_left=7
		body.offset_right=-5
		body.offset_top=5
		body.offset_bottom=-5
		body.mouse_filter=Control.MOUSE_FILTER_IGNORE
		b.add_child(body)
		body.add_child(service_icon(int(cr.service),20))
		var texts=column(0)
		texts.mouse_filter=Control.MOUSE_FILTER_IGNORE
		fill(texts)
		texts.add_child(inline_label("Б"+str(id+1),15,COLORS[int(cr.service)]))
		var state_label=label("",11,MUTED)
		rack_labels.append(state_label)
		texts.add_child(state_label)
		body.add_child(texts)
		rack.add_child(b)
		rack_buttons.append(b)
	crew_strip(stack,rack)
	app.navigation(stack,0)

	call_sheet=bottom_sheet(map_holder,244)
	var sheet=column(7)
	call_sheet.add_child(sheet)
	var head=row(8)
	call_icon=image(load("res://assets/ui/power.svg"),28,28)
	call_icon.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	head.add_child(call_icon)
	var titles=column(1)
	fill(titles)
	status_line=label("",10,GOLD)
	titles.add_child(status_line)
	call_title=label("",18)
	titles.add_child(call_title)
	head.add_child(titles)
	head.add_child(icon_button("close",close_call,44,44))
	sheet.add_child(head)
	call_detail=label("",13,WHITE)
	sheet.add_child(call_detail)
	response=label("",12,GOLD)
	sheet.add_child(response)
	candidate=button("",choose_candidate,false,46)
	candidate.alignment=HORIZONTAL_ALIGNMENT_LEFT
	candidate.add_theme_font_size_override("font_size",13)
	candidate.add_theme_stylebox_override("normal",style(Color("#223e46"),Color.TRANSPARENT,6,9))
	sheet.add_child(candidate)
	var stages=row(4)
	for title in ["1  В пути","2  Осмотр","3  Работы"]:
		var l=label(title,11,MUTED)
		fill(l)
		stages.add_child(l)
		stage_labels.append(l)
	sheet.add_child(stages)
	var work_row=row(6)
	call_work=label("",12,MUTED)
	fill(call_work)
	work_row.add_child(call_work)
	stage_time=inline_label("",12,GREEN)
	work_row.add_child(stage_time)
	sheet.add_child(work_row)
	progress=ProgressBar.new()
	progress.max_value=100
	progress.show_percentage=false
	progress.custom_minimum_size.y=5
	progress.add_theme_stylebox_override("background",style(Color("#0b1c25"),Color.TRANSPARENT,3,0))
	progress.add_theme_stylebox_override("fill",style(GREEN,Color.TRANSPARENT,3,0))
	sheet.add_child(progress)
	action=button("Отправить бригаду",send_crew,true,46)
	sheet.add_child(action)

	crew_sheet=bottom_sheet(map_holder,94)
	var crew_body=row(10)
	crew_sheet.add_child(crew_body)
	crew_image=image(art(0),34,62)
	crew_body.add_child(crew_image)
	var crew_text=column(3)
	fill(crew_text)
	crew_title=label("",15,WHITE)
	crew_detail=label("",11,MUTED)
	crew_text.add_child(crew_title)
	crew_text.add_child(crew_detail)
	crew_body.add_child(crew_text)
	crew_body.add_child(icon_button("center",focus_selected))
	crew_body.add_child(icon_button("close",clear_selection))

	toast=PanelContainer.new()
	toast.add_theme_stylebox_override("panel",style(Color("#173e32f7"),Color("#538c72"),8,10))
	toast.mouse_filter=Control.MOUSE_FILTER_IGNORE
	map_holder.add_child(toast)
	toast.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	toast.offset_left=8
	toast.offset_right=-62
	toast.offset_top=68
	var receipt=column(3)
	receipt.mouse_filter=Control.MOUSE_FILTER_IGNORE
	toast.add_child(receipt)
	toast_title=label("",14,WHITE)
	toast_detail=label("",12,GREEN)
	receipt.add_child(toast_title)
	receipt.add_child(toast_detail)
	toast.hide()
	refresh()

func bottom_sheet(parent: Control,height: float) -> PanelContainer:
	var p=PanelContainer.new()
	var s=style(Color("#132d38"),Color("#49616a"),12,12)
	s.shadow_color=Color(0,0,0,0.28)
	s.shadow_size=8
	s.shadow_offset=Vector2(0,-2)
	p.add_theme_stylebox_override("panel",s)
	parent.add_child(p)
	p.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	p.offset_left=7
	p.offset_right=-7
	p.offset_bottom=-7
	p.offset_top=-height
	p.grow_vertical=Control.GROW_DIRECTION_BEGIN
	return p

func initial_camera():
	if is_instance_valid(city):
		city.fit_dispatch()

func toggle_call():
	if sim.state.calls.is_empty():
		return
	call_open=not call_open
	refresh()
	if call_open:
		call_deferred("keep_incident_visible")

func close_call():
	call_open=false
	refresh()

func keep_incident_visible():
	request_map_layout(true)

func request_map_layout(focus=false):
	layout_focus_pending=layout_focus_pending or focus
	if layout_pending:
		return
	layout_pending=true
	# Hidden wrapped labels have provisional heights until container sorting.
	# Read the sheet only after two actual layout frames, including on pause.
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_inside_tree() or not is_instance_valid(city):
		layout_pending=false
		return
	# The sheet follows its content: inspection/repair have no empty action area.
	for sheet in [call_sheet,crew_sheet]:
		if sheet.visible:
			var content_height=sheet.get_combined_minimum_size().y
			sheet.offset_top=-content_height-7.0
			sheet.offset_bottom=-7.0
	await get_tree().process_frame
	layout_pending=false
	update_map_obstacles()
	if layout_focus_pending and call_open and not sim.state.calls.is_empty():
		city.ensure_visible(city.vec(sim.state.calls[0].point),34)
	layout_focus_pending=false

func on_incident_tap():
	call_open=true
	if sim.reason(selected)=="":
		send_crew()
	else:
		refresh()
		call_deferred("keep_incident_visible")

func select_crew(id: int):
	if id<0 or id>=sim.state.crews.size():
		return
	selected=id
	city.selected=id
	# Busy crews remain selectable for following their actual assignment.
	if not sim.state.calls.is_empty() and sim.state.crews[id].status in ["travel","inspection","repair"]:
		for task in sim.state.calls:
			if task.get("crew",-1)==id:
				sim.focus(task)
				break
		call_open=true
		request_map_layout(true)
	refresh()

func clear_selection():
	selected=-1
	city.selected=-1
	refresh()

func focus_selected():
	if selected<0:
		return
	city.focus_unit(selected)

func choose_candidate():
	if sim.state.calls.is_empty():
		return
	for cr in sim.state.crews:
		if sim.reason(int(cr.id))=="":
			select_crew(int(cr.id))
			return

func send_crew():
	if sim.dispatch(selected):
		call_open=true
		if not sim.save_game():
			show_notice("Бригада отправлена","Не удалось записать сохранение.",false)
	refresh()
	call_deferred("keep_incident_visible")

func show_notice(title: String,detail: String,success=true):
	toast_title.text=title
	toast_detail.text=detail
	toast_detail.add_theme_color_override("font_color",GREEN if success else GOLD)
	toast_seconds=6.0
	toast.show()

func receipt_for(result: Dictionary):
	var line="Заявка закрыта" if result.success else "Заявка не выполнена"
	if result.has("net"):
		line+=(" · +" if result.net>=0 else " · ")+money(result.net)
	if result.has("trust_delta"):
		line+=" · доверие дома "+("+" if result.trust_delta>=0 else "")+str(int(result.trust_delta))
	show_notice(result.title,line,bool(result.success))

func refresh():
	var minute=int(sim.state.minute)
	clock.text="%02d:%02d" % [8+floori(minute/60.0),minute%60]
	budget.text=money(sim.state.money)
	if sim.state.results.size()>seen_results:
		receipt_for(sim.state.results.back())
		seen_results=sim.state.results.size()
	for i in range(rack_buttons.size()):
		var cr=sim.state.crews[i]
		rack_labels[i].text=STATUS.get(cr.status,cr.status)
		rack_labels[i].add_theme_color_override("font_color",GREEN if cr.status=="idle" else (GOLD if cr.status in ["inspection","repair"] else WHITE))
		var s=style(Color("#254b43") if selected==i else Color("#192f3b"),Color.TRANSPARENT,6,4)
		s.border_color=COLORS[int(cr.service)]
		s.border_width_bottom=2 if selected==i else 0
		rack_buttons[i].add_theme_stylebox_override("normal",s)
	crew_sheet.visible=selected>=0 and not call_open
	if selected>=0:
		var cr=sim.state.crews[selected]
		crew_image.texture=art(int(cr.vehicle))
		crew_title.text="Б"+str(selected+1)+" · "+ROLE_SHORT[int(cr.service)]+" · "+STATUS.get(cr.status,cr.status)
		var names=[]
		for member in cr.members:
			names.append(sim.state.employees[int(member)].name.get_slice(" ",1))
		crew_detail.text=", ".join(names)
		if cr.status=="returning":
			crew_detail.text+="\nДо базы "+str(int(cr.return_remaining))+" мин"
		elif cr.status=="idle":
			crew_detail.text+="\nТопливо "+str(int(sim.state.vehicles[int(cr.vehicle)].fuel))+"%"
	if sim.state.calls.is_empty():
		call_summary.icon=load("res://assets/ui/check.svg")
		call_summary.text="Выполнено "+str(sim.state.results.size())+" / "+str(sim.catalog.plan.size())+"  ·  Дежурство"
		call_sheet.hide()
		call_open=false
		crew_sheet.visible=selected>=0
		action.disabled=true
	else:
		var c=sim.state.calls[0]
		var normative=int(c.due-sim.state.minute)
		var service=int(c.service)
		var status={"new":"ОЖИДАЕТ ВЫЕЗДА","travel":"В ПУТИ","inspection":"ОСМОТР ОБЪЕКТА","repair":"РЕМОНТ"}
		var role_icon=load("res://assets/ui/"+["water","power","repair"][service]+".svg")
		call_summary.icon=role_icon
		call_summary.text=c.title+"  ·  "+(str(maxi(0,normative))+" мин" if c.status=="new" else status.get(c.status,""))
		call_sheet.visible=call_open
		call_icon.texture=role_icon
		call_title.text=c.title
		status_line.text=status.get(c.status,"")+" · ПРИОРИТЕТ "+str(int(c.priority))
		status_line.add_theme_color_override("font_color",GOLD if normative<=0 or c.priority>=3 else COLORS[service])
		call_detail.text=c.address
		response.text=sim.catalog.roles[service]+" · "+str(int(c.quantity))+" компл. · "+("срок "+str(normative) if normative>=0 else "просрочка "+str(-normative))+" мин"
		progress.visible=c.status!="new"
		action.visible=c.status=="new"
		candidate.visible=c.status=="new"
		var current_stage=["travel","inspection","repair"].find(c.status)
		for i in range(stage_labels.size()):
			stage_labels[i].add_theme_color_override("font_color",GREEN if i<current_stage else (WHITE if i==current_stage else Color("#6e8997")))
		if c.status=="new":
			var eta=int(c.travel+(c.rush if minute<90 or minute>390 else 0))
			var eligible=-1
			for cr in sim.state.crews:
				if sim.reason(int(cr.id))=="":
					eligible=int(cr.id)
					break
			candidate.disabled=eligible<0
			candidate.text="Б"+str(eligible+1)+" · "+ROLE_SHORT[service]+"    /    "+str(eta)+" мин до объекта" if eligible>=0 else "Нет готовой профильной бригады"
			var reason=sim.reason(selected)
			action.disabled=reason!=""
			action.text="Отправить Б"+str(selected+1)+" · "+str(eta)+" мин" if reason=="" else "Выберите подходящую бригаду"
			call_work.text=reason if selected>=0 and reason!="" else c.work_label
			call_work.add_theme_color_override("font_color",GOLD if selected>=0 and reason!="" else MUTED)
			stage_time.text=""
		else:
			call_work.add_theme_color_override("font_color",MUTED)
			call_work.text={"travel":"Б"+str(int(c.get("crew",service))+1)+" едет к объекту","inspection":"Проверка причины и подготовка","repair":c.work_label}.get(c.status,"")
			stage_time.text=str(sim.stage_remaining(c))+" мин"
			progress.value=100.0*clampf(1.0-float(sim.stage_remaining(c))/maxf(1.0,sim.stage_total(c)),0.0,1.0)
	city.queue_redraw()
	request_map_layout()

func update_map_obstacles():
	if not is_instance_valid(city):
		return
	var occupied=call_sheet.size.y+14 if call_sheet.visible else (crew_sheet.size.y+14 if crew_sheet.visible else 0.0)
	city.bottom_occlusion=clampf(occupied,0.0,maxf(0.0,city.size.y-180.0))
	city.queue_redraw()

func _process(delta):
	if toast_seconds>0:
		toast_seconds-=delta
		if toast_seconds<=0:
			toast.hide()
	if not playing:
		return
	elapsed+=delta*speed
	while elapsed>=1.0:
		elapsed-=1.0
		var previous_cursor=sim.state.cursor
		sim.tick()
		if sim.state.cursor>previous_cursor or sim.handoff:
			notify_call()
			playing=false
			elapsed=0
			call_open=false
			sim.save_game()
			update_speed()
			call_deferred("initial_camera")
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

func notify_call():
	var sound=AudioStreamWAV.new()
	sound.format=AudioStreamWAV.FORMAT_16_BITS
	sound.mix_rate=22050
	var bytes=PackedByteArray()
	bytes.resize(14336)
	for i in range(7168):
		var n=i%3584
		var hz=660 if i<3584 else 880
		var gain=sin(n*PI/3584.0)
		bytes.encode_s16(i*2,roundi(2900*gain*gain*sin(n*TAU*hz/22050.0)))
	sound.data=bytes
	var player=AudioStreamPlayer.new()
	player.stream=sound
	add_child(player)
	player.finished.connect(player.queue_free)
	player.play()
