class_name O4Lair
extends RefCounted
## Ищет, где чудовищу ждать игрока: возле его дороги к заданию, но вне поля зрения, лучше за углом.
## Прошлые места запоминаются, поэтому даже после смерти чудовища стоят уже не там.

static var used := {} ## имя чудовища -> последние места
const REMEMBER := 5

## how: box — где можно стоять, least и most — расстояние до игрока, wide — как далеко от дороги,
## open — дальше этого темно и место не видно, other — запасное место.
static func find(id: String, player: O4Player, goal: Vector3, how := {}) -> Vector3:
	var map := player.get_world_3d().navigation_map
	var box: AABB = how.get("box", AABB())
	var least: float = how.get("least", 10.0)
	var most: float = how.get("most", 28.0)
	var wide: float = how.get("wide", 7.0)
	var here := player.global_position
	var marks := _marks(NavigationServer3D.map_get_path(map, here, goal, true), 3.0, most + 14.0)
	var near := PackedVector3Array()
	for mark in marks:
		if not box.has_volume() or box.grow(wide * 0.5).has_point(mark):
			near.append(mark)
	var past: Array = used.get(id, [])
	var best := Vector3.INF
	var best_score := INF
	var open: float = how.get("open", 45.0)
	for i in 48:
		if i == 32: # всё на виду: согласны и на темноту вдалеке
			if best != Vector3.INF:
				break
			open *= 0.55
		var from: Vector3
		if near.is_empty() or (i % 4 == 3 and box.has_volume()): # иногда — любое место внутри границ
			from = box.position + box.size * Vector3(randf(), 0.5, randf()) if box.has_volume() else here + Vector3(randf_range(-most, most), 0, randf_range(-most, most))
			from.y = here.y if absf(here.y - from.y) < 4.5 and (not box.has_volume() or box.has_point(Vector3(from.x, here.y, from.z))) else from.y
		else:
			from = near[randi() % near.size()] + Vector3(randf_range(-wide, wide), 0, randf_range(-wide, wide))
		var spot := NavigationServer3D.map_get_closest_point(map, from)
		if box.has_volume() and not box.has_point(spot + Vector3.UP * 0.1):
			continue
		var far := Vector2(spot.x - here.x, spot.z - here.z).length()
		if far < least or far > most or absf(spot.y - from.y) > 2.4:
			continue
		if seen(player, spot, open):
			continue
		var score := randf() * 3.0
		for old: Vector3 in past: # подальше от прошлых мест
			score += 5.0 * maxf(0.0, 1.0 - old.distance_to(spot) / 9.0)
		for k in 5: # чем с меньшего числа точек дороги его видно издали, тем неожиданнее
			if near.is_empty():
				break
			var mark := near[mini(near.size() - 1, k * near.size() / 5)]
			var gap := mark.distance_to(spot)
			if gap > 7.0 and gap < 30.0 and clear(player, mark + Vector3.UP * 1.6, spot + Vector3.UP * 1.5):
				score += 1.0
		if score >= best_score:
			continue
		var way := NavigationServer3D.map_get_path(map, spot, here, true)
		if way.size() < 2 or way[way.size() - 1].distance_to(here) > 2.0 or length(way) > most * 2.6 + 12.0:
			continue
		best = spot
		best_score = score
	if best == Vector3.INF:
		best = how.get("other", Vector3.INF)
	if best != Vector3.INF:
		used[id] = (past + [best]).slice(-REMEMBER)
	return best

## Видит ли игрок это место прямо сейчас. open — дальше этого в темноте фигуру не разобрать.
static func seen(player: O4Player, spot: Vector3, open: float) -> bool:
	var eye := player.camera.global_position
	var to := spot + Vector3.UP * 1.5 - eye
	if to.length() > open or ((-player.camera.global_basis.z).dot(to.normalized()) < 0.35 and to.length() > 7.0): # далеко в темноте или за спиной
		return false
	return clear(player, eye, spot + Vector3.UP * 1.5) or clear(player, eye, spot + Vector3.UP * 0.7)

static func clear(player: O4Player, from: Vector3, to: Vector3) -> bool:
	return player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1, [player.get_rid()])).is_empty()

static func length(way: PackedVector3Array) -> float:
	var sum := 0.0
	for i in range(1, way.size()):
		sum += way[i].distance_to(way[i - 1])
	return sum

## Отметки на дороге через равные отрезки.
static func _marks(way: PackedVector3Array, step: float, limit: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	var left := step
	var total := 0.0
	for i in range(1, way.size()):
		var a := way[i - 1]
		var gap := a.distance_to(way[i])
		while gap >= left and gap > 0.001:
			a = a.move_toward(way[i], left)
			out.append(a)
			gap -= left
			total += left
			left = step
			if total > limit:
				return out
		left -= gap
	if way.size() > 0:
		out.append(way[way.size() - 1])
	return out
