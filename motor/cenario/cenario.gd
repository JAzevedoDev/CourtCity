@tool
class_name Cenario
extends Node3D
## Monta um cenário de cartolina a partir de um JSON: grupos de peças, actores e planos.
##
## As peças dos grupos desenham-se tal como se vêem no plano geral, seja qual for
## a profundidade ("z", em metros). O grupo é aumentado para compensar a perspectiva.

@export_file("*.json") var ficheiro := ""
@export_enum("pt", "en") var lingua := "pt":
	set(v):
		lingua = v
		if is_inside_tree():
			montar()

var actores := {}
var camara: CamaraCena


func _ready() -> void:
	RenderingServer.directional_shadow_atlas_set_size(8192, true)
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_HIGH)
	if not Engine.is_editor_hint():
		get_viewport().msaa_3d = Viewport.MSAA_4X
	montar()


func montar() -> void:
	for f in get_children():
		if f.has_meta("recorte"):
			remove_child(f)
			f.queue_free()
	actores.clear()
	var d := Recorte.ler_json(ficheiro)
	if d.is_empty():
		return
	var geral: Dictionary = d.planos.geral
	var dist := CamaraCena.distancia(float(geral.altura))
	var paleta: Dictionary = d.get("cores", {})
	var textos: Dictionary = d.get("textos", {}).get(lingua, {})
	for g: Dictionary in d.grupos:
		var no := _novo(Node3D.new(), str(g.nome))
		var s := (dist - float(g.z)) / dist
		no.scale = Vector3(s, s, 1)
		no.position = Vector3(float(geral.centro[0]) * Recorte.ESCALA * (1.0 - s), float(geral.centro[1]) * Recorte.ESCALA * (1.0 - s), g.z)
		var pecas: Array = g.get("pecas", [])
		if g.has("adereco"):
			var ad := Recorte.ler_json("res://aderecos/%s.json" % g.adereco)
			pecas = ad.frente
			paleta = paleta.merged(ad.get("cores", {}))
			textos = textos.merged(ad.get("textos", {}).get(lingua, {}))
		Recorte.montar(pecas.map(func(p: Dictionary) -> Dictionary: return _traduzir(p, textos)), no, paleta)
	_chao(Recorte.ler_cor(d.chao, paleta))
	for a: Dictionary in d.get("actores", []):
		var p := Personagem.new()
		p.id = a.id
		p.position = Vector3(a.em[0], a.em[1], a.em[2])
		p.scale = Vector3.ONE * float(a.get("escala", 1))
		if a.has("expressao"):
			p.expressao = a.expressao
		_novo(p, str(a.id).capitalize())
		actores[a.id] = p
	camara = CamaraCena.new()
	camara.planos = d.planos
	_novo(camara, "Camara")
	camara.cortar("geral")
	camara.current = not Engine.is_editor_hint()


func _traduzir(p: Dictionary, textos: Dictionary) -> Dictionary:
	if not p.has("texto"):
		return p
	var q := p.duplicate()
	q.texto = textos.get(p.texto, p.texto)
	return q


func _chao(cor: Color) -> void:
	var malha := BoxMesh.new()
	malha.size = Vector3(40, 0.05, 24)
	var no := MeshInstance3D.new()
	no.mesh = malha
	no.material_override = Recorte.material()
	Recorte.pintar(no, cor)
	no.position = Vector3(0, -0.025, 6)
	_novo(no, "Chao")


func _novo(no: Node3D, nome: String) -> Node3D:
	no.name = nome
	no.set_meta("recorte", true)
	add_child(no)
	return no
