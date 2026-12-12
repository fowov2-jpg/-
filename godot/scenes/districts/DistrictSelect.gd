extends "res://ui/Screen.gd"

func district():
	clear("district")
	header("Северная область","01  /  ТЕРРИТОРИИ",app.menu)
	var overview=row(8)
	var stats=column(1)
	fill(stats)
	stats.add_child(label("Уютный район",20))
	stats.add_child(label("Территория обслуживания № 01",12,MUTED))
	overview.add_child(stats)
	overview.add_child(flat_button("Области",area_list,82))
	root.add_child(overview)
	city=CityMap.new()
	city.custom_minimum_size=Vector2(0,270)
	city.size_flags_vertical=Control.SIZE_EXPAND_FILL
	root.add_child(city)
	city.setup(sim)
	city.overview=true
	city.fit_area()
	city.resized.connect(city.fit_area,CONNECT_ONE_SHOT)
	var tools=row(6)
	var note=label("Зелёные точки — договоры УК",12,GREEN)
	fill(note)
	tools.add_child(note)
	tools.add_child(icon_button("minus",func():city.change_zoom(0.8,city.size/2)))
	tools.add_child(icon_button("plus",func():city.change_zoom(1.25,city.size/2)))
	tools.add_child(icon_button("center",func():city.fit_area()))
	root.add_child(tools)
	var p=panel(root,PANEL,Color.TRANSPARENT,12)
	var metrics=row(10)
	var capacity=int(sim.catalog.areas[0].groups[0].capacity)
	for pair in [[str(sim.state.houses.size())+" / "+str(capacity),"Договоры"],[str(sim.state.crews.size()),"Экипажи"],["1 / 20","Области"]]:
		var m=column(1)
		fill(m)
		m.add_child(label(pair[0],22,GREEN))
		m.add_child(label(pair[1],11,MUTED))
		metrics.add_child(m)
	p.add_child(metrics)
	var bar=ProgressBar.new()
	bar.max_value=capacity
	bar.value=sim.state.houses.size()
	bar.show_percentage=false
	bar.custom_minimum_size.y=5
	bar.add_theme_stylebox_override("background",style(Color("#0b1821"),Color.TRANSPARENT,2,0))
	bar.add_theme_stylebox_override("fill",style(GREEN,Color.TRANSPARENT,2,0))
	p.add_child(bar)
	p.add_child(label("Следующие территории закрыты в тестовой версии.",11,MUTED))
	root.add_child(button("ПОДГОТОВИТЬ СМЕНУ     ›",app.prep,true,52))

func area_list():
	var d=AcceptDialog.new()
	d.title="20 областей"
	d.ok_button_text="Назад"
	var scroll=ScrollContainer.new()
	scroll.custom_minimum_size=Vector2(290,420)
	var list=column(8)
	fill(list)
	scroll.add_child(list)
	for a in sim.catalog.areas:
		list.add_child(label("%02d   %s   ·  %s" % [int(a.id)+1,a.name,"Открыта" if int(a.id)==0 else "Закрыта"],14,GREEN if int(a.id)==0 else MUTED))
	d.add_child(scroll)
	add_child(d)
	d.confirmed.connect(d.queue_free)
	d.canceled.connect(d.queue_free)
	d.popup_centered()

