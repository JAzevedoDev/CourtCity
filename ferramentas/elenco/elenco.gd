@tool
extends Node3D
## Mostra todos os bonecos de elenco/, lado a lado. Setas: trocar a expressão de todos.
## Serve para ver um personagem novo assim que o JSON existir.

const POR_LINHA := 7

var _bonecos: Array[Personagem] = []
var _expressao := -1


func _ready() -> void:
	var ids: Array[String] = []
	for f in DirAccess.get_files_at(Serie.pasta("elenco")):
		if f.ends_with(".json"):
			ids.append(f.get_basename())
	for i in ids.size():
		var p := Personagem.new()
		p.id = ids[i]
		p.position = Vector3((i % POR_LINHA - (POR_LINHA - 1) * 0.5) * 4.6, -(i / POR_LINHA) * 8.0, 0)
		add_child(p)
		_bonecos.append(p)
	var fundo := MeshInstance3D.new()
	var malha := QuadMesh.new()
	malha.size = Vector2(80, 40)
	fundo.mesh = malha
	fundo.material_override = Recorte.material()
	Recorte.pintar(fundo, Color("#9dafa2"))
	fundo.position = Vector3(0, 0, -0.6)
	add_child(fundo)


func _unhandled_key_input(ev: InputEvent) -> void:
	if not ev.is_pressed():
		return
	var passo := int(ev.keycode == KEY_RIGHT) - int(ev.keycode == KEY_LEFT)
	if passo == 0:
		return
	var nomes := Cara.expressoes().keys()
	_expressao = posmod(_expressao + passo, nomes.size())
	for p in _bonecos:
		p.mostrar(nomes[_expressao])
