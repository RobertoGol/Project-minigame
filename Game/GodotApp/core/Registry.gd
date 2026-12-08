extends RefCounted

## Кэш ссылок на часто опрашиваемые группы.
##
## `get_first_node_in_group()` в Godot каждый вызов обходит дерево сцены.
## В бою это десятки вызовов на кадр (игрок, напарник, HUD, строитель —
## ~40 вызовов/с на каждого врага). Здесь ссылки держатся в статике и
## инвалидируются по сигналу дерева node_added/node_removed — то есть
## обновление происходит только на реальных изменениях сцены.

static var _cache: Dictionary = {}
static var _connected: bool = false

static func _connect(tree: SceneTree) -> void:
	if _connected or tree == null:
		return
	_connected = true
	tree.node_added.connect(_on_tree_changed.bind(tree))
	tree.node_removed.connect(_on_tree_changed.bind(tree))

static func _on_tree_changed(node: Node, _tree: SceneTree = null) -> void:
	if node == null:
		return
	# Инвалидируем только затронутые группы, а не весь кэш.
	for group in _cache.keys():
		if node.is_in_group(String(group)) or node.has_method("interact"):
			_cache.erase(group)

static func node(tree: SceneTree, group: String) -> Node:
	if tree == null:
		return null
	_connect(tree)
	if _cache.has(group):
		var cached = _cache[group]
		if is_instance_valid(cached):
			return cached
		_cache.erase(group)
	var found := tree.get_first_node_in_group(group)
	_cache[group] = found
	return found

static func node3d(tree: SceneTree, group: String) -> Node3D:
	return node(tree, group) as Node3D

## Список врагов. Копия делается один раз на кадр запроса и не живёт долго:
## группы врагов меняются каждый выстрел, поэтому здесь кэш не нужен —
## но мы отдаём его через общий вызов, чтобы код был одинаковым.
static func enemies(tree: SceneTree) -> Array[Node]:
	var out: Array[Node] = []
	if tree == null:
		return out
	for node in tree.get_nodes_in_group("enemies"):
		if is_instance_valid(node):
			out.append(node)
	return out

static func invalidate(group: String = "") -> void:
	if group == "":
		_cache.clear()
	else:
		_cache.erase(group)
