extends "res://ui/Screen.gd"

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
	root.add_child(button("НОВАЯ ИГРА     ›",app.new_game,true,58))
	var resume=button("Продолжить",app.load_game,false,52)
	resume.disabled=not FileAccess.file_exists(Shift.SAVE_PATH)
	root.add_child(resume)
	root.add_child(button("Настройки",app.settings,false,48))
	root.add_child(label("Нативная тестовая версия  •  1.0 Dev 3",11,MUTED))

func settings():
	clear("settings")
	header("Настройки","УК «УЮТ»",app.menu)
	var p=panel(root)
	p.add_child(label("Частота кадров",19))
	p.add_child(label("30 FPS — экономия заряда. 60 FPS — плавное движение.",13,MUTED))
	p.add_child(button("30 кадров/с",func():Engine.max_fps=30))
	p.add_child(button("60 кадров/с",func():Engine.max_fps=60))
	stretch(root)

