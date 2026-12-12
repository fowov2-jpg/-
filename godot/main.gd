extends Control
const Shift = preload("res://shift.gd")
const CityMap = preload("res://city_map.gd")
const BG = Color("#0c1722")
const PANEL = Color("#172a39")
const LINE = Color("#334e60")
const GREEN = Color("#6bd6a4")
const MUTED = Color("#9cb1bf")
const WHITE = Color("#e8f0f3")
const GOLD = Color("#efc374")
const COLORS = [Color("#61bce9"),Color("#eac477"),Color("#72cf9d")]
const ROLE_SHORT = ["Сантехника","Электрика","Ремонт"]
const STATUS = {"idle":"Готова","travel":"В пути","repair":"Работы","returning":"На базу"}
var sim
var root: VBoxContainer
var city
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
var screen_name = ""
var prep_tab = 0
var notice: Label
var staff_atlas: Texture2D = preload("res://assets/staff-start.webp")
var fleet_texture: Texture2D = preload("res://assets/fleet-reference.png")
var fleet_old: Texture2D = preload("res://assets/fleet-atlas.webp")

func _ready():
	var raw = JSON.parse_string(FileAccess.get_file_as_string("res://data/first_shift.json"))
	if not raw is Dictionary:
		push_error("Game catalog missing")
		return
	sim = Shift.new(raw)
	var t = Theme.new()
	t.default_font_size = 14
	t.set_color("font_color","Label",WHITE)
	for key in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
		t.set_color(key,"Button",WHITE)
	t.set_color("font_disabled_color","Button",Color("#768a98"))
	t.set_stylebox("normal","Button",style(PANEL,LINE,8))
	t.set_stylebox("hover","Button",style(Color("#254456"),GREEN,8))
	t.set_stylebox("pressed","Button",style(Color("#245b49"),GREEN,8))
	t.set_stylebox("disabled","Button",style(Color("#14232e"),Color("#263b48"),8))
	t.set_stylebox("focus","Button",style(Color(0,0,0,0),GREEN,8))
	theme = t
	menu()

func style(color: Color, border: Color, radius=10, pad=10) -> StyleBoxFlat:
	var b = StyleBoxFlat.new()
	b.bg_color = color
	b.border_color = border
	b.set_border_width_all(1)
	b.set_corner_radius_all(radius)
	b.content_margin_left=pad
	b.content_margin_right=pad
	b.content_margin_top=pad
	b.content_margin_bottom=pad
	return b

func label(text: String, font_size=14, color: Color=WHITE) -> Label:
	var l = Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size",font_size)
	l.add_theme_color_override("font_color",color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

# Inline labels must contribute their natural minimum width in HBoxContainer.
func inline_label(text: String, font_size=14, color: Color=WHITE) -> Label:
	var l=label(text,font_size,color)
	l.autowrap_mode=TextServer.AUTOWRAP_OFF
	return l

func button(text: String, cb: Callable, primary=false, height=44) -> Button:
	var b = Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0,height)
	b.pressed.connect(cb)
	if primary:
		b.add_theme_stylebox_override("normal",style(Color("#216449"),GREEN,9,10))
		b.add_theme_stylebox_override("hover",style(Color("#2c815e"),GREEN,9,10))
		b.add_theme_stylebox_override("pressed",style(Color("#164b39"),GREEN,9,10))
	return b

func flat_button(text: String, cb: Callable, width=44) -> Button:
	var b = button(text,cb,false,44)
	b.custom_minimum_size.x = width
	b.add_theme_stylebox_override("normal",style(Color("#182b38"),Color("#334e60"),7,4))
	return b

func row(gap=8) -> HBoxContainer:
	var r = HBoxContainer.new()
	r.add_theme_constant_override("separation",gap)
	return r

func column(gap=6) -> VBoxContainer:
	var c = VBoxContainer.new()
	c.add_theme_constant_override("separation",gap)
	return c

func fill(c: Control):
	c.size_flags_horizontal=Control.SIZE_EXPAND_FILL

func stretch(parent: Container):
	var g = Control.new()
	if parent is VBoxContainer:
		g.size_flags_vertical=Control.SIZE_EXPAND_FILL
	else:
		g.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	g.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(g)

func panel(parent: Container, color: Color=PANEL, border: Color=LINE, pad=10) -> VBoxContainer:
	var p = PanelContainer.new()
	var sb=style(color,border,10,pad)
	sb.shadow_color=Color(0,0,0,0.22)
	sb.shadow_size=3
	sb.shadow_offset=Vector2(0,2)
	p.add_theme_stylebox_override("panel",sb)
	parent.add_child(p)
	var c=column(6)
	p.add_child(c)
	return c

func image(tex: Texture2D, width=0, height=0, cover=false) -> TextureRect:
	var p=TextureRect.new()
	p.texture=tex
	p.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	p.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED if cover else TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	p.custom_minimum_size=Vector2(width,height)
	p.mouse_filter=Control.MOUSE_FILTER_IGNORE
	return p

func money(n) -> String:
	var s=str(absi(int(n)))
	var grouped=""
	while s.length()>3:
		grouped=" "+s.right(3)+grouped
		s=s.left(s.length()-3)
	return ("−" if n<0 else "")+s+grouped+" ₽"

func art(id: int) -> Texture2D:
	var v=sim.state.vehicles[id]
	var m=sim.catalog.models.filter(func(x):return x.id==v.model)[0]
	var a=m.art
	var t=AtlasTexture.new()
	t.atlas=fleet_texture if a.kind=="topdown" else fleet_old
	t.region=Rect2(a.rect[0],a.rect[1],a.rect[2],a.rect[3])
	t.filter_clip=true
	return t

func portrait(id: int, w=46, h=54) -> TextureRect:
	var t=AtlasTexture.new()
	t.atlas=staff_atlas
	t.region=Rect2((id%3)*64,floori(id/3.0)*76,64,76)
	t.filter_clip=true
	return image(t,w,h)

func icon(name: String, dimension=24) -> TextureRect:
	var t: Texture2D=load("res://assets/ui/"+name+".svg")
	return image(t,dimension,dimension)

func service_icon(service: int, dimension=24) -> TextureRect:
	return icon(["water","power","repair"][service],dimension)

func clear(name: String):
	playing=false
	elapsed=0.0
	screen_name=name
	for child in get_children():
		remove_child(child)
		child.queue_free()
	city=null
	var bg=ColorRect.new()
	bg.color=BG
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	root=column(10)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.offset_left=14
	root.offset_right=-14
	root.offset_top=14
	root.offset_bottom=-14
	add_child(root)

func header(title: String, subtitle: String, back: Callable):
	var h=row(10)
	h.add_child(flat_button("‹",back))
	var c=column(1)
	fill(c)
	c.add_child(label(subtitle,10,GREEN))
	c.add_child(label(title,24))
	h.add_child(c)
	root.add_child(h)

func menu():
	clear("menu")
	var cover=image(load("res://assets/campaign-cover.png"),0,0,true)
	cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(cover)
	move_child(cover,1)
	var fade=ColorRect.new()
	fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var shader=Shader.new()
	shader.code="shader_type canvas_item; void fragment(){ float top=1.0-smoothstep(0.0,0.38,UV.y); float bottom=smoothstep(0.43,0.98,UV.y); COLOR=vec4(0.035,0.075,0.105,clamp(0.12+0.76*top+0.87*bottom,0.0,0.98)); }"
	var mat=ShaderMaterial.new()
	mat.shader=shader
	fade.material=mat
	add_child(fade)
	move_child(fade,2)
	root.offset_left=24
	root.offset_right=-24
	root.offset_top=38
	root.offset_bottom=-23
	var brand=row(12)
	brand.add_child(icon("home",42))
	var brand_text=column(1)
	fill(brand_text)
	brand_text.add_child(inline_label("УПРАВДОМ",32))
	brand_text.add_child(inline_label("ДИСПЕТЧЕРСКАЯ  •  УК «УЮТ»",11,GREEN))
	brand.add_child(brand_text)
	root.add_child(brand)
	stretch(root)
	root.add_child(label("ГОРОД ПОД ТВОИМ УПРАВЛЕНИЕМ",11,GREEN))
	root.add_child(label("Каждая смена имеет значение",23))
	root.add_child(button("НОВАЯ ИГРА     ›",new_game,true,58))
	var resume=button("Продолжить",load_game,false,52)
	resume.disabled=not FileAccess.file_exists(Shift.SAVE_PATH)
	root.add_child(resume)
	root.add_child(button("Настройки",settings,false,48))
	root.add_child(label("Нативная тестовая версия  •  1.0 Dev 2",11,MUTED))

func new_game():
	sim.reset()
	selected=-1
	prep_tab=0
	district()

func load_game():
	if sim.restore():
		resume_game()

func settings():
	clear("settings")
	header("Настройки","УК «УЮТ»",menu)
	var p=panel(root)
	p.add_child(label("Частота кадров",19))
	p.add_child(label("30 FPS — экономия заряда. 60 FPS — плавное движение.",13,MUTED))
	p.add_child(button("30 кадров/с",func():Engine.max_fps=30))
	p.add_child(button("60 кадров/с",func():Engine.max_fps=60))
	stretch(root)

func resume_game():
	if sim.state.phase=="prep":
		prep()
	elif sim.state.phase=="report":
		report()
	else:
		dispatch_screen()

func district():
	clear("district")
	header("Северная область","01  /  ТЕРРИТОРИИ",menu)
	var overview=row(8)
	var stats=column(1)
	fill(stats)
	stats.add_child(label("Уютный район",20))
	stats.add_child(label("Первый участок обслуживания",12,MUTED))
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
	tools.add_child(flat_button("−",func():city.change_zoom(0.8,city.size/2)))
	tools.add_child(flat_button("+",func():city.change_zoom(1.25,city.size/2)))
	tools.add_child(flat_button("Ц",func():city.fit_area()))
	root.add_child(tools)
	var p=panel(root,Color("#162a36"),Color("#365b50"))
	var metrics=row(10)
	for pair in [["3 / 60","Договоры"],["3","Экипажи"],["1 / 20","Области"]]:
		var m=column(1)
		fill(m)
		m.add_child(label(pair[0],22,GREEN))
		m.add_child(label(pair[1],11,MUTED))
		metrics.add_child(m)
	p.add_child(metrics)
	p.add_child(label("Открыт первый район. Остальные территории пока недоступны в нативной версии.",12,MUTED))
	root.add_child(button("ПОДГОТОВИТЬ СМЕНУ     ›",prep,true,52))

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

func meter(parent: Container, text: String, value, color: Color):
	var c=column(3)
	fill(c)
	c.add_child(label(text+"  "+str(int(value))+"%",11,MUTED))
	var b=ProgressBar.new()
	b.max_value=100
	b.value=float(value)
	b.show_percentage=false
	b.custom_minimum_size.y=5
	b.add_theme_stylebox_override("background",style(Color("#0b1821"),Color("#0b1821"),3,0))
	b.add_theme_stylebox_override("fill",style(color,color,3,0))
	c.add_child(b)
	parent.add_child(c)

func select_prep_tab(n: int):
	prep_tab=n
	prep()

func scroll_content(parent: Container) -> VBoxContainer:
	var scroll=ScrollContainer.new()
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	parent.add_child(scroll)
	var list=column(9)
	fill(list)
	scroll.add_child(list)
	return list

func prep():
	clear("prep")
	header("Подготовка смены","ДЕНЬ 01  •  08:00–16:00",district)
	var stats=row(6)
	var c=column(1)
	fill(c)
	c.add_child(label("Бюджет компании",11,MUTED))
	c.add_child(label(money(sim.state.money),23,GREEN))
	stats.add_child(c)
	stats.add_child(inline_label("3 БРИГАДЫ\n6 СОТРУДНИКОВ",12,MUTED))
	root.add_child(stats)
	var tabs=row(5)
	var names=["Экипажи","Персонал","Материалы"]
	for i in range(3):
		var b=button(names[i],select_prep_tab.bind(i),i==prep_tab,44)
		fill(b)
		tabs.add_child(b)
	root.add_child(tabs)
	var list=scroll_content(root)
	if prep_tab==0:
		for cr in sim.state.crews:
			crew_card(list,cr)
	elif prep_tab==1:
		for p in sim.state.employees:
			person_card(list,p)
	else:
		for service in range(3):
			var p=panel(list)
			var h=row(9)
			h.add_child(service_icon(service,32))
			var c2=column(2)
			fill(c2)
			c2.add_child(label(ROLE_SHORT[service],18,COLORS[service]))
			c2.add_child(label("На складе "+str(int(sim.state.stock[service]))+" / 200 комплектов",13))
			h.add_child(c2)
			p.add_child(h)
			var buy=button("Закупить 20 комплектов · "+money(sim.supply_cost(service)),buy_materials.bind(service),true)
			buy.disabled=sim.state.stock[service]>180 or sim.state.money<sim.supply_cost(service)
			p.add_child(buy)
	notice=label("",11,GOLD)
	root.add_child(notice)
	root.add_child(button("НАЧАТЬ СМЕНУ    ›",start_game,true,52))
	root.add_child(label("Готовность техники и материалы учитываются при назначении.",11,MUTED))

func crew_card(list: Container, cr: Dictionary):
	var id=int(cr.service)
	var v=sim.state.vehicles[int(cr.vehicle)]
	var m=sim.catalog.models.filter(func(x):return x.id==v.model)[0]
	var card=panel(list,PANEL,LINE,10)
	var h=row(8)
	h.add_child(service_icon(id,24))
	var title=label("Б"+str(int(cr.id)+1)+"   "+ROLE_SHORT[id],17,COLORS[id])
	fill(title)
	h.add_child(title)
	h.add_child(inline_label("Готова",12,GREEN))
	card.add_child(h)
	var body=row(10)
	var pic=image(art(int(cr.vehicle)),72,104)
	body.add_child(pic)
	var detail=column(4)
	fill(detail)
	var model_name=label(m.name,12,MUTED)
	detail.add_child(model_name)
	for member in cr.members:
		var person=sim.state.employees[int(member)]
		var r=row(7)
		r.add_child(portrait(int(member),36,43))
		var c=column(1)
		fill(c)
		c.add_child(label(person.name,13))
		c.add_child(label("Квалификация "+str(int(person.level))+"/5",11,MUTED))
		r.add_child(c)
		detail.add_child(r)
	body.add_child(detail)
	card.add_child(body)
	var meters=row(10)
	meter(meters,"Топливо",v.fuel,GREEN)
	meter(meters,"Состояние",v.condition,COLORS[id])
	card.add_child(meters)
	if v.fuel<100 or v.condition<100:
		var b=button("ТО и заправка · "+money(sim.maintenance_cost(int(cr.vehicle))),maintain.bind(int(cr.vehicle)),false,44)
		b.disabled=sim.state.money<sim.maintenance_cost(int(cr.vehicle))
		card.add_child(b)

func person_card(list: Container, person: Dictionary):
	var p=panel(list)
	var h=row(12)
	h.add_child(portrait(int(person.id),62,74))
	var c=column(4)
	fill(c)
	c.add_child(label(person.name,18))
	c.add_child(label(sim.catalog.roles[int(person.service)],13,COLORS[int(person.service)]))
	c.add_child(label("Стаж "+str(int(sim.catalog.people[int(person.id)][4]))+" лет · ур. "+str(int(person.level))+"/5",12,MUTED))
	meter(c,"Усталость",person.fatigue,GOLD)
	h.add_child(c)
	p.add_child(h)
	# First shift uses a fixed reference repair duration; training will be
	# enabled when the general skill/repair formula is ported.
	p.add_child(label("В составе бригады Б"+str(int(person.service)+1),12,MUTED))

func buy_materials(service: int):
	if sim.procure(service):
		sim.save_game()
		prep()
		notice.text="Материалы поступили на склад"

func maintain(id: int):
	if sim.maintain(id):
		sim.save_game()
		prep()
		notice.text="Машина обслужена"

func start_game():
	sim.begin()
	sim.save_game()
	call_open=true
	selected=-1
	dispatch_screen()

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
	menu()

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
	if screen_name!="dispatch":
		return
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

func report():
	clear("report")
	header("Итоги смены","ДЕНЬ 01  •  16:00",menu)
	var success=sim.state.results.filter(func(r):return r.success).size()
	var hero=panel(root,Color("#16382e"),Color("#427c63"),16)
	hero.add_child(label("СМЕНА ЗАВЕРШЕНА",12,GREEN))
	hero.add_child(label(str(success)+" / 3",44))
	hero.add_child(label("Выполнено заявок",14,MUTED))
	hero.add_child(label("Баланс  "+money(sim.state.money),22,GREEN))
	hero.add_child(label("Баллы развития  +"+str(int(sim.state.points)),14))
	var list=scroll_content(root)
	for r in sim.state.results:
		var p=panel(list)
		var h=row(10)
		h.add_child(icon("check" if r.success else "warning",28))
		var c=column(3)
		fill(c)
		c.add_child(label(r.title,16))
		c.add_child(label(("Завершено" if r.success else "Не выполнено")+(" · просрочено" if r.late else "")+" · ущерб "+money(r.damage),12,MUTED))
		h.add_child(c)
		p.add_child(h)
	root.add_child(label("Нативная версия пока ограничена первой сменой.",12,MUTED))
	root.add_child(button("В ГЛАВНОЕ МЕНЮ",menu,true,52))

func _process(delta):
	if screen_name!="dispatch" or not playing:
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
			report()
			return
		refresh()
		if not playing:
			break
	if city!=null:
		city.fraction=elapsed
		city.queue_redraw()

func _notification(what):
	if what==NOTIFICATION_APPLICATION_PAUSED and sim!=null:
		playing=false
		sim.save_game()
