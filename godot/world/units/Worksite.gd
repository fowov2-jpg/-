extends RefCounted
# Uses the project's authored Blender prop atlas and actual crew membership.
# Movement is presentation-only; the simulation owns all arrival/work timers.
const TEXTURE=preload("res://assets/worksite/props.webp")
static var frames: Dictionary={}

static func draw_prop(canvas: CanvasItem,name: String,position: Vector2,length: float,rotation=0.0):
	if frames.is_empty():
		frames=JSON.parse_string(FileAccess.get_file_as_string("res://assets/worksite/frames.json"))
	if not frames.has(name):
		return
	var f=frames[name].frame
	var scale_factor=length/float(f[4])
	canvas.draw_set_transform(position,rotation)
	canvas.draw_texture_rect_region(TEXTURE,Rect2(-float(f[5])*scale_factor,-float(f[6])*scale_factor,float(f[3])*scale_factor,float(f[4])*scale_factor),Rect2(f[1],f[2],f[3],f[4]))
	canvas.draw_set_transform(Vector2.ZERO)

static func draw_site(map,crew: Dictionary,call: Dictionary):
	if map.zoom<0.55 or not crew.status in ["inspection","repair"]:
		return
	var parked: Vector2=map.pose(crew).point
	var target: Vector2=map.vec(call.point)
	var direction=(target-parked).normalized()
	if direction.length()<0.5:
		direction=Vector2.RIGHT
	var across=direction.orthogonal()
	var elapsed=float(call.total-call.remaining)+map.fraction
	var inspection=float(call.get("inspection_minutes",0))
	var walk=smoothstep(0.0,2.0,maxf(0.0,elapsed-inspection)) if crew.status=="repair" else 0.0
	var stop=target-direction*minf(32.0,parked.distance_to(target)*0.25)
	var near_vehicle=parked+direction*22.0
	var at=near_vehicle.lerp(stop,walk)
	for side in [-1,1]:
		draw_prop(map,"cone",map.project(parked+across*17+direction*26*side),maxf(5,9*map.zoom))
	draw_prop(map,"toolbox",map.project(parked-across*22),maxf(7,12*map.zoom))
	if crew.status=="repair":
		var equipment=["pump","cable-reel","generator"][int(crew.service)]
		draw_prop(map,equipment,map.project(stop-across*17),maxf(9,17*map.zoom))
		var cable=PackedVector2Array([map.project(parked-across*10),map.project(parked-direction*15-across*24),map.project(stop-across*17)])
		map.draw_polyline(cable,Color("#a09363") if int(crew.service)==1 else Color("#293c44"),1.5,true)
	for index in range(crew.members.size()):
		var side=1.0 if index%2 else -1.0
		var step=int(floor((map.sim.state.minute+map.fraction)*3.0+index*2))%4
		var position=map.project(at+across*side*10)
		draw_prop(map,"worker-"+str(int(crew.service))+"-"+str(step),position,clampf(15*map.zoom,10,19),direction.angle()+PI/2)
