extends "res://ui/Screen.gd"

const SETTINGS_PATH = "user://display-settings.cfg"
var settings_notice: Label

func menu():
	load_display_settings()
	clear("menu")
	var cover=image(load("res://assets/campaign-cover.png"),0,0,true)
	cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(cover)
	move_child(cover,1)
	var fade=ColorRect.new()
	fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var shader=Shader.new()
	shader.code="shader_type canvas_item; void fragment(){ float top=1.0-smoothstep(0.0,0.31,UV.y); float bottom=smoothstep(0.51,0.98,UV.y); COLOR=vec4(0.025,0.055,0.085,clamp(0.08+0.79*top+0.91*bottom,0.0,0.98)); }"
	var mat=ShaderMaterial.new()
	mat.shader=shader
	fade.material=mat
	add_child(fade)
	move_child(fade,2)
	root.offset_left=26
	root.offset_right=-26
	root.offset_top=38
	root.offset_bottom=-24
	root.add_theme_constant_override("separation",10)
	var brand=row(12)
	brand.add_child(icon("home",40))
	var brand_text=column(2)
	fill(brand_text)
	brand_text.add_child(inline_label("УПРАВДОМ",34))
	brand_text.add_child(inline_label("КОММУНАЛЬНАЯ СЛУЖБА «УЮТ»",10,GREEN))
	brand.add_child(brand_text)
	root.add_child(brand)
	stretch(root)
	var start=button("Новая игра",app.new_game,true,58)
	start.add_theme_font_size_override("font_size",18)
	start.icon=load("res://assets/ui/chevron.svg")
	start.icon_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	start.expand_icon=true
	start.add_theme_constant_override("icon_max_width",18)
	root.add_child(start)
	var resume=button("Продолжить",app.load_game,false,54)
	resume.add_theme_font_size_override("font_size",17)
	resume.add_theme_stylebox_override("normal",style(Color("#182b36e8"),Color("#526471"),8,12))
	resume.disabled=not FileAccess.file_exists(Shift.SAVE_PATH)
	root.add_child(resume)
	var options=button("Настройки",app.settings,false,46)
	options.add_theme_font_size_override("font_size",14)
	options.add_theme_stylebox_override("normal",style(Color("#101e29a0"),Color.TRANSPARENT,8,10))
	options.add_theme_color_override("font_color",MUTED)
	root.add_child(options)
	var edition=label("DEV 5  ·  ПЕРВАЯ СМЕНА",10,Color("#7f98a8"))
	edition.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(edition)

func load_display_settings():
	var config=ConfigFile.new()
	var frames=60
	if config.load(SETTINGS_PATH)==OK:
		frames=int(config.get_value("display","max_fps",60))
	Engine.max_fps=frames if frames in [30,60] else 60

func set_frame_rate(frames: int):
	Engine.max_fps=frames
	var config=ConfigFile.new()
	config.set_value("display","max_fps",frames)
	var result=config.save(SETTINGS_PATH)
	settings()
	settings_notice.text="Настройка сохранена" if result==OK else "Частота применена. Не удалось сохранить настройку."
	settings_notice.add_theme_color_override("font_color",GREEN if result==OK else GOLD)

func settings():
	clear("settings")
	header("Настройки","УПРАВДОМ",app.menu)
	var p=panel(root,PANEL,Color.TRANSPARENT,18)
	p.add_child(label("Плавность движения",23))
	p.add_child(label("Частота кадров",12,MUTED))
	var choices=row(8)
	for fps in [30,60]:
		var selected=Engine.max_fps==fps
		var b=tab_button(str(fps)+" кадров/с",set_frame_rate.bind(fps),selected)
		b.custom_minimum_size.y=56
		fill(b)
		choices.add_child(b)
	p.add_child(choices)
	p.add_child(label("30 — меньше расход заряда.\n60 — более плавная карта и движение техники.",14,MUTED))
	settings_notice=label("Применяется ко всем игровым экранам.",12,MUTED)
	p.add_child(settings_notice)
	stretch(root)
