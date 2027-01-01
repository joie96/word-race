extends SceneTree
## Leave the original Poly Haven charts in the studio. Cropping at the
## native resolution keeps the individual petal folds and pollen grains.
const PIECES := [
	["flower_gazania",8192,Rect2i(0,96,1536,512),"Petal","PetalVein"],
	["flower_stinkkruid",4096,Rect2i(1250,1872,512,512),"Pollen","PollenGrain"]
]


func _initialize() -> void:
	var source := ProjectSettings.globalize_path("res://../Art/Environment/Leaves/")
	var dest := ProjectSettings.globalize_path("res://assets/Scenery/Detail/")
	for piece: Array in PIECES:
		var side: int = piece[1]
		for k in 2:
			var role := "diff" if k==0 else "nor_gl"
			var file := source.path_join("%s_%s_%dk.jpg"%[piece[0],role,side/1024])
			var image := Image.load_from_file(file)
			if not image or image.get_size()!=Vector2i(side,side):
				push_error("Missing or incomplete source "+file)
				quit(1)
				return
			var detail := image.get_region(piece[2])
			if piece[0]=="flower_stinkkruid" and k==1:
				# The flower head bends in the scan, and the model already
				# describes the dome. Keep just the short-range relief.
				var roll := detail.duplicate() as Image
				roll.resize(37,37,Image.INTERPOLATE_LANCZOS)
				roll.resize(512,512,Image.INTERPOLATE_CUBIC)
				for y in 512:
					for x in 512:
						var n := detail.get_pixel(x,y)-roll.get_pixel(x,y)
						var v := Vector2(n.r,n.g).limit_length(.46)
						detail.set_pixel(x,y,Color(.5+v.x,.5+v.y,.5+sqrt(.25-v.length_squared())))
			var target := dest.path_join(piece[3+k]+".png")
			if detail.save_png(target)!=OK:
				push_error("Unable to write "+target)
				quit(1)
				return
			print(target," ",detail.get_size())
	quit()
