extends Control
const Shift = preload("res://shift.gd")
const CityMap = preload("res://city_map.gd")
var sim
var root: VBoxContainer
var city
var clock: Label
var call_title: Label
var call_detail: Label
var action: Button
var rack: HBoxContainer
var selected = -1
var playing = false
var speed = 1
var elapsed = 0.0
var screen_name = ""
const BG = Color("#101d2d")
const PANEL = Color("#1c3045")
const GREEN = Color("#37b47e")
func _ready():
	var raw = JSON.parse_string(FileAccess.get_file_as_string("res://data/first_shift.json"))
	if not raw is Dictionary:
		push_error("Run tools/export-godot-catalog.mjs before launching")
		return
	sim = Shift.new(raw)
	var t = Theme.new()
	t.default_font_size=15
	t.set_color("font_color","Label",Color("#e8eff7"))
	t.set_color("font_color","Button",Color("#e8eff7"))
	t.set_stylebox("normal","Button",style(PANEL,Color("#405c6b")))
	t.set_stylebox("hover","Button",style(Color("#294458"),GREEN))
	t.set_stylebox("pressed","Button",style(Color("#205b48"),GREEN))
	t.set_stylebox("disabled","Button",style(Color("#162533"),Color("#263b4a")))
	theme=t
	menu()
func style(color: Color,border: Color) -> StyleBoxFlat:
	var b=StyleBoxFlat.new()
	b.bg_color=color
	b.border_color=border
	b.set_border_width_all(1)
	b.set_corner_radius_all(8)
	b.content_margin_left=12
	b.content_margin_right=12
	b.content_margin_top=8
	b.content_margin_bottom=8
	return b
func clear(name: String):
	playing=false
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
	root=VBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.offset_left=12
	root.offset_right=-12
	root.offset_top=10
	root.offset_bottom=-10
	root.add_theme_constant_override("separation",10)
	add_child(root)
func label(text: String,font_size=15) -> Label:
	var l=Label.new()
	l.text=text
	l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size",font_size)
	return l
func button(text: String,cb: Callable) -> Button:
	var b=Button.new()
	b.text=text
	b.custom_minimum_size=Vector2(0,44)
	b.pressed.connect(cb)
	return b
func image(path: String) -> TextureRect:
	var p=TextureRect.new()
	p.texture=load(path)
	p.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	p.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	return p
func menu():
	clear("menu")
	root.add_child(label("УПРАВДОМ",32))
	root.add_child(label("КОММУНАЛЬНАЯ ДИСПЕТЧЕРСКАЯ • УК «УЮТ»",11))
	var cover=image("res://assets/campaign-cover.png")
	cover.size_flags_vertical=Control.SIZE_EXPAND_FILL
	root.add_child(cover)
	root.add_child(button("Новая игра",new_game))
	var resume=button("Продолжить",load_game)
	resume.disabled=not FileAccess.file_exists(Shift.SAVE_PATH)
	root.add_child(resume)
	root.add_child(button("Настройки",settings))
	root.add_child(label("Нативный тест • первая смена",11))
func new_game():
	sim.reset()
	district()
func load_game():
	if sim.restore():
		resume_game()
func settings():
	clear("settings")
	root.add_child(label("Настройки",28))
	root.add_child(button("30 кадров/с",func():Engine.max_fps=30))
	root.add_child(button("60 кадров/с",func():Engine.max_fps=60))
	root.add_child(button("Назад",menu))
func resume_game():
	if sim.state.phase=="prep":
		prep()
	elif sim.state.phase=="report":
		report()
	else:
		dispatch_screen()
func district():
	clear("district")
	root.add_child(label("Северная область",26))
	var cover=image("res://assets/district-overview.webp")
	cover.size_flags_vertical=Control.SIZE_EXPAND_FILL
	root.add_child(cover)
	root.add_child(label("Уютный район • 3 договора / 60 адресов",18))
	root.add_child(label("20 областей • 999 адресов в каждой\nВ нативном тесте доступна первая смена.",13))
	root.add_child(button("Подготовить смену",prep))
	root.add_child(button("Назад",menu))
func prep():
	clear("prep")
	root.add_child(label("Подготовка смены",26))
	root.add_child(label("День 1 • 08:00–16:00 • "+str(int(sim.state.money))+" ₽",13))
	for cr in sim.state.crews:
		var v: Dictionary=sim.state.vehicles[int(cr.vehicle)]
		var m: Dictionary=sim.catalog.models.filter(func(x):return x.id==v.model)[0]
		var panel=PanelContainer.new()
		panel.add_theme_stylebox_override("panel",style(PANEL,Color("#385364")))
		var line=HBoxContainer.new()
		panel.add_child(line)
		var pic=TextureRect.new()
		var atlas=AtlasTexture.new()
		atlas.atlas=load("res://assets/fleet-reference.png")
		var r: Array=m.art.rect
		atlas.region=Rect2(r[0],r[1],r[2],r[3])
		pic.texture=atlas
		pic.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.custom_minimum_size=Vector2(72,112)
		line.add_child(pic)
		var info=VBoxContainer.new()
		info.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		info.add_child(label("Б"+str(int(cr.id)+1)+" • "+sim.catalog.roles[int(cr.service)],16))
		info.add_child(label(m.name,13))
		for id in cr.members:
			var p: Dictionary=sim.state.employees[int(id)]
			info.add_child(label(p.name+" · ур. "+str(int(p.level)),12))
		info.add_child(label("Топливо "+str(int(v.fuel))+"% · склад "+str(int(sim.state.stock[int(cr.service)])),12))
		line.add_child(info)
		root.add_child(panel)
	var gap=Control.new()
	gap.size_flags_vertical=Control.SIZE_EXPAND_FILL
	root.add_child(gap)
	root.add_child(button("Начать смену",start_game))
	root.add_child(button("В меню",menu))
func start_game():
	sim.begin()
	sim.save_game()
	dispatch_screen()
func set_speed(n: int):
	playing=n!=0
	speed=maxi(1,n)
func save_exit():
	sim.save_game()
	menu()
func dispatch_screen():
	clear("dispatch")
	clock=label("",15)
	root.add_child(clock)
	var controls=HBoxContainer.new()
	for n in [0,1,2,4]:
		var b=button("Ⅱ" if n==0 else str(n)+"×",set_speed.bind(n))
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		controls.add_child(b)
	root.add_child(controls)
	city=CityMap.new()
	city.size_flags_vertical=Control.SIZE_EXPAND_FILL
	city.custom_minimum_size=Vector2(0,320)
	root.add_child(city)
	city.setup(sim)
	city.crew_selected.connect(select_crew)
	city.incident_selected.connect(func():send_crew())
	rack=HBoxContainer.new()
	for cr in sim.state.crews:
		var id=int(cr.id)
		var b=button("Б"+str(id+1),func():select_crew(id))
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		rack.add_child(b)
	root.add_child(rack)
	call_title=label("",17)
	call_detail=label("",12)
	root.add_child(call_title)
	root.add_child(call_detail)
	action=button("Назначить",send_crew)
	root.add_child(action)
	root.add_child(button("Сохранить и выйти",save_exit))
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
	clock.text="ДЕНЬ 1  %02d:%02d     %s ₽   • Дождь" % [8+floori(minute/60.0),minute%60,str(int(sim.state.money))]
	for i in range(3):
		var b: Button=rack.get_child(i)
		var cr: Dictionary=sim.state.crews[i]
		var statuses={"idle":"Готов","travel":"В пути","repair":"Работы","returning":"База"}
		b.text=("● " if selected==i else "")+"Б"+str(i+1)+"\n"+statuses[cr.status]
	if sim.state.calls.is_empty():
		call_title.text="Нет активных заявок"
		call_detail.text="Ожидайте следующего обращения"
		action.disabled=true
	else:
		var c: Dictionary=sim.state.calls[0]
		call_title.text=c.title
		var status={"new":"Ожидает","travel":"В пути","repair":"Работы"}
		call_detail.text=c.address+" • "+status[c.status]+"\n"+sim.catalog.roles[int(c.service)]+" · норматив "+str(maxi(0,int(c.due-sim.state.minute)))+" мин"
		if c.status!="new":
			call_detail.text+=" · осталось "+str(int(c.remaining))+" мин"
		else:
			call_detail.text+="\nПриоритет "+str(int(c.priority))+"/3 · материалы "+str(int(c.quantity))+" компл. · ETA "+str(int(c.travel+(c.rush if minute<90 or minute>390 else 0)))+" мин"
		var reason: String=sim.reason(selected)
		action.disabled=reason!=""
		action.text="Назначить Б"+str(selected+1) if reason=="" else reason
	city.queue_redraw()
func report():
	clear("report")
	root.add_child(label("Смена завершена",28))
	root.add_child(label("Выполнено "+str(sim.state.results.filter(func(r):return r.success).size())+"/3",22))
	root.add_child(label("Баланс "+str(int(sim.state.money))+" ₽",18))
	for r in sim.state.results:
		root.add_child(label(("✓ " if r.success else "× ")+r.title+" · ущерб "+str(int(r.damage))+" ₽",14))
	root.add_child(label("Это первый нативный срез. Продолжение кампании и перенос старых сохранений ещё не подключены.",13))
	root.add_child(button("В меню",menu))
func _process(delta):
	if screen_name!="dispatch" or not playing:
		return
	elapsed+=delta*speed
	while elapsed>=1.0:
		elapsed-=1.0
		var previous_cursor = sim.state.cursor
		sim.tick()
		if sim.state.cursor>previous_cursor:
			playing=false
			sim.save_game()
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
