extends Control
const Shift = preload("res://simulation/Career.gd")
const Catalog = preload("res://data/GameCatalog.gd")
const UI = preload("res://ui/Screen.gd")
const MENU = preload("res://scenes/menu/MainMenu.tscn")
const DISTRICT = preload("res://scenes/districts/DistrictSelect.tscn")
const PREP = preload("res://scenes/prep/ShiftPreparation.tscn")
const DISPATCH = preload("res://scenes/dispatch/Dispatch.tscn")
const NORTH=preload("res://scenes/dispatch/North.tscn")
var classic_map=false
const REPORT = preload("res://scenes/report/ShiftReport.tscn")
const WHITE=UI.WHITE
const GREEN=UI.GREEN
const PANEL=UI.PANEL
const LINE=UI.LINE
var sim
var view
var screen_name=""
var prep_tab=0
var debug_ui_revision=0
var debug_ui_request=0
var root:
	get:
		return view.root if is_instance_valid(view) else null
var city:
	get:
		return view.city if is_instance_valid(view) else null

func _ready():
	var raw = Catalog.load_catalog()
	if raw.is_empty():
		push_error("Game catalog missing")
		return
	sim = Shift.new(raw)
	var t = Theme.new()
	t.default_font_size = 14
	t.default_font=preload("res://assets/north/OpenSans-Regular.ttf")
	t.set_font("font","Button",UI.BOLD)
	t.set_color("font_color","Label",WHITE)
	for key in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
		t.set_color(key,"Button",WHITE)
	t.set_color("font_disabled_color","Button",Color("#768a98"))
	t.set_stylebox("normal","Button",style(PANEL,Color.TRANSPARENT,7))
	t.set_stylebox("hover","Button",style(Color("#29444c"),Color.TRANSPARENT,7))
	t.set_stylebox("pressed","Button",style(Color("#215b47"),Color.TRANSPARENT,7))
	t.set_stylebox("disabled","Button",style(Color("#14232e"),Color.TRANSPARENT,7))
	t.set_stylebox("focus","Button",style(Color(0,0,0,0),GREEN,8))
	theme = t
	menu()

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


func open_screen(scene: PackedScene, method: String, name: String):
	if is_instance_valid(view):
		remove_child(view)
		view.queue_free()
	view=scene.instantiate()
	add_child(view)
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	view.attach(sim,self)
	screen_name=name
	print("UPRAVDOM_SCREEN=",name)
	if name=="prep":
		view.prep_tab=prep_tab
	view.call(method)
	if OS.is_debug_build() and OS.has_feature("android"):
		debug_buttons_after_layout(view)

func menu():
	open_screen(MENU,"menu","menu")
func settings():
	open_screen(MENU,"settings","settings")
func district():
	open_screen(DISTRICT,"district","district")
func prep():
	open_screen(PREP,"prep","prep")
func report():
	open_screen(REPORT,"report","report")
func dispatch_screen():
	var north=not classic_map and sim.state.region==0 and sim.state.district==0
	open_screen(NORTH if north else DISPATCH,"dispatch_screen","dispatch")
func change_map():
	classic_map=not classic_map
	dispatch_screen()
func new_game():
	sim.reset()
	prep_tab=0
	district()
func load_game():
	if sim.restore():
		resume_game()
func resume_game():
	if sim.state.phase=="prep":
		prep()
	elif sim.state.phase=="report":
		report()
	else:
		dispatch_screen()
func select_prep_tab(n: int):
	prep_tab=n
	prep()
func start_game():
	if not sim.begin():
		if is_instance_valid(view) and view.has_method("show_start_error"):
			view.show_start_error(sim.begin_reason())
		return
	if not classic_map and sim.state.region==0 and sim.state.district==0:
		sim.open_board()
	sim.save_game()
	dispatch_screen()
# Test and input adapters: screen owns the dispatch interaction.
func select_crew(id: int):
	view.select_crew(id)
func send_crew():
	view.send_crew()
func refresh():
	view.refresh()
func toggle_call():
	view.toggle_call()
func _notification(what):
	if what==NOTIFICATION_APPLICATION_PAUSED and sim!=null and screen_name in ["dispatch","prep","report","district","office"]:
		if screen_name=="dispatch" and is_instance_valid(view):
			view.set_speed(0)
		sim.save_game()

# Debug APK automation reads observed control rectangles; no guessed tap points.
# This emits layout metadata only and has no release or gameplay behavior.
func debug_buttons_after_layout(target: Control):
	debug_ui_request+=1
	var request=debug_ui_request
	for frame in range(3):
		await get_tree().process_frame
	if request!=debug_ui_request or not is_instance_valid(target) or target!=view:
		return
	var buttons=[]
	collect_debug_buttons(target,buttons)
	if target.has_method("map_targets"):
		target.map_targets(buttons)
	debug_ui_revision+=1
	# Android's native logger truncates long messages. Persist the complete
	# observed layout atomically and log only a small ready marker. No gameplay
	# state or test-only setters are exposed by this debug-only output.
	var snapshot_path="user://native-ui-snapshot.json"
	var snapshot={"screen":screen_name,"revision":debug_ui_revision,"buttons":buttons,"save_path":ProjectSettings.globalize_path(Shift.SAVE_PATH)}
	var file=FileAccess.open(snapshot_path+".tmp",FileAccess.WRITE)
	if file==null:
		push_error("Could not write Android UI snapshot")
		return
	file.store_string(JSON.stringify(snapshot))
	file.close()
	if DirAccess.rename_absolute(ProjectSettings.globalize_path(snapshot_path+".tmp"),ProjectSettings.globalize_path(snapshot_path))!=OK:
		push_error("Could not publish Android UI snapshot")
		return
	print("UPRAVDOM_UI=",JSON.stringify({"screen":screen_name,"revision":debug_ui_revision,"snapshot_path":ProjectSettings.globalize_path(snapshot_path)}))

func collect_debug_buttons(node: Node,buttons: Array):
	if node is Button and node.is_visible_in_tree() and not node.disabled:
		var rect: Rect2=node.get_global_rect()
		var visible_rect=rect.intersection(get_viewport_rect())
		var ancestor=node.get_parent()
		while ancestor is Control:
			if ancestor.clip_contents:
				visible_rect=visible_rect.intersection(ancestor.get_global_rect())
			ancestor=ancestor.get_parent()
		# A hidden/clipped scroll row must never become a guessed Android tap.
		if visible_rect.has_area() and visible_rect.has_point(rect.get_center()):
			var transform=get_viewport().get_screen_transform()
			var origin: Vector2=transform*visible_rect.position
			var end: Vector2=transform*visible_rect.end
			buttons.append({"text":node.text,"action":node.get_meta("qa_action",""),"x":origin.x,"y":origin.y,"w":end.x-origin.x,"h":end.y-origin.y})
	for child in node.get_children():
		collect_debug_buttons(child,buttons)

const OFFICE=preload("res://scenes/Office.tscn")
const SECTIONS=["Карта","Заявки","Бригады","План","Финансы"]
var section=0

func next_day():
	if sim.next_day():
		sim.save_game()
		prep_tab=0
		prep()

func navigation(parent,active):
	var bar=view.row(1)
	for i in range(SECTIONS.size()):
		var b=view.flat_button(SECTIONS[i],office.bind(i),0)
		b.add_theme_font_size_override("font_size",11)
		b.add_theme_color_override("font_color",GREEN if i==active else WHITE)
		view.fill(b)
		bar.add_child(b)
	parent.add_child(bar)

func office(index):
	if index==0:
		if sim.state.phase=="prep":
			prep()
		else:
			dispatch_screen()
		return
	section=index
	open_screen(OFFICE,"show_page","office")
