class_name VisionCone
extends Node2D
## Draws a bandit's view on the ground, clipped by walls. The inner band sees a
## crouching hero; the outer band only sees him standing. Purely a picture: the
## rays are cast every other frame (half the cones on each), and only when he has
## moved or turned since, and the cone is shown and on screen.
##
## After dark (Night) the whole cone lies under the night with the town, so its far
## band only shows where a light falls across it, which is where he'd see the
## stranger that far; and the band he sees into the dark by (his near band, less if
## he's standing in light) is drawn the stronger, so it still reads through the
## night (and still goes under the buildings, as a cone always has). As the dawn comes
## up that band widens out toward the whole cone, fading as it goes (Night.dark_band).

const RAYS := 18

var enemy: Enemy
var far := PackedVector2Array()
var near := PackedVector2Array()
var _frame := 0
var _cast := Vector4.INF   # x, y, facing angle and range of the last cast
var _drawn := -1           # the state whose colour it was drawn in
var _dr := 0.0             # after dark, how far the band he sees into it by reaches (Night.dark_band)


func _ready() -> void:
	_frame = get_index()   # stagger: odd and even cones take turns


func refresh() -> void:
	position = enemy.global_position
	_frame += 1
	if not is_visible_in_tree():
		return
	if far.size() > 0 and (_frame % 2 == 0 or not _on_screen()):
		return
	var night: Night = enemy.game.night
	var half := enemy.half_fov()
	var r := enemy.view_range()
	var base := enemy.facing.angle()
	var dr := night.dark_band(enemy.dark_reach(), r) if night else 0.0
	var moved := absf(dr - _dr) > 0.25
	var now := Vector4(position.x, position.y, base, r * half)
	if far.size() > 0 and absf(now.x - _cast.x) < 1.0 and absf(now.y - _cast.y) < 1.0 \
			and absf(angle_difference(now.z, _cast.z)) < 0.02 and now.w == _cast.w:
		if enemy.st != _drawn or moved:
			_dr = dr
			queue_redraw()   # (a new colour; or the dark band grown or shrunk: the dawn, a light)
		return   # standing still, looking the same way: the same cone
	_cast = now
	_dr = dr
	far.clear()
	near.clear()
	var mask := Iso.LAYER_WALL
	for i in RAYS + 1:
		var a := base - half + 2.0 * half * i / RAYS
		var d := Vector2.from_angle(a)
		var hit: Dictionary = enemy.game.ray(position, position + d * r, mask)
		var len := r
		if not hit.is_empty():
			len = max(2.0, position.distance_to(hit["position"]))
		far.append(d * len)
		near.append(d * min(len, Enemy.NEAR))
	queue_redraw()


func _on_screen() -> bool:
	var xf := get_global_transform_with_canvas()
	var reach := enemy.view_range() * xf.get_scale().x
	return get_viewport_rect().grow(reach).has_point(xf.origin)


func _draw() -> void:
	_drawn = enemy.st
	if not enemy.alive or far.size() < 2:
		return
	var base := _colour()
	var combat := enemy.st == Enemy.St.COMBAT
	var cf := Color(base, 0.04 if combat else 0.10)
	var cn := Color(base, 0.07 if combat else 0.18)
	# two fans, one call each (the triangles given outright: a cone squashed flat
	# against a wall would only trip up triangulating it)
	_fan(far, cf)
	_fan(near, cn)
	var night: Night = enemy.game.night
	var dk := night.dark_now() if night else 0.0
	if dk > 0.02:   # the band he sees into the dark by, bright enough to read through it, widening with the dawn
		var dark_rim := PackedVector2Array()
		for v in far:
			dark_rim.append(v.limit_length(_dr))
		_fan(dark_rim, Color(base, (0.3 if combat else 0.55) * dk))
		var rim := PackedVector2Array([Vector2.ZERO])
		rim.append_array(dark_rim)
		rim.append(Vector2.ZERO)
		draw_polyline(rim, Color(base, (0.5 if combat else 1.0) * dk), 1.0)
	var edge := Color(base, 0.15 if combat else 0.35)
	var line := PackedVector2Array([Vector2.ZERO])
	line.append_array(far)
	line.append(Vector2.ZERO)
	draw_polyline(line, edge, 1.0)


func _colour() -> Color:
	match enemy.st:
		Enemy.St.COMBAT:
			return Color(0.9, 0.15, 0.08)
		Enemy.St.INVESTIGATE, Enemy.St.SEARCH:
			return Color(1.0, 0.62, 0.15)
	return Color(1.0, 0.96, 0.78)


func _fan(rim: PackedVector2Array, c: Color) -> void:
	var pts := PackedVector2Array([Vector2.ZERO])
	pts.append_array(rim)
	var idx := PackedInt32Array()
	for i in range(1, pts.size() - 1):
		idx.append_array([0, i, i + 1])
	var cols := PackedColorArray()
	cols.resize(pts.size())
	cols.fill(c)
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), idx, pts, cols)
