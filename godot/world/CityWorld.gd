extends Node2D
# Immutable authored block geometry. The camera only changes transforms;
# the original district atlases are never redrawn by simulation ticks.
var textures: Array[Texture2D]=[]
var city_material: ShaderMaterial
@onready var blocks=$Blocks
@onready var roads=$Roads
@onready var camera=$Camera2D
func setup(catalog: Dictionary):
	city_material=ShaderMaterial.new()
	city_material.shader=preload("res://world/CityPalette.gdshader")
	for name in catalog.art:
		textures.append(load("res://assets/districts/"+name))
	var tw=float(catalog.tile_width)
	var th=float(catalog.tile_height)
	for layout in catalog.layouts:
		var base=Vector2(float(layout.col)*tw,float(layout.row)*th)
		if layout.river!=null:
			add_block(int(layout.kind),base,Rect2(60,76,tw,th),layout.river.flip)
		else:
			for q in range(4):
				var x=(q%2)*708
				var y=434 if q>=2 else 0
				var h=440 if q>=2 else 434
				add_block(int(layout.quarters[q]),base+Vector2(x,y),Rect2(60+x,76+y,708,h),false)
	roads.setup(catalog)
	camera.make_current()
func add_block(kind: int,origin: Vector2,source: Rect2,flip: bool):
	var t: Texture2D=textures[kind]
	var ratio=Vector2(t.get_width()/1536.0,t.get_height()/1024.0)
	var sprite=Sprite2D.new()
	sprite.texture=t
	sprite.material=city_material
	sprite.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	sprite.centered=false
	sprite.position=origin
	sprite.region_enabled=true
	sprite.region_rect=Rect2(source.position*ratio,source.size*ratio)
	sprite.region_filter_clip_enabled=true
	sprite.flip_h=flip
	sprite.scale=Vector2(1.0/ratio.x,1.0/ratio.y)
	blocks.add_child(sprite)
func set_view(center: Vector2,zoom: float):
	camera.position=center
	camera.zoom=Vector2(zoom,zoom)
	camera.force_update_scroll()
	roads.set_view(center,zoom,get_viewport_rect().size)
	city_material.set_shader_parameter("detail",smoothstep(0.18,0.82,zoom))
