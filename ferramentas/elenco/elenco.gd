@tool
extends Node3D
## Mostra bonecos lado a lado. Em cima escolhe-se quais: os do episódio do menu ou os de cada
## pasta "elenco" do projecto. Setas: trocar a expressão de todos. Esc: voltar ao menu.

const POR_LINHA := 7
const DO_EPISODIO := "Os deste episódio"

var _bonecos: Array[Personagem] = []
var _expressao := -1
var _quais := OptionButton.new()


func _ready() -> void:
	var fundo := MeshInstance3D.new()
	var malha := QuadMesh.new()
	malha.size = Vector2(80, 60)
	fundo.mesh = malha
	fundo.material_override = Recorte.material()
	Recorte.pintar(fundo, Color("#9dafa2"))
	fundo.position = Vector3(0, 0, -0.6)
	add_child(fundo)
	if Engine.is_editor_hint():
		if not _pastas(Serie.CONTEUDO).is_empty():
			_mostrar(_pastas(Serie.CONTEUDO)[0])
		return
	_por_botoes()
	if _quais.item_count > 0:
		_mostrar(_quais.get_item_text(_quais.selected))


func _por_botoes() -> void:
	var camada := CanvasLayer.new()
	add_child(camada)
	var linha := HBoxContainer.new()
	linha.position = Vector2(16, 16)
	camada.add_child(linha)
	var menu := Menu.botao_de_voltar()
	if menu:
		linha.add_child(menu)
		menu.pressed.connect(func() -> void: Menu.voltar(get_tree()))
	if Serie.escolhido != "" and not Recorte.ler_json(Serie.escolhido.path_join("guiao.json")).get("elenco", {}).is_empty():
		_quais.add_item(DO_EPISODIO)
	for p in _pastas("res://"):
		_quais.add_item(p)
	_quais.focus_mode = Control.FOCUS_NONE
	_quais.item_selected.connect(func(i: int) -> void: _mostrar(_quais.get_item_text(i)))
	linha.add_child(_quais)


## As pastas que têm um "elenco" com bonecos.
static func _pastas(onde: String) -> PackedStringArray:
	var saida := PackedStringArray()
	for d in DirAccess.get_directories_at(onde):
		var p := onde.path_join(d)
		if d == "elenco" and Array(DirAccess.get_files_at(p)).any(func(f: String) -> bool: return f.ends_with(".json")):
			saida.append(p)
		elif not d.begins_with("."):
			saida.append_array(_pastas(p))
	return saida


func _mostrar(quais: String) -> void:
	for p in _bonecos:
		p.queue_free()
	_bonecos.clear()
	# Os adereços que trazem nas mãos estão na série a que pertencem.
	Serie.usar(Serie.escolhido if quais == DO_EPISODIO else quais)
	var guiao := Recorte.ler_json(Serie.escolhido.path_join("guiao.json")) if quais == DO_EPISODIO else {}
	if guiao.is_empty():
		var bonecos := {}
		for f in DirAccess.get_files_at(quais):
			if f.ends_with(".json"):
				bonecos[f.get_basename()] = Recorte.ler_json(quais.path_join(f))
		guiao = {"elenco": bonecos}
	Serie.embutir(guiao)
	var ids: Array = guiao.elenco.keys()
	var linhas := ceili(ids.size() / float(POR_LINHA))
	var por_linha := mini(ids.size(), POR_LINHA)
	for i in ids.size():
		var p := Personagem.new()
		p.id = ids[i]
		p.position = Vector3((i % POR_LINHA - (por_linha - 1) * 0.5) * 4.6, (linhas - 1) * 4.0 - (i / POR_LINHA) * 8.0 - 3.0, 0)
		add_child(p)
		_bonecos.append(p)
	# Recua até caberem todas as linhas.
	$Camara.position = Vector3(0, 0, maxf(32.0, (linhas * 8.0 + 2.0) / 0.63))


func _unhandled_key_input(ev: InputEvent) -> void:
	if not ev.is_pressed():
		return
	if ev.keycode == KEY_ESCAPE and Menu.aberto:
		Menu.voltar(get_tree())
		return
	var passo := int(ev.keycode == KEY_RIGHT) - int(ev.keycode == KEY_LEFT)
	if passo == 0:
		return
	var nomes := Cara.expressoes().keys()
	_expressao = posmod(_expressao + passo, nomes.size())
	for p in _bonecos:
		p.mostrar(nomes[_expressao])
