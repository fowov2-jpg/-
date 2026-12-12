extends "res://ui/Screen.gd"

func district():
	clear("district")
	var area: Dictionary=sim.catalog.areas[0]
	var group: Dictionary=area.groups[0]
	header("Территория УК",area.name.to_upper()+" ОБЛАСТЬ · 01 / "+str(sim.catalog.areas.size()),app.menu)
	var heading=row(10)
	var title=column(2)
	fill(title)
	title.add_child(label(group.name+" район",26))
	title.add_child(label("Первая смена · 08:00–16:00",12,MUTED))
	heading.add_child(title)
	var areas=flat_button("Области",area_list,82)
	areas.add_theme_font_size_override("font_size",13)
	heading.add_child(areas)
	root.add_child(heading)

	# The map is the original city renderer; controls float over its frame.
	var frame=Control.new()
	frame.custom_minimum_size.y=260
	frame.size_flags_vertical=Control.SIZE_EXPAND_FILL
	frame.clip_contents=true
	root.add_child(frame)
	city=CityMap.new()
	frame.add_child(city)
	city.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	city.setup(sim)
	city.overview=true
	city.resized.connect(fit_district)
	call_deferred("fit_district")
	var tools=column(4)
	frame.add_child(tools)
	tools.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	tools.offset_left=-54
	tools.offset_right=-10
	tools.offset_top=10
	tools.add_child(icon_button("plus",func():city.change_zoom(1.25,city.size/2)))
	tools.add_child(icon_button("minus",func():city.change_zoom(0.8,city.size/2)))
	tools.add_child(icon_button("center",fit_district))
	var key=PanelContainer.new()
	key.mouse_filter=Control.MOUSE_FILTER_IGNORE
	key.add_theme_stylebox_override("panel",style(Color("#112a32ed"),Color.TRANSPARENT,5,8))
	frame.add_child(key)
	key.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	key.offset_left=10
	key.offset_top=-35
	key.offset_bottom=-10
	key.add_child(inline_label("●  Дома под управлением",11,GREEN))

	var coverage=panel(root,PANEL,Color.TRANSPARENT,14)
	coverage.add_theme_constant_override("separation",8)
	var summary=row(12)
	var contracts=column(1)
	fill(contracts)
	contracts.add_child(label("Договоры обслуживания",12,MUTED))
	contracts.add_child(label(str(sim.state.houses.size())+" / "+str(int(group.capacity))+" домов",24))
	summary.add_child(contracts)
	var teams=column(1)
	teams.add_child(inline_label("На смену",12,MUTED))
	teams.add_child(inline_label(str(sim.state.crews.size())+" бригады",20,GREEN))
	summary.add_child(teams)
	coverage.add_child(summary)
	var bar=ProgressBar.new()
	bar.max_value=int(group.capacity)
	bar.value=sim.state.houses.size()
	bar.show_percentage=false
	bar.custom_minimum_size.y=4
	bar.add_theme_stylebox_override("background",style(Color("#0b1821"),Color.TRANSPARENT,2,0))
	bar.add_theme_stylebox_override("fill",style(GREEN,Color.TRANSPARENT,2,0))
	coverage.add_child(bar)
	var services=row(10)
	for service in range(3):
		var item=row(4)
		fill(item)
		item.add_child(service_icon(service,16))
		var name_label=label(ROLE_SHORT[service],11,MUTED)
		fill(name_label)
		item.add_child(name_label)
		services.add_child(item)
	coverage.add_child(services)
	root.add_child(button("Подготовить смену",app.prep,true,54))

func fit_district():
	if is_instance_valid(city):
		city.fit_points(city.district_points,40)
		# This northern district touches the authored city's edge. Keep its
		# complete boundary in view without an empty strip above the city.
		city.center.y=maxf(city.center.y,city.size.y/(2.0*city.zoom))
		city.clamp_camera()
		city.queue_redraw()

func area_list():
	clear("areas")
	header("Области","ТЕРРИТОРИИ ОБСЛУЖИВАНИЯ",app.district)
	root.add_child(label("Доступна первая смена в Северной области. Остальные территории пока закрыты в тестовой версии.",13,MUTED))
	var list=scroll_content(root)
	list.add_theme_constant_override("separation",2)
	for area in sim.catalog.areas:
		var active=int(area.id)==0
		var content=panel(list,Color("#1b3934") if active else Color("#14242f"),Color.TRANSPARENT,12)
		var h=row(10)
		var number=inline_label("%02d" % (int(area.id)+1),21,GREEN if active else Color("#647e8c"))
		number.custom_minimum_size.x=30
		h.add_child(number)
		var name_box=column(2)
		fill(name_box)
		name_box.add_child(label(area.name,17,WHITE if active else MUTED))
		var addresses=0
		for district_group in area.groups:
			addresses+=int(district_group.capacity)
		name_box.add_child(label(str(area.groups.size())+" районов · "+str(addresses)+" адресов",11,MUTED))
		h.add_child(name_box)
		h.add_child(icon("check" if active else "lock",20))
		content.add_child(h)
		if active:
			content.add_child(button("Открыть район",app.district,true,44))
