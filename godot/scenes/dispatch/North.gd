extends "res://scenes/dispatch/Dispatch.gd"
const Map=preload("res://scenes/dispatch/NorthMap.gd")
var wallet
var ticket=false
var dock
var tools
var strip
var live_detail
var resume_speed=0
var status_key=""
var banner
var banner_time=0.0

func dispatch_screen():
	clear("dispatch")
	root.offset_left=0
	root.offset_right=0
	root.offset_top=0
	root.offset_bottom=0
	root.add_theme_constant_override("separation",0)
	var hud=panel(root,Color("#031927"),Color.TRANSPARENT,6)
	hud.add_theme_constant_override("separation",2)
	var heading=row(5)
	hud.add_child(heading)
	var district=flat_button("Северный  ▾",app.office.bind(3),0)
	district.custom_minimum_size.y=34
	district.alignment=HORIZONTAL_ALIGNMENT_LEFT
	district.add_theme_font_size_override("font_size",18)
	district.add_theme_stylebox_override("normal",style(Color.TRANSPARENT,Color.TRANSPARENT,0,5))
	fill(district)
	heading.add_child(district)
	wallet=flat_button("",app.office.bind(4),121)
	wallet.custom_minimum_size.y=34
	wallet.add_theme_font_size_override("font_size",14)
	heading.add_child(wallet)
	var line=row(5)
	hud.add_child(line)
	clock=bold("",25)
	fill(clock)
	line.add_child(clock)
	for n in [0,1,2,4]:
		var b=icon_button("pause",choose_speed.bind(n),53,44) if n==0 else flat_button("×"+str(n),choose_speed.bind(n),56)
		b.add_theme_font_size_override("font_size",16)
		line.add_child(b)
		speed_buttons.append(b)
	var holder=Control.new()
	holder.size_flags_vertical=Control.SIZE_EXPAND_FILL
	holder.clip_contents=true
	root.add_child(holder)
	city=Map.new()
	holder.add_child(city)
	city.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	city.offset_bottom=-65
	city.setup(self)
	tools=column(4)
	holder.add_child(tools)
	tools.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	tools.grow_vertical=Control.GROW_DIRECTION_BEGIN
	tools.offset_left=8
	tools.offset_bottom=-84
	tools.offset_top=-84
	for key in ["plus","minus","center"]:
		var b=icon_button(key,zoom_map.bind(key))
		b.add_theme_stylebox_override("normal",style(Color("#062231f5"),LINE,9,6))
		tools.add_child(b)
	dock=VBoxContainer.new()
	holder.add_child(dock)
	dock.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	dock.grow_vertical=Control.GROW_DIRECTION_BEGIN
	dock.offset_left=7
	dock.offset_right=-7
	dock.offset_bottom=-7
	dock.offset_top=-7
	banner=button("",dismiss_banner)
	holder.add_child(banner)
	banner.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	banner.offset_left=10
	banner.offset_right=-10
	banner.offset_top=5
	banner.visible=false
	banner.clip_text=true
	banner.add_theme_font_size_override("font_size",13)
	var nav=row(3)
	root.add_child(nav)
	for i in range(5):
		var cb=[reset_map,next_job,app.office.bind(2),app.office.bind(3),save_exit][i]
		nav.add_child(icon_tab(["Карта","Заявки","Экипажи","База","Меню"][i],["map","jobs","people","bank","gear"][i],cb,i==0))
	seen_results=sim.state.results.size()
	refresh()

func zoom_map(key):
	if key=="center":
		city.fit_dispatch()
	else:
		city.change_zoom(1.35 if key=="plus" else 1/1.35,city.size*.5)

func choose_speed(n):
	if ticket:
		resume_speed=n
		close_ticket()
	else:
		set_speed(n)

func update_speed():
	for i in range(speed_buttons.size()):
		var b=speed_buttons[i]
		var active=[0,1,2,4][i]==(speed if playing else 0)
		b.add_theme_stylebox_override("normal",style(GREEN if active else PANEL,GREEN if active else LINE,8,3))
		b.add_theme_color_override("font_color",DARK if active else WHITE)
		b.add_theme_color_override("icon_normal_color",DARK if active else WHITE)

func eta(id):
	var c=sim.state.calls[0]
	var t=c.travel+(c.rush if sim.state.minute<90 or sim.state.minute>390 else 0)
	if sim.state.day==1:
		return int(t)
	var cr=sim.state.crews[id]
	return maxi(1,ceili(t/sim.model_of(sim.state.vehicles[int(cr.vehicle)]).speed))

func choices():
	var options=[]
	for cr in sim.state.crews:
		if sim.reason(int(cr.id)).is_empty():
			options.append(int(cr.id))
	options.sort_custom(func(a,b):return eta(a)<eta(b))
	return options

func reset_map():
	if ticket:
		close_ticket()
	city.fit_dispatch()

func next_job():
	var jobs=sim.state.calls
	if jobs.is_empty():
		show_notice("Заявок нет","Можно ускорить время")
		return
	if jobs.size()>1 and (ticket or jobs[0].status!="new"):
		sim.focus(jobs[1])
	city.fit_dispatch()
	open_ticket()

func toggle_call():
	if ticket:
		close_ticket()
	else:
		open_ticket()

func open_ticket():
	var jobs=sim.state.calls
	if jobs.is_empty():
		return
	dismiss_banner()
	if jobs[0].status!="new":
		if ticket:
			close_ticket()
		refresh()
		return
	if not ticket:
		resume_speed=speed if playing else 0
	set_speed(0)
	ticket=true
	call_open=true
	var options=choices()
	selected=options[0] if options.size() else -1
	show_ticket(options)

func close_ticket():
	ticket=false
	call_open=false
	status_key=""
	set_speed(resume_speed)
	refresh()

func keep_incident_visible():
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_inside_tree() or not ticket:
		return
	if not city.size.x:
		return
	if sim.state.calls.size():
		var p=city.marker(sim.state.calls[0])
		if not Rect2(22,22,city.size.x-44,maxf(1,city.size.y-dock.size.y+15)).has_point(p):
			city.fit_dispatch()
			if ticket and city.marker(sim.state.calls[0]).y>city.size.y-dock.size.y+37:
				city.cover=maxf(0,dock.size.y-50)
				city.queue_redraw()

func clear_dock():
	for item in dock.get_children():
		dock.remove_child(item)
		item.queue_free()
	dock.offset_top=-7
	tools.visible=not ticket
	city.cover=0
	city.queue_redraw()

func select_crew(id):
	if ticket and sim.reason(id)=="":
		selected=id
		show_ticket(choices())

func show_ticket(options):
	clear_dock()
	var c=sim.state.calls[0]
	var box=panel(dock,Color("#021b2bf9"),Color("#41758a"),8)
	var top=row(5)
	box.add_child(top)
	var copy=column(1)
	fill(copy)
	top.add_child(copy)
	var title=bold(c.title,16)
	copy.add_child(title)
	copy.add_child(label(c.address,12,MUTED))
	var info=column(2)
	var left=int(c.due-sim.state.minute)
	info.add_child(inline_label(str(left)+" мин" if left>=0 else "Просрочено",12,Color("#ff7c80")))
	info.add_child(inline_label("+"+money(c.reward),13,GREEN))
	top.add_child(info)
	top.add_child(icon_button("close",close_ticket))
	var list=box
	if options.size()>2:
		list=scroll_content(box)
		list.get_parent().custom_minimum_size.y=119
	for id in options:
		var cr=sim.state.crews[id]
		var card=button("",select_crew.bind(id),false,55)
		card.set_meta("qa_action","unit_"+str(id))
		list.add_child(card)
		var face=style(Color("#063539") if id==selected else PANEL,GREEN if id==selected else LINE,9,0)
		face.set_border_width_all(2 if id==selected else 1)
		card.add_theme_stylebox_override("normal",face)
		var line=row(5)
		card.add_child(line)
		line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		line.offset_left=6
		line.offset_right=-7
		line.add_child(image(ride(cr),70,46))
		if id==selected:
			line.add_child(icon("check",16))
		var name_label=bold(crew_name(cr),14)
		fill(name_label)
		name_label.autowrap_mode=TextServer.AUTOWRAP_OFF
		name_label.clip_text=true
		line.add_child(name_label)
		line.add_child(inline_label(str(eta(id))+" мин",14,WHITE))
		passthrough(line)
	if options.is_empty():
		box.add_child(label("Нужна бригада · "+ROLE_SHORT[int(c.service)],13,GOLD))
	action=button("Отправить АВР-%02d" % (selected+1) if selected>=0 else "Нет доступных бригад",send_crew,true,50)
	action.set_meta("qa_action","send_crew")
	action.disabled=selected<0
	if selected>=0:
		action_icon(action,"send")
	box.add_child(action)
	keep_incident_visible.call_deferred()
	debug_layout()

func send_crew():
	if ticket and selected>=0 and sim.dispatch(selected):
		resume_speed=maxi(1,resume_speed)
		city.fit_dispatch()
		close_ticket()
		if not sim.save_game():
			show_notice("Не удалось сохранить","Выезд продолжается",false)
		debug_layout()

func refresh():
	if ticket:
		return
	if call_open:
		call_open=false
		open_ticket()
		return
	var s=sim.state
	clock.text="%02d:%02d" % [8+floori(s.minute/60.0),int(s.minute)%60]
	wallet.text=money(s.money)+"   +"
	update_speed()
	var c=s.calls.front() if s.calls.size() else null
	var key="empty" if not c else str(c.id)+c.status
	if status_key!=key:
		status_key=key
		clear_dock()
		if c and c.status!="new":
			strip=button("",next_job,false,56)
			dock.add_child(strip)
			var line=row(6)
			strip.add_child(line)
			line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			line.offset_left=8
			line.offset_right=-8
			var cr=s.crews[int(c.crew)]
			line.add_child(image(ride(cr),77,51))
			var info=column(1)
			fill(info)
			line.add_child(info)
			info.add_child(bold("АВР-%02d   •   %s" % [cr.id+1,STATUS[c.status]],15,GREEN))
			live_detail=label("",12)
			info.add_child(live_detail)
			progress=ProgressBar.new()
			progress.show_percentage=false
			progress.custom_minimum_size.y=5
			progress.add_theme_stylebox_override("fill",style(GREEN,GREEN,3,0))
			progress.add_theme_stylebox_override("background",style(LINE,LINE,3,0))
			info.add_child(progress)
			passthrough(line)
		else:
			strip=button("",next_job if c else skip_idle,false,51)
			dock.add_child(strip)
		strip.add_theme_stylebox_override("normal",style(Color("#031e2df7"),Color("#5a8495"),10,5))
	if not c:
		strip.text="До следующей заявки  ›" if s.cursor<sim.catalog.plan.size() else "Завершить смену  ›"
	elif c.status=="new":
		var count=s.crews.filter(func(cr):return cr.status=="idle").size()
		strip.text="Заявок  %d      •      Свободно экипажей  %d" % [s.calls.size(),count]
	else:
		var left=sim.stage_remaining(c)
		live_detail.text=("Прибытие через " if c.status=="travel" else "Осталось ")+str(left)+" мин"
		progress.value=100*(1-float(left)/maxi(1,sim.stage_total(c)))
	if s.results.size()>seen_results:
		seen_results=s.results.size()
		var result=s.results[-1]
		show_notice(result.title,money(result.get("net",0)),result.success)
	city.queue_redraw()

func skip_idle():
	if not sim.state.calls.is_empty():
		return
	set_speed(0)
	elapsed=0
	while sim.state.phase=="active" and sim.state.calls.is_empty():
		sim.tick()
	sim.save_game()
	if sim.state.phase=="report":
		app.report()
	else:
		city.fit_dispatch()
		refresh()
		notify_call()

func dismiss_banner():
	banner.visible=false
	banner_time=0

func show_notice(title:String,detail:String,success=true):
	banner.text=title+"  ·  "+detail
	banner.add_theme_color_override("font_color",GREEN if success else GOLD)
	banner.visible=true
	banner_time=2.5

func _process(delta):
	if banner_time>0:
		banner_time-=delta
		if banner_time<=0:
			dismiss_banner()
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
			city.fit_dispatch()
			sim.save_game()
		refresh()
		if not playing:
			break
	city.fraction=elapsed
	city.queue_redraw()

func debug_layout():
	if OS.is_debug_build() and OS.has_feature("android"):
		app.debug_buttons_after_layout(self)

func map_targets(buttons):
	var transform=get_viewport().get_screen_transform()
	for c in sim.state.calls:
		var center=transform*(city.global_position+city.marker(c))
		var dims=transform.basis_xform(Vector2(44,44))
		buttons.append({"text":c.title,"action":"pin_"+str(int(c.id)),"x":center.x-dims.x/2,"y":center.y-dims.y/2,"w":dims.x,"h":dims.y})
