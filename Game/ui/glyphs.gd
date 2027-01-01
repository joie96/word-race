extends RefCounted
## Xbox buttons, triggers, sticks and keyboard keys. Draw in the current
## CanvasItem transform so the same symbols work in a split viewport, on
## a binding button and on the wide menu. No font-specific icon glyphs.
const Lang = preload("res://i18n/language.gd")
const UI = preload("res://ui/style.gd")
const Controls = preload("res://race/controls.gd")
const DIRECTION_X := -11
const DIRECTION_Y := -12
const RIGHT_X := -13
const RIGHT_Y := -14
const LEFT := -15
const RIGHT := -16
const CROSS := -17
const TILT_LEFT := -18
const TILT_RIGHT := -19
const TILT_UP := -20
const TILT_DOWN := -21
const MOUSE_LEFT := -22
const MOUSE_RIGHT := -23
const MOUSE_WHEEL := -24
const TILT_UP_LEFT := -25
const TILT_UP_RIGHT := -26
const TILT_DOWN_LEFT := -27
const TILT_DOWN_RIGHT := -28
const SINGLE := {TILT_LEFT:Vector2.LEFT,TILT_RIGHT:Vector2.RIGHT,TILT_UP:Vector2.UP,TILT_DOWN:Vector2.DOWN,
	TILT_UP_LEFT:Vector2(-1,-1),TILT_UP_RIGHT:Vector2(1,-1),TILT_DOWN_LEFT:Vector2(-1,1),TILT_DOWN_RIGHT:Vector2(1,1)}
const AXES := {2:TILT_LEFT,3:TILT_RIGHT,8:TILT_UP,9:TILT_DOWN,11:TILT_LEFT,12:TILT_RIGHT}
const DIRECTIONS := [DIRECTION_X,DIRECTION_Y,RIGHT_X,RIGHT_Y]
const NAMES := ["Throttle / brake","Steer","Roll in midair","Flip in midair","Diagonal spin",
	"Handbrake","NitroX","Camera / look back","Reset Car","Pause"]
const FACE := {
	JOY_BUTTON_A:Color("70df57"),JOY_BUTTON_B:Color("ff6a57"),
	JOY_BUTTON_X:Color("50beff"),JOY_BUTTON_Y:Color("ffda42")
}
const DARK := Color("051023")
const EDGE := Color("afcde4")
const TOP := Color("204060")
static var caps := {}


static func binding(index: int,action: int,gamepad: bool) -> Array:
	if not gamepad: return [Controls.key_name(index,action)]
	if action in AXES: return [AXES[action]]
	return [Controls.pads[index][action]]


static func guide(index: int,i: int,gamepad: bool) -> Array:
	var pad: Array = Controls.pads[index]
	if gamepad:
		match i:
			0: return [pad[0],&"/",pad[1]]
			1: return [DIRECTION_X]
			2: return [DIRECTION_X,&"or",RIGHT_X]
			3: return [DIRECTION_Y,&"or",RIGHT_Y]
			4: return [TILT_UP_LEFT,&"diagonal"]
			5: return [pad[4]]
			6:
				if not pad.has(JOY_BUTTON_RIGHT_SHOULDER): return [pad[5],&"or",JOY_BUTTON_RIGHT_SHOULDER]
				return [pad[5]]
			7: return [pad[6],&"/",pad[7]]
			8: return [pad[10]]
			9: return [JOY_BUTTON_START]
	var actions := [[0,1],[2,3],[2,3,-1,11,12],[0,1,-1,8,9],[],[4],[5],[6,7],[10],[]]
	var keys := []
	if i==4: return [&"Roll and flip together"]
	if i==9: return ["Esc"]
	for n in actions[i]:
		if n<0: keys.append(&"or")
		else: keys.append(Controls.key_name(index,n))
	return keys


static func arrow(c: CanvasItem,at: Vector2,axis: Vector2,half: float) -> void:
	var across := axis.orthogonal()
	c.draw_colored_polygon(PackedVector2Array([at+axis*half,at+(-axis+across)*half,at+(-axis-across)*half]),UI.WHITE)


static func cap(c: CanvasItem,p: Vector2,span: float,h: float,keycap: bool) -> void:
	var radius:=maxi(2,roundi(h*(.16 if keycap else .35)))
	var id:=radius*2+int(keycap)
	if not caps.has(id):
		var style := StyleBoxFlat.new()
		style.set_corner_radius_all(radius)
		style.corner_detail = 6
		style.bg_color = Color("e6f4ff") if keycap else UI.WHITE
		style.border_color = Color("88a5bc")
		style.border_width_bottom = maxi(1,roundi(h*.105))
		style.shadow_color = DARK
		style.shadow_size = 1
		style.anti_aliasing = true
		caps[id]=style
	c.draw_style_box(caps[id],Rect2(p-Vector2(span,h)*.5,Vector2(span,h)))


static func symbol(c: CanvasItem,p: Vector2,code: int,h: float) -> void:
	p=p.round()
	var r:=h*.5
	var ink:=DARK
	var letter: String = Controls.BUTTON_LABELS.get(code,"")
	var px:=roundi(h*.64)
	if FACE.has(code):
		var color: Color = FACE[code]
		c.draw_circle(p,r+1.,DARK,true,-1.,true)
		c.draw_circle(p,r,color.darkened(.39),true,-1.,true)
		c.draw_circle(p-Vector2(0.,r*.089),r*.906,color,true,-1.,true)
		c.draw_arc(p,r*.908,3.8,5.55,18,Color(1.,1.,1.,.62),maxf(1.,h*.04),true)
		p.y-=h*.035
		px=roundi(h*.692)
	elif code in [Controls.RT,Controls.LT]:
		var sign_x:=1. if code==Controls.RT else -1.
		var outline:=PackedVector2Array()
		for q in [Vector2(-.76,.92),Vector2(-1.04,.71),Vector2(-1.04,-.2),
				Vector2(-.96,-.57),Vector2(-.79,-.79),Vector2(-.55,-.92),
				Vector2(.68,-.92),Vector2(.94,-.77),Vector2(1.04,.64),Vector2(.87,.92)]:
			outline.append(p+q*Vector2(sign_x,1.)*r)
		c.draw_colored_polygon(outline,UI.WHITE)
		outline.append(outline[0])
		c.draw_polyline(outline,DARK,maxf(1.35,h*.067),true)
		c.draw_line(p+Vector2(-.71,.76)*r,p+Vector2(.76,.76)*r,EDGE,maxf(1.,h*.086),true)
		px=roundi(h*.526)
	elif code in [JOY_BUTTON_LEFT_SHOULDER,JOY_BUTTON_RIGHT_SHOULDER]:
		cap(c,p,1.42*h,.811*h,false)
		px=roundi(h*.54)
		p.y-=h*.031
	elif code in [JOY_BUTTON_START,JOY_BUTTON_BACK]:
		c.draw_circle(p,r,DARK,true,-1.,true)
		c.draw_arc(p,r*.89,0.,TAU,32,UI.WHITE,maxf(1.4,h*.065),true)
		if code==JOY_BUTTON_START:
			for j in [-1,0,1]:
				c.draw_line(p+Vector2(-.45,j*.294)*r,p+Vector2(.45,j*.294)*r,UI.WHITE,maxf(1.24,h*.076),true)
		else:
			var size:=Vector2(.78,.597)*r
			for j in [-1,1]:
				var area:=Rect2(p+Vector2(.148,.154)*r*j-size*.5,size)
				c.draw_rect(area,DARK)
				c.draw_rect(area,UI.WHITE,false,maxf(1.04,h*.056))
		return
	elif code in [MOUSE_LEFT,MOUSE_RIGHT,MOUSE_WHEEL]:
		var radius := r*.72
		var half := Vector2(0.,r*.33)
		c.draw_line(p-half,p+half,UI.WHITE,2.*radius,true)
		for point in [p-half,p+half]: c.draw_circle(point,radius,UI.WHITE,true,-1.,true)
		var dividing := p+Vector2(0.,.04*r)
		c.draw_line(dividing-Vector2(radius,0.),dividing+Vector2(radius,0.),DARK,maxf(1.,.11*r))
		c.draw_line(p-Vector2(0.,r),dividing,DARK,maxf(1.,.11*r))
		if code==MOUSE_WHEEL:
			c.draw_line(p-Vector2(0.,.79*r),p-Vector2(0.,.09*r),DARK,.56*r,true)
			c.draw_line(p-Vector2(0.,.71*r),p-Vector2(0.,.18*r),UI.AQUA,.27*r,true)
		else:
			var side := 1. if code==MOUSE_RIGHT else -1.
			var key := p+Vector2(.375*side,-.41)*r
			c.draw_circle(key,.276*r,DARK,true,-1.,true)
			c.draw_circle(key,.161*r,UI.AQUA,true,-1.,true)
		return
	elif code==CROSS:
		c.draw_circle(p,r,DARK,true,-1.,true)
		c.draw_arc(p,r*.94,0.,TAU,32,EDGE,maxf(1.,h*.058),true)
		for dim in [Vector2(1.31,.45),Vector2(.45,1.31)]:
			c.draw_rect(Rect2(p-.5*dim*r,dim*r),UI.WHITE)
		return
	else:
		var stick:=p
		if code in DIRECTIONS or code in SINGLE:
			stick.x-=r*.94
			var axis:=Vector2.RIGHT if code in [DIRECTION_X,RIGHT_X] else Vector2.DOWN
			var single:=code in SINGLE
			if single: axis=SINGLE[code].normalized()
			var middle:=p+Vector2(r*1.04,0.)
			var tip:=axis*r*.525
			var ink_line:=DARK if single else UI.WHITE
			if single: c.draw_circle(middle,r*.89,UI.WHITE,true,-1.,true)
			c.draw_line(middle-tip,middle+tip,ink_line,maxf(1.4,h*.084),true)
			for s in [-1.,1.]:
				if single:
					if s<0.: continue
					var peak:Vector2=middle+tip*s*.69
					var width:=r*.348
					var normal:=axis.orthogonal()
					c.draw_colored_polygon(PackedVector2Array([peak+axis*s*width,peak+(-axis*s+normal)*width,peak+(-axis*s-normal)*width]),ink_line)
				else: arrow(c,middle+tip*s,axis*s,r*.299)
		var click := code in [JOY_BUTTON_RIGHT_STICK,JOY_BUTTON_LEFT_STICK]
		c.draw_circle(stick,r*1.04,DARK,true,-1.,true)
		c.draw_arc(stick,r*.915,0.,TAU,36,EDGE,maxf(1.31,h*.073),true)
		c.draw_circle(stick,r*.726,TOP if not click else UI.WHITE,true,-1.,true)
		if not click: letter="RS" if code in [RIGHT_X,RIGHT_Y,RIGHT] else "LS"
		ink = UI.WHITE if not click else DARK
		p=stick
		px = roundi(h*.488)
	UI.type(c,p+Vector2(0.,px*.354),letter,px,ink,false,.5)

static func span(code: Variant,h: float) -> float:
	if code is int:
		if code in DIRECTIONS or code in SINGLE: return 1.94*h
		if code in [JOY_BUTTON_LEFT_SHOULDER,JOY_BUTTON_RIGHT_SHOULDER]: return 1.42*h
		if code in [Controls.LT,Controls.RT]: return 1.1*h
		return h
	if code is StringName:
		return UI.face().get_string_size(Lang.text(str(code)),HORIZONTAL_ALIGNMENT_LEFT,-1,roundi(h*.54)).x
	var text := UI.face().get_string_size(Lang.text(str(code)),HORIZONTAL_ALIGNMENT_LEFT,-1,roundi(h*.625)).x
	return maxf(h,text+h*.564)


static func width(tokens: Array,h: float) -> float:
	var result := maxf(0.,tokens.size()-1)*h*.19
	for token in tokens: result+=span(token,h)
	return result


static func strip(c: CanvasItem,center: Vector2,tokens: Array,h: float,align := 0.,limit := 0.) -> float:
	# Integer entries draw a gamepad symbol, strings draw keyboard keys,
	# and StringNames are joining words. Never reset a caller's transform.
	var total:=width(tokens,h)
	if limit>0. and total>limit:
		h=floorf(h*limit/total)
		total=width(tokens,h)
	var x:=center.x-total*align
	for token in tokens:
		var w:=span(token,h)
		var p:=Vector2(x+w*.5,center.y).round()
		if token is int: symbol(c,p,token,h)
		elif token is StringName:
			UI.type(c,p+Vector2(0.,h*.183),str(token),roundi(h*.54),UI.MUTED,false,.5)
		else:
			cap(c,p,w,h,true)
			UI.type(c,p+Vector2(0.,h*.172),str(token),roundi(h*.625),DARK,false,.5)
		x+=w+h*.19
	return total


static func legend(c: CanvasItem,right: Vector2,parts: Array,available: float,h:=26.) -> void:
	var scale:=1.
	for pass_id in 2:
		var height:=h*scale
		var px:=roundi(height*.631)
		var x:=right.x
		for i in range(parts.size()-1,-1,-1):
			var part:Array = parts[i]
			var title:String = Lang.text(part[1])
			if pass_id: UI.type(c,Vector2(x,right.y+px*.35),title,px,UI.WHITE,false,1.)
			x-=UI.face().get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x+height*.39
			if pass_id: strip(c,Vector2(x,right.y),part[0],height,1.)
			x-=width(part[0],height)+height*1.04
		var used:=right.x-x-height*1.04
		if used>available: scale=maxf(.58,available/used)
