extends "res://ui/Screen.gd"

const SETTINGS_PATH = "user://display-settings.cfg"
var settings_notice: Label

func menu():
	load_display_settings()
	clear("menu")
	var cover=image(load("res://assets/north/yard.png"),0,0,true)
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
	shader.code="shader_type canvas_item; void fragment(){ float top=1.0-smoothstep(0.0,0.31,UV.y); float bottom=smoothstep(0.51,0.98,UV.y); COLOR=vec4(0.025,0.055,0.085,clamp(0.02+0.42*top+0.86*bottom,0.0,0.98)); }"
	var mat=ShaderMaterial.new()
	mat.shader=shader
	fade.material=mat
	add_child(fade)
	move_child(fade,2)
	root.offset_left=20
	root.offset_right=-20
	root.offset_top=24
	root.offset_bottom=-28
	root.add_theme_constant_override("separation",10)
	var upper=Control.new()
	upper.custom_minimum_size.y=43
	root.add_child(upper)
	var brand=column(-3)
	root.add_child(brand)
	brand.add_child(glyph("leaf",104))
	var title=bold("УПРАВДОМ",47,WHITE,true)
	title.add_theme_font_override("font",HEAVY)
	title.add_theme_color_override("font_shadow_color",Color("#000f20"))
	title.add_theme_constant_override("shadow_offset_y",4)
	brand.add_child(title)
	brand.add_child(bold("У П Р А В Л Я Ю Щ А Я   К О М П А Н И Я",12,WHITE,true))
	stretch(root)
	var saved=FileAccess.file_exists(Shift.SAVE_PATH)
	var can_load=saved and sim.restore()
	if can_load:
		root.add_child(bold("День %d   ·   %s   ·   %s" % [sim.state.day,sim.group().name,money(sim.state.money)],12,WHITE,true))
	elif saved:
		root.add_child(label("Сохранение не читается. Проверьте копию в настройках.",13,GOLD))
	var start=action_icon(button("Новая игра",confirm_new if saved else app.new_game,true,62),"play")
	start.add_theme_font_size_override("font_size",20)
	root.add_child(start)
	var resume=action_icon(button("Продолжить",app.load_game,false,58),"save")
	resume.disabled=not can_load
	var settings_btn=action_icon(button("Настройки",app.settings,false,58),"gear")
	for btn in [resume,settings_btn]:
		btn.text=btn.text.to_upper()
		btn.add_theme_font_size_override("font_size",17)
		for mode in ["normal","disabled"]:
			btn.add_theme_stylebox_override(mode,style(Color("#0b293df5"),Color("#305368"),11,12))
		btn.add_theme_color_override("font_disabled_color",MUTED)
		root.add_child(btn)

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
	root.add_child(flat_button("Об игре",about))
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
