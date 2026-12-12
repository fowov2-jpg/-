extends Control
const Shift = preload("res://shift.gd")
const CityMap = preload("res://city_map.gd")
const BG = Color("#031522")
const PANEL = Color("#0a2738")
const LINE = Color("#1c4559")
const GREEN = Color("#00f49a")
const MUTED = Color("#a2bcd0")
const WHITE = Color("#f3f9ff")
const GOLD = Color("#efc374")
const COLORS = [Color("#61bce9"),Color("#eac477"),Color("#72cf9d")]
const ROLE_SHORT = ["Сантехника","Электрика","Ремонт"]
const STATUS = {"idle":"Готова","travel":"В пути","inspection":"Осмотр","repair":"Работы","returning":"На базу"}
const BOLD=preload("res://assets/north/OpenSans-Bold.ttf")
const HEAVY=preload("res://assets/north/OpenSans-ExtraBold.ttf")
const DARK=Color("#001c22")
var sim
var app
var root: VBoxContainer
var city
var heading_font: FontVariation
var staff_atlas: Texture2D = preload("res://assets/staff-portraits.png")
var fleet_texture: Texture2D = preload("res://assets/fleet-reference.png")
var fleet_old: Texture2D = preload("res://assets/fleet-atlas.webp")

func style(color: Color, border: Color, radius=10, pad=10) -> StyleBoxFlat:
	var b = StyleBoxFlat.new()
	b.bg_color = color
	b.border_color = border
	b.set_border_width_all(1 if border.a>0 else 0)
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
	if font_size>=18 and heading_font!=null:
		l.add_theme_font_override("font",heading_font)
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
	# Navigation/rebuild callbacks may remove this control. Wait until Godot
	# finishes dispatching the current touch and its emulated mouse event.
	b.pressed.connect(cb,CONNECT_DEFERRED)
	if primary:
		var face=style(Color("#05ef99"),Color("#56ffc5"),11,8)
		face.shadow_color=Color("#00f29742")
		face.shadow_size=7
		face.border_width_bottom=3
		face.border_color=Color("#00cb8d")
		b.add_theme_stylebox_override("normal",face)
		b.add_theme_stylebox_override("hover",style(Color("#47ffb3"),GREEN,11,8))
		b.add_theme_stylebox_override("pressed",style(Color("#00bf85"),GREEN,11,8))
		for key in ["font_color","font_hover_color","font_pressed_color","font_focus_color","icon_normal_color","icon_hover_color","icon_pressed_color","icon_focus_color"]:
			b.add_theme_color_override(key,DARK)
		b.add_theme_font_override("font",HEAVY)
		b.add_theme_font_size_override("font_size",16)
		b.text=b.text.to_upper()
	return b

func flat_button(text: String, cb: Callable, width=44) -> Button:
	var b = button(text,cb,false,44)
	b.custom_minimum_size.x = width
	b.add_theme_stylebox_override("normal",style(Color("#182b38"),Color("#334e60"),7,4))
	return b

func icon_button(name: String, cb: Callable, width=44, height=44) -> Button:
	var b=button("",cb,false,height)
	b.custom_minimum_size.x=width
	b.icon=load("res://assets/ui/"+name+".svg")
	b.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER
	b.expand_icon=true
	b.add_theme_constant_override("icon_max_width",20)
	b.add_theme_stylebox_override("normal",style(Color("#20343e"),Color.TRANSPARENT,6,8))
	b.add_theme_stylebox_override("hover",style(Color("#304956"),Color.TRANSPARENT,6,8))
	return b

func tab_button(text: String, cb: Callable, active: bool) -> Button:
	var b=button(text,cb,false,44)
	var s=style(Color("#263f43") if active else Color("#14242f"),Color.TRANSPARENT,3,6)
	if active:
		s.border_color=GREEN
		s.border_width_bottom=2
	b.add_theme_stylebox_override("normal",s)
	b.add_theme_color_override("font_color",WHITE if active else MUTED)
	b.add_theme_font_size_override("font_size",14)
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
	var sb=style(color,border,8,pad)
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
	# The first row of the original supplied sheet is the existing six-person
	# roster, in the same order as the previous 64x76 thumbnail atlas.
	# Keep the original pixels and full portrait; crop only at display time.
	t.region=Rect2(10+(id%6)*240,10+(floori(id/6.0)%2)*280,220,260)
	t.filter_clip=true
	return image(t,w,h)

func icon(name: String, dimension=24) -> TextureRect:
	var t: Texture2D=load("res://assets/ui/"+name+".svg")
	return image(t,dimension,dimension)

func service_icon(service: int, dimension=24) -> TextureRect:
	return icon(["water","power","repair"][service],dimension)

func clear(_name: String):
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
	h.add_child(icon_button("back",back))
	var c=column(1)
	fill(c)
	c.add_child(label(subtitle,10,GREEN))
	c.add_child(label(title,24))
	h.add_child(c)
	root.add_child(h)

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

func scroll_content(parent: Container) -> VBoxContainer:
	var scroll=ScrollContainer.new()
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	parent.add_child(scroll)
	var list=column(9)
	fill(list)
	scroll.add_child(list)
	return list

func attach(model, controller):
	sim=model
	app=controller
	heading_font=FontVariation.new()
	heading_font.base_font=BOLD
	heading_font.variation_embolden=0.0

func crew_strip(parent,strip):
	if strip.get_child_count()<=3:
		parent.add_child(strip)
		return
	var scroll=ScrollContainer.new()
	scroll.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size.y=66
	for child in strip.get_children():
		child.custom_minimum_size.x=102
	scroll.add_child(strip)
	parent.add_child(scroll)

func glyph(key,dim=20,tint=WHITE):
	var tex=image(load("res://assets/north/"+key+".svg"),dim,dim)
	tex.modulate=tint
	return tex

func bold(txt,px=14,tint=WHITE,centered=false):
	var l=label(txt,px,tint)
	l.add_theme_font_override("font",BOLD)
	if centered:
		l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	return l

func action_icon(b,key):
	b.icon=load("res://assets/north/"+key+".svg")
	b.expand_icon=true
	b.add_theme_constant_override("icon_max_width",22)
	b.add_theme_constant_override("h_separation",12)
	b.icon_alignment=HORIZONTAL_ALIGNMENT_LEFT
	return b

func topbar(txt,back):
	var line=row(4)
	line.add_child(icon_button("back",back))
	var title=bold(txt.to_upper(),16,WHITE,true)
	fill(title)
	line.add_child(title)
	var space=Control.new()
	space.custom_minimum_size.x=44
	line.add_child(space)
	root.add_child(line)
	return line

func crop(texture,rect):
	var a=AtlasTexture.new()
	a.atlas=texture
	a.region=rect
	a.filter_clip=true
	return a

func event_art(index:int):
	return crop(load("res://assets/north/events.png"),Rect2(2+768*(index%2),2+512*floori(index/2.0),764,508))

func ride(cr):
	var m=sim.model_of(sim.state.vehicles[int(cr.vehicle)])
	var i=0 if "uaz" in m.id else 1
	if m.get("kind")=="tipper":
		i=2
	elif m.get("kind")=="lift":
		i=3
	elif not ("uaz" in m.id or "gazelle" in m.id):
		return art(cr.vehicle)
	return crop(preload("res://assets/north/trucks.png"),Rect2(768*(i%2),512*floori(i/2.0),768,512))

func crew_name(cr):
	var m=sim.model_of(sim.state.vehicles[int(cr.vehicle)])
	return "АВР-%02d  ·  %s" % [cr.id+1,m.name.split(",")[0]]

func crew_tile(cr,cb,detail,accent=true,compact=false):
	var b=button("",cb,false,78 if compact else 94)
	var edge=style(Color("#07363a") if accent else PANEL,GREEN if accent else LINE,10,0)
	if accent:
		edge.border_width_left=4
		edge.shadow_color=Color("#00ed9630")
		edge.shadow_size=4
	b.add_theme_stylebox_override("normal",edge)
	var box=row(7)
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.offset_left=9
	box.offset_right=-9
	box.offset_top=5
	box.offset_bottom=-5
	b.add_child(box)
	box.add_child(image(ride(cr),83 if compact else 96,54))
	var info=column(1)
	fill(info)
	box.add_child(info)
	var title=bold(crew_name(cr),13)
	title.autowrap_mode=TextServer.AUTOWRAP_OFF
	title.clip_text=true
	info.add_child(title)
	info.add_child(label(["Сантехническая бригада","Электромонтажная служба","Ремонтная бригада"][int(cr.service)],11,MUTED))
	if not compact:
		var people=row(4)
		for id in cr.members:
			people.add_child(portrait(id,20,23))
		info.add_child(people)
	info.add_child(bold(detail,11,GREEN if accent else MUTED))
	info.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	box.add_child(icon("check" if accent else "chevron",19))
	passthrough(box)
	return b

func passthrough(c):
	c.mouse_filter=Control.MOUSE_FILTER_IGNORE
	for child in c.get_children():
		if child is Control:
			passthrough(child)

func icon_tab(txt,key,cb,active):
	var b=flat_button("",cb,0)
	fill(b)
	b.custom_minimum_size.y=53
	var face=style(Color("#064337") if active else Color("#082232"),GREEN if active else LINE,7,1)
	face.border_width_bottom=3 if active else 1
	b.add_theme_stylebox_override("normal",face)
	var stack=column(3)
	b.add_child(stack)
	stack.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stack.alignment=BoxContainer.ALIGNMENT_CENTER
	stack.add_child(glyph(key,19,GREEN if active else MUTED))
	stack.add_child(bold(txt,10,WHITE if active else MUTED,true))
	passthrough(stack)
	b.tooltip_text=txt
	return b
