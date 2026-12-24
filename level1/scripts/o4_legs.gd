class_name O4Legs
extends RefCounted
## Ноги чудовища: путь по сетке проходов, двери на пути и выход из тупика. Куда и зачем идти, решает O4Monster.

enum { GOING, CAME, DOOR, CUT, LOST } ## идёт, пришёл, упёрся в дверь, дальше заперто, не может выбраться

const LOOK := 1.3 ## на столько метров вперёд по пути проверяются двери
const WIDE := 1.7 ## ближе к дверному проёму он не останавливается, м

var who: Node3D
var path := PackedVector3Array()
var goal := Vector3.INF
var door: O4Door ## закрытая дверь, в которую он упёрся
var ghost := 0.0 ## столько секунд не уступает дорогу другим чудовищам
var stuck := 0 ## сколько раз подряд выбирался из тупика
var _leg := 0
var _wait := 0.0
var _clock := 0.0
var _cut := false
var _map: RID
var _doors: Array = []
var _gates: Array = []
var _shut := {} ## дверь -> до какой секунды считать её запертой
var _mark := Vector3.INF
var _mark_time := 0.0

func _init(owner: Node3D) -> void:
	who = owner
	_map = who.get_world_3d().navigation_map
	_doors = who.get_tree().get_nodes_in_group("o4_doors")
	_gates = who.get_tree().get_nodes_in_group("o4_gates")

func forget() -> void:
	path = PackedVector3Array()
	goal = Vector3.INF
	_leg = 0
	_cut = false
	stuck = 0
	_mark = Vector3.INF

## Один шаг к цели.
func go(to: Vector3, speed: float, delta: float) -> int:
	_clock += delta
	_wait -= delta
	ghost -= delta
	if path.is_empty() or (_wait <= 0.0 and goal.distance_to(to) > 0.5):
		_plan(to)
	var here := who.global_position
	_skip(here, speed * delta)
	if _leg >= path.size() and goal.distance_to(to) > 0.5: # цель успела уйти
		_plan(to)
		_skip(here, speed * delta)
	if _leg >= path.size():
		_mark = Vector3.INF
		return CUT if _cut else CAME
	door = _door_ahead()
	if door:
		_mark = Vector3.INF
		return DOOR
	var way := flat(path[_leg] - here)
	var dir := way.normalized()
	var now := speed
	if ghost <= 0.0:
		for other: Node3D in who.get_tree().get_nodes_in_group("hunters"): # не стоять друг в друге
			var gap := flat(here - other.global_position)
			if other == who or not other.visible or gap.length() > 0.95 or gap.length() < 0.01 or absf(other.global_position.y - here.y) > 1.5:
				continue
			var side := gap.normalized()
			if side.dot(dir) < -0.75: # тот прямо на пути: пропустить вперёд
				now *= 0.55
			else:
				dir = (dir + side * (1.0 - gap.length() / 0.95)).normalized()
	step(dir, minf(now * delta, way.length()), 0.05)
	return _watch(speed, delta)

## Сдвигает тело, не давая ему уйти за край сетки дальше loose метров.
func step(dir: Vector3, far: float, loose: float) -> void:
	var here := who.global_position
	var next := here + dir * far
	var near := _under(next)
	var off := flat(next - near)
	if off.length() > loose and absf(near.y - next.y) < 1.4:
		off = off.normalized() * loose
		next = Vector3(near.x + off.x, next.y, near.z + off.z)
	who.global_position = next

## Точка сетки под ногами или над ними. Ближайшая в пространстве не годится: на лестнице она лежит в стороне и тянет назад.
func _under(spot: Vector3) -> Vector3:
	return NavigationServer3D.map_get_closest_point_to_segment(_map, spot + Vector3.UP * 1.3, spot + Vector3.DOWN * 1.3)

func _skip(here: Vector3, far: float) -> void:
	while _leg < path.size() and flat(path[_leg] - here).length() < maxf(0.16, far):
		_leg += 1

func _plan(to: Vector3) -> void:
	_wait = 0.25
	var here := who.global_position
	var fresh := NavigationServer3D.map_get_path(_map, here, to, true)
	if _leg < path.size() and fresh.size() > 1 and not _cut: # два обхода равной длины дёргали бы его туда-сюда
		var was := flat(path[_leg] - here)
		var now := flat(fresh[1] - here)
		if was.length() > 0.3 and now.length() > 0.3 and was.normalized().dot(now.normalized()) < -0.2:
			var rest := PackedVector3Array([here])
			rest.append_array(path.slice(_leg))
			var tail := NavigationServer3D.map_get_path(_map, path[path.size() - 1], to, true)
			if O4Lair.length(rest) + O4Lair.length(tail) < O4Lair.length(fresh) + 2.5:
				rest.append_array(tail.slice(1))
				fresh = rest
	path = fresh
	goal = to
	_leg = 1 if path.size() > 1 else 0
	_cut = false
	for i in range(1, path.size()): # за дверью, которую он уже проверил, хода нет
		if _barred(path[i - 1], path[i]):
			path = path.slice(0, i)
			_cut = true
			_retreat(2.2)
			break

## Укорачивает путь с конца, чтобы не встать вплотную к запертой двери.
func _retreat(far: float) -> void:
	while path.size() > 1 and far > 0.0:
		var last := path[path.size() - 1]
		var gap := last.distance_to(path[path.size() - 2])
		if gap > far:
			path[path.size() - 1] = last.move_toward(path[path.size() - 2], far)
			return
		far -= gap
		path.remove_at(path.size() - 1)

func _barred(a: Vector3, b: Vector3) -> bool:
	for one: O4Door in _shut:
		if is_instance_valid(one) and one.locked and _shut[one] > _clock and absf(one.angle) < 25.0 and _crosses(one, one.width, a, b):
			return true
	for gate: O4Gate in _gates:
		if not gate.is_open and _crosses(gate, gate.width, a, b, gate.width * 0.5):
			return true
	return false

func _crosses(what: Node3D, wide: float, a: Vector3, b: Vector3, middle := 0.0) -> bool:
	var from := what.to_local(a)
	var to := what.to_local(b)
	if minf(absf(from.y), absf(to.y)) > 1.6 or from.z * to.z > 0.0:
		return false
	var cross := lerpf(from.x, to.x, absf(from.z) / maxf(absf(from.z) + absf(to.z), 0.001)) + middle
	return cross > -0.2 and cross < wide + 0.2

func _door_ahead() -> O4Door:
	var from := who.global_position
	var left := LOOK
	var i := _leg
	while i < path.size() and left > 0.0:
		var to := path[i]
		var gap := from.distance_to(to)
		if gap > left:
			to = from.move_toward(to, left)
		for one: O4Door in _doors:
			if absf(one.angle) > 62.0 or not _crosses(one, one.width, from, to):
				continue
			if absf(one.angle) < 25.0:
				return one
			if not one.locked: # приоткрытую просто толкает
				one.open(signf(one.angle), 0.3)
		left -= gap
		from = to
		i += 1
	return null

## Запертую дверь он больше не трогает и ищет другой путь.
func bar(one: O4Door, seconds := 30.0) -> void:
	_shut[one] = _clock + seconds
	door = null
	path = PackedVector3Array()

## Сторож: если за полсекунды почти не сдвинулся, выбирается сам.
func _watch(speed: float, delta: float) -> int:
	if _mark == Vector3.INF:
		_mark = who.global_position
		_mark_time = 0.0
	_mark_time += delta
	if _mark_time < 0.5:
		return GOING
	var gone := flat(who.global_position - _mark).length()
	_mark = who.global_position
	_mark_time = 0.0
	if gone > speed * 0.5 * 0.22:
		stuck = maxi(stuck - 1, 0)
		return GOING
	stuck += 1
	ghost = 1.5
	path = PackedVector3Array()
	var near := _under(who.global_position)
	if stuck >= 2: # обойти сбоку
		var turn := randf() * TAU
		near = NavigationServer3D.map_get_closest_point(_map, near + Vector3(sin(turn), 0, cos(turn)) * 0.8)
	if absf(near.y - who.global_position.y) < 1.4:
		who.global_position = Vector3(near.x, who.global_position.y, near.z)
	return LOST if stuck > 5 else GOING

## Можно ли здесь стоять: не в дверях и не на пороге.
func roomy(spot: Vector3, wide := WIDE) -> bool:
	for one: O4Door in _doors:
		if absf(one.global_position.y - spot.y) < 1.6 and flat(one.global_transform * Vector3(one.width * 0.5, 0, 0) - spot).length() < wide:
			return false
	return true

## Узкий проход без двери: дыра в заборе, калитка, щель между ящиками.
func tight(spot: Vector3) -> bool:
	for i in 4:
		var way := Vector3(sin(i * PI / 4.0), 0, cos(i * PI / 4.0)) * 0.62
		if flat(_under(spot + way) - spot - way).length() > 0.12 and flat(_under(spot - way) - spot + way).length() > 0.12:
			return true
	return false

## Место поблизости, где он не перегородит проход. ahead — куда лучше отойти.
func aside(from: Vector3, least: float, most: float, ahead := Vector3.ZERO) -> Vector3:
	var found: Array = []
	for i in 14:
		var turn := randf() * TAU
		var spot := NavigationServer3D.map_get_closest_point(_map, from + Vector3(sin(turn), 0, cos(turn)) * randf_range(least, most))
		if absf(spot.y - from.y) > 1.6 or not roomy(spot):
			continue
		var way := NavigationServer3D.map_get_path(_map, who.global_position, spot, true)
		if way.size() < 2 or O4Lair.length(way) > most * 3.0 + from.distance_to(who.global_position) * 1.5:
			continue
		var score := O4Lair.length(way) * 0.3 - flat(spot - from).normalized().dot(ahead) * 2.0 + randf()
		found.append([score, spot])
	found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for one: Array in found.slice(0, 4):
		if not tight(one[1]):
			return one[1]
	return Vector3.INF

static func flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)
