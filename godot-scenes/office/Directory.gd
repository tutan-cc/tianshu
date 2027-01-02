extends Control
# The map is an orthographic section of the actual scene, at the same scale on both axes.
const plan=preload("res://Plan.png")
const paper=Color("#f8f5ed")
const muted=Color("#b6c0b6")
const jade=Color("#153930")
const gold=Color("#e2bb82")
const ink=Color("#132b26")
const origin=Vector2(398.,32.)
const area=Vector2(837.45,656.)
var here=Vector2.ZERO
var forward=Vector2.ZERO
var font:Font
func _ready():
 font=get_theme_default_font()
 mouse_filter=Control.MOUSE_FILTER_IGNORE
 set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
func place(x,z):
 return origin+area*.5+(Vector2(x,z)-Vector2(9.69,7.48))*area.x/21.68
func locate(camera):
 here=place(camera.position.x,camera.position.z)
 var f=-camera.global_basis.z
 forward=Vector2(f.x,f.z).normalized()
 queue_redraw()
func card(r,c,radius):
 var style=StyleBoxFlat.new()
 style.bg_color=c
 style.set_corner_radius_all(radius)
 draw_style_box(style,r)
func txt(x,y,t,px=16,c=paper):
 draw_string(font,Vector2(x,y),t,HORIZONTAL_ALIGNMENT_LEFT,-1,px,c)
func tag(x,z,t):
 var p=place(x,z)
 var w=font.get_string_size(t,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x+21.
 card(Rect2(p-Vector2(w*.5,15),Vector2(w,30)),Color(.073,.151,.129,.91),4)
 txt(p.x-w*.5+10.5,p.y+5.1,t,15)
func _draw():
 draw_set_transform(Vector2.ZERO,0.,size/Vector2(1280.,720.))
 draw_rect(Rect2(Vector2.ZERO,Vector2(1280.,720.)),Color(0.013,.027,.021,.73))
 draw_rect(Rect2(44,32,355,656),ink)
 draw_texture_rect(plan,Rect2(origin,area),false)
 txt(79,87,"图坦科技",22,gold)
 txt(79,153,"访客导览",34)
 draw_line(Vector2(80,182),Vector2(360,182),Color(.76,.77,.677,.29),1.)
 var desc=[["前台","从等候区右侧进入办公区"],["员工办公区","在窗边工位前左转，沿主通道走"],["会议室","开会请直行，去董事长办公室请左转"],["董事长办公室","沿短廊走，办公室在右手边"]]
 for k in 4:
  var y=229+k*85
  txt(79,y,"0"+str(k+1),17,gold)
  txt(119,y,desc[k][0],20)
  txt(119,y+29,desc[k][1],14,muted)
 draw_line(Vector2(80,541),Vector2(360,541),Color(.76,.77,.677,.29),1.)
 draw_circle(Vector2(87,595),6,Color("#3297ef"),true,-1,true)
 txt(106,600,"当前位置",14)
 draw_line(Vector2(218,595),Vector2(246,595),gold,4.,true)
 txt(258,600,"参观路线",14)
 txt(79,653,"M  /  Esc     返回漫游",15,gold)
 var path=PackedVector2Array([place(16.159,11.347),place(14.144,11.347)])
 for j in range(13):
  var t=PI*.5*j/12.
  path.append(place(14.144-.623*sin(t),10.724+.623*cos(t)))
 path.append(place(13.521,6.584))
 for j in range(1,18):
  var t=PI*.5*j/17.
  path.append(place(11.971+1.55*cos(t),6.584-1.55*sin(t)))
 path.append(place(9.134,5.034))
 for j in range(1,13):
  var t=PI*.5*j/12.
  path.append(place(9.134-.79*sin(t),5.824-.79*cos(t)))
 path.append(place(8.344,9.054))
 for j in range(1,13):
  var t=PI*.5*j/12.
  path.append(place(7.514+.83*cos(t),9.054+.83*sin(t)))
 path.append(place(5.17,9.884))
 draw_dashed_line(place(8.9,5.034),place(5.63,5.034),jade,3.,8.)
 draw_polyline(path,ink,8.,true)
 draw_polyline(path,gold,4.,true)
 for q in [[14.354,11.347,0.],[13.521,8.348,PI*.5],[10.673,5.034,0.],[8.344,7.588,-PI*.5],[6.765,9.884,0.]]:
  var center=place(q[0],q[1])
  var tri=PackedVector2Array()
  for v in [Vector2(-9,0),Vector2(6,-7),Vector2(6,7)]:tri.append(center+v.rotated(q[2]))
  draw_colored_polygon(tri,ink)
 draw_circle(path[-1],8,ink,true,-1,true)
 draw_circle(path[-1],4,gold,true,-1,true)
 tag(3.415,13.74,"董事长办公室")
 tag(13.475,1.06,"员工办公区")
 tag(3.45,2.15,"会议室")
 tag(11.14,11.434,"前台")
 tag(13.283,14.008,"水吧")
 tag(10.878,7.163,"等候区")
 draw_circle(here,11.5,paper,true,-1,true)
 draw_circle(here,9.2,Color("#2379c7"),true,-1,true)
 draw_colored_polygon(PackedVector2Array([here+forward*20.,here+forward*7.+forward.orthogonal()*6.,here+forward*7.-forward.orthogonal()*6.]),Color("#2379c7"))
 draw_circle(here,3.2,paper,true,-1,true)
