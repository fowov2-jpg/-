extends Control
# An inspection view of the existing authored fleet texture.
# No substitute model, new paintwork or altered vehicle proportions.
var texture: Texture2D
var accent=Color("#6bd6a4")

func _ready():
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)

func _draw():
	if texture==null:
		return
	var center=size*0.5
	var frame=Rect2(Vector2(5,3),size-Vector2(10,6))
	var pad=StyleBoxFlat.new()
	pad.bg_color=Color("#142a34")
	pad.set_corner_radius_all(8)
	draw_style_box(pad,frame)
	var line=Color(accent,0.18)
	for edge in [Vector2(13,13),Vector2(size.x-13,13),Vector2(13,size.y-13),Vector2(size.x-13,size.y-13)]:
		var direction=1.0 if edge.x<center.x else -1.0
		draw_line(edge,edge+Vector2(direction*7,0),line,1,true)
	var scale_factor=minf((size.x-20)/texture.get_width(),(size.y-14)/texture.get_height())
	var image_size=texture.get_size()*scale_factor
	var target=Rect2(center-image_size*0.5,image_size)
	draw_texture_rect(texture,Rect2(target.position+Vector2(3,5),image_size),false,Color(0,0,0,0.4))
	draw_texture_rect(texture,target,false)
