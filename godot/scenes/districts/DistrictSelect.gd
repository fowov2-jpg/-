extends "res://ui/Screen.gd"
var chosen=0
var frame
var districts
var areas
var shapes=[
	[Vector2(26,94),Vector2(50,79),Vector2(83,84),Vector2(91,67),Vector2(128,44),Vector2(158,62),Vector2(173,85),Vector2(154,106),Vector2(164,133),Vector2(128,151),Vector2(100,136),Vector2(79,151),Vector2(48,133)],
	[Vector2(79,151),Vector2(100,136),Vector2(128,151),Vector2(164,133),Vector2(154,106),Vector2(173,85),Vector2(195,102),Vector2(223,96),Vector2(229,133),Vector2(250,158),Vector2(223,190),Vector2(189,180),Vector2(163,199),Vector2(120,197),Vector2(108,168)],
	[Vector2(173,85),Vector2(158,62),Vector2(128,44),Vector2(150,21),Vector2(192,17),Vector2(208,28),Vector2(220,51),Vector2(248,59),Vector2(245,81),Vector2(285,77),Vector2(310,102),Vector2(297,127),Vector2(309,147),Vector2(269,167),Vector2(250,158),Vector2(229,133),Vector2(223,96),Vector2(195,102)],
	[Vector2(48,133),Vector2(79,151),Vector2(108,168),Vector2(120,197),Vector2(111,222),Vector2(67,230),Vector2(34,210),Vector2(16,182)],
	[Vector2(111,222),Vector2(120,197),Vector2(163,199),Vector2(189,180),Vector2(223,190),Vector2(250,158),Vector2(269,167),Vector2(277,200),Vector2(239,235),Vector2(198,253),Vector2(187,278),Vector2(145,265)]]
const CENTERS=[Vector2(105,106),Vector2(169,162),Vector2(259,115),Vector2(67,188),Vector2(192,227)]

func district():
	chosen=int(sim.state.district)
	build()

func title_for(i):
	return "Северный" if i==0 and sim.state.region==0 else districts[i].name

func build():
	clear("district")
	districts=sim.catalog.areas[int(sim.state.region)].groups
	areas=sim.state.areas[int(sim.state.region)]
	root.offset_top=10
	root.add_theme_constant_override("separation",7)
	var top=topbar("Выбор района",app.menu)
	top.get_child(2).queue_free()
	var regions=flat_button("Области",app.office.bind(3),60)
	regions.add_theme_font_size_override("font_size",11)
	top.add_child(regions)
	frame=Control.new()
	frame.custom_minimum_size.y=236
	frame.size_flags_vertical=Control.SIZE_EXPAND_FILL
	frame.clip_contents=true
	root.add_child(frame)
	var backdrop=image(event_art(3),0,0,true)
	frame.add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.modulate=Color("#879eaf")
	var overlay=Control.new()
	frame.add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.draw.connect(paint.bind(overlay))
	overlay.resized.connect(overlay.queue_redraw)
	overlay.gui_input.connect(pick)
	var d=districts[chosen]
	var n=contracts(chosen)
	var box=panel(root,PANEL,LINE,10)
	var line=row()
	box.add_child(line)
	line.add_child(thumbnail(chosen,83,55))
	var copy=column(1)
	fill(copy)
	copy.add_child(bold(title_for(chosen),20))
	copy.add_child(label("Жилой район   ·   "+sim.catalog.areas[int(sim.state.region)].name+" обл.",11,MUTED))
	line.add_child(copy)
	var stats=row()
	box.add_child(stats)
	for pair in [["Дома",d.capacity],["Договоры",n],["Охват",str(roundi(100.0*n/d.capacity))+"%"]]:
		var stat=column(0)
		fill(stat)
		stat.add_child(label(pair[0],11,MUTED))
		stat.add_child(bold(str(int(pair[1])) if not pair[1] is String else pair[1],15))
		stats.add_child(stat)
	box.add_child(bar(n,d.capacity))
	var list=scroll_content(root)
	list.add_theme_constant_override("separation",4)
	for i in range(districts.size()):
		if i==chosen:
			continue
		var b=button("",choose.bind(i),false,49)
		b.add_theme_stylebox_override("normal",style(PANEL,LINE,8,0))
		var h=row(8)
		b.add_child(h)
		h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		h.offset_left=6
		h.offset_right=-10
		h.offset_top=4
		h.offset_bottom=-4
		h.add_child(thumbnail(i,48,40))
		var info=column(1)
		fill(info)
		info.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		info.add_child(bold(title_for(i),13))
		info.add_child(label("Под управлением" if i<areas.size() else "Закрыт",10,MUTED))
		h.add_child(info)
		var progress=bar(contracts(i),districts[i].capacity)
		progress.custom_minimum_size.x=56
		progress.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		h.add_child(progress)
		h.add_child(icon("lock" if i>=areas.size() else "chevron",16))
		passthrough(h)
		list.add_child(b)
	var go=button("Перейти к подготовке" if chosen<areas.size() else "Условия открытия",confirm,true,54)
	root.add_child(go)

func contracts(i):
	if i==sim.state.district:
		return sim.state.houses.size()
	return areas[i].houses.size() if i<areas.size() else 0

func thumbnail(i,w,h):
	return image(crop(load("res://assets/north/north.png"),Rect2(40+(i%3)*300,80+(i%5)*225,315,228)),w,h,true)

func bar(n,total):
	var p=ProgressBar.new()
	p.show_percentage=false
	p.max_value=total
	p.value=n
	p.custom_minimum_size.y=7
	p.add_theme_stylebox_override("fill",style(GREEN,Color.TRANSPARENT,5,0))
	p.add_theme_stylebox_override("background",style(Color("#173c4c"),Color.TRANSPARENT,5,0))
	return p

func choose(i):
	chosen=i
	build()

func confirm():
	if chosen==sim.state.district or sim.move(sim.state.region,chosen):
		sim.save_game()
		app.prep()
	else:
		app.office(3)

func pick(event):
	if event is InputEventMouseButton and event.pressed:
		var pt=event.position*Vector2(330,294)/frame.size
		for i in range(shapes.size()):
			if Geometry2D.is_point_in_polygon(pt,PackedVector2Array(shapes[i])):
				var district_id=(chosen/5)*5+i
				if district_id<districts.size():
					choose.call_deferred(district_id)
				break

func paint(layer):
	var scale_xy=frame.size/Vector2(330,294)
	layer.draw_set_transform(Vector2.ZERO,0,scale_xy)
	for idx in range(5):
		var i=(chosen/5)*5+idx
		if i>=districts.size():
			break
		var poly=PackedVector2Array(shapes[idx])
		layer.draw_colored_polygon(poly,Color("#00ce868e") if chosen==i else Color("#18314fab"))
		poly.append(poly[0])
		layer.draw_polyline(poly,Color("#b0ccdd"),1.1,true)
		if chosen==i:
			for thick in [14,8,4,2]:
				layer.draw_polyline(poly,Color(GREEN,1.7/thick),thick,true)
			layer.draw_texture_rect(preload("res://assets/north/pin.svg"),Rect2(CENTERS[idx]-Vector2(12,32),Vector2(24,24)),false)
		var pos=CENTERS[idx]+Vector2(-51,6)
		layer.draw_string(BOLD,pos,title_for(i),HORIZONTAL_ALIGNMENT_CENTER,102,12 if i==chosen else 10,WHITE)
