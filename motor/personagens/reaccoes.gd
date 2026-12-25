class_name Reaccoes
extends RefCounted
## Faz os ouvintes reagirem sem isso vir escrito no guião: assustam-se com um grito,
## bufam numa fala comprida, desconfiam de quem mente. Os casos estão em reaccoes.json.
##
## O que o guião pede ganha sempre: quem tiver ordens nessa fala não reage sozinho.

## Expressões de quem fala que fazem os outros reagir.
const CASOS := {
	"zangado": "grito", "berros": "grito", "gozao": "graca", "contente": "graca",
	"triste": "triste", "mentir": "mentira"}
## A partir de quantos segundos uma fala começa a cansar.
const LONGA := 4.5

var ligadas := true

var _acaso := RandomNumberGenerator.new()
var _casos: Dictionary


func _init() -> void:
	_casos = Recorte.ler_json((Reaccoes as Script).resource_path.get_base_dir().path_join("reaccoes.json"))


## Chama-se quando começa uma fala. "ocupados" são os que têm ordens do guião.
func a_fala(cenario: Cenario, quem: Personagem, f: Dictionary, dura: float, ocupados: Array) -> void:
	if not ligadas or f.get("reaccoes", true) == false:
		return
	# A mesma fala dá sempre as mesmas reacções.
	_acaso.seed = hash([f.personagem, f.vozes])
	var caso: String = CASOS.get(quem.expressao if quem else "", "")
	if caso != "":
		_espalhar(caso, cenario, quem, ocupados, 0.15 if caso == "grito" else minf(dura * 0.5, 1.6))
	var em := LONGA * 0.7
	while em < dura - 1.0:
		_espalhar("longa", cenario, quem, ocupados, em)
		em += _acaso.randf_range(2.6, 4.0)


## Quem é interrompido não fica igual.
func interrompido(quem: Personagem) -> void:
	if ligadas and quem:
		_reagir(quem, "interrompido", null, 0.25)


func _espalhar(caso: String, cenario: Cenario, quem: Personagem, ocupados: Array, em: float) -> void:
	for id: String in cenario.actores:
		var p: Personagem = cenario.actores[id]
		if p == quem or not p.visible or id in ocupados:
			continue
		if _acaso.randf() < float(_casos[caso].quantos) * p.atencao():
			_reagir(p, caso, cenario, em + _acaso.randf_range(0.0, 0.35))


func _reagir(p: Personagem, caso: String, cenario: Cenario, em: float) -> void:
	var podem: Array = p.dados.get("reaccoes", {}).get(caso, _casos[caso].podem)
	if podem.is_empty():
		return
	var r: Dictionary = podem[_acaso.randi() % podem.size()]
	var antes := p.expressao
	await p.get_tree().create_timer(em, false).timeout
	# Entretanto pode ter mudado de cenário, começado a falar ou recebido uma ordem.
	if not is_instance_valid(p) or not p.is_inside_tree() or p.esta_a_falar() or p.expressao != antes:
		return
	if p.cara.expressao == "dormir" and not _casos[caso].get("acorda", false):
		return
	var dura := float(r.get("dura", 1.0))
	if r.has("expressao"):
		p.reagir(r.expressao, dura, float(r.get("mola", 0.0)))
	if r.has("acena"):
		p.acenar(r.acena)
	if r.has("olha"):
		p.espreitar(_vizinho(p, cenario) if r.olha == "vizinho" else null, dura)


static func _vizinho(p: Personagem, cenario: Cenario) -> Personagem:
	var perto: Personagem = null
	for o: Personagem in cenario.actores.values():
		if o != p and o.visible and (perto == null or o.global_position.distance_to(p.global_position) < perto.global_position.distance_to(p.global_position)):
			perto = o
	return perto
