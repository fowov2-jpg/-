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
	cover.pivot_offset=size/2
	var pan=cover.create_tween().set_loops()
	pan.tween_property(cover,"scale",Vector2(1.08,1.08),14).set_trans(Tween.TRANS_SINE)
	pan.tween_property(cover,"scale",Vector2.ONE,14).set_trans(Tween.TRANS_SINE)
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
	var saved=FileAccess.file_exists(Shift.SAVE_PATH)
	if saved and sim.restore():
		var summary=label("ДЕНЬ %d    /    %s район    /    %s" % [sim.state.day,sim.group().name,money(sim.state.money)],13,WHITE)
		summary.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		root.add_child(summary)
		root.add_child(button("Продолжить",app.load_game,true,56))
	elif saved:
		root.add_child(label("Сохранение не читается. В настройках можно загрузить копию.",13,GOLD))
	var start=button("Новая игра",confirm_new if saved else app.new_game,not saved,52)
	start.add_theme_font_size_override("font_size",17)
	root.add_child(start)
	var options=button("Настройки",app.settings,false,46)
	options.add_theme_font_size_override("font_size",14)
	options.add_theme_stylebox_override("normal",style(Color("#101e29a0"),Color.TRANSPARENT,8,10))
	options.add_theme_color_override("font_color",MUTED)
	root.add_child(options)
	root.add_child(flat_button("Об игре",about))
	var edition=label("УПРАВДОМ   /   КАРЬЕРА   ·   1.0 БЕТА",10,Color("#7f98a8"))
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
	root.add_child(button("Импорт компании  ·  Godot / веб v9",choose.bind(false)))
	var export_button=button("Экспорт компании",choose.bind(true))
	export_button.disabled=not FileAccess.file_exists(Shift.SAVE_PATH)
	root.add_child(export_button)
	for suffix in [".backup",".original"]:
		if FileAccess.file_exists(Shift.SAVE_PATH+suffix):
			root.add_child(button("Восстановить копию" if suffix==".backup" else "Вернуться к исходной версии",read_save.bind(Shift.SAVE_PATH+suffix)))

func choose(exporting):
	var dialog=FileDialog.new()
	dialog.use_native_dialog=true
	dialog.access=FileDialog.ACCESS_FILESYSTEM
	dialog.file_mode=FileDialog.FILE_MODE_SAVE_FILE if exporting else FileDialog.FILE_MODE_OPEN_FILE
	dialog.add_filter("*.json","Управдом")
	add_child(dialog)
	if exporting:
		dialog.current_file="upravdom.json"
		dialog.file_selected.connect(write_save)
	else:
		dialog.file_selected.connect(read_save)
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered_ratio(0.94)

func write_save(path):
	var file=FileAccess.open(path,FileAccess.WRITE)
	if file==null:
		settings_notice.text="Не удалось записать файл"
		return
	file.store_string(FileAccess.get_file_as_string(Shift.SAVE_PATH))
	file.flush()
	settings_notice.text="Компания экспортирована" if file.get_error()==OK else "Ошибка экспорта"

func read_save(path):
	if sim.import_company(path):
		app.menu()
	else:
		settings_notice.text="Не удалось импортировать файл. Текущая компания сохранена."

func confirm_new():
	var d=ConfirmationDialog.new()
	d.dialog_text="Начать заново? Текущая компания останется в резервной копии."
	d.dialog_autowrap=true
	d.ok_button_text="Начать заново"
	d.cancel_button_text="Назад"
	add_child(d)
	d.confirmed.connect(func():
		var path=ProjectSettings.globalize_path(Shift.SAVE_PATH)
		if DirAccess.copy_absolute(path,path+".backup")==OK:
			app.new_game()
		else:
			root.add_child(label("Не удалось создать резервную копию",14,GOLD)),CONNECT_DEFERRED)
	d.popup_centered(Vector2i(300,180))

func about():
	clear("about")
	header("Об игре","УПРАВДОМ   /   УК «УЮТ»",app.menu)
	var list=scroll_content(root)
	list.add_child(label("Три дома. Три бригады. Целый город под твою ответственность.",23))
	list.add_child(label("Смена длится с 08:00 до 16:00. В «Заявках» можно поговорить с жителем. Выберите бригаду и нажмите на происшествие на карте. Следите за сроком, запасами и доверием домов.",16))
	list.add_child(label("Между сменами откройте «Управление компанией». Принимайте дома на обслуживание и открывайте районы. При отрицательном балансе или доверии ниже 25% компания закроется.",16,MUTED))
	list.add_child(label("Игра работает без интернета. Перед удалением приложения экспортируйте компанию в настройках.",14,GREEN))
