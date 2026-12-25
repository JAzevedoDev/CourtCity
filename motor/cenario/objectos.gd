class_name Objectos
extends Node3D
## As coisas que andam de mão em mão, voam ou estão caídas no chão.
## Quem as pede é o guião: "segura", "da", "atira", "agarra" e "larga", em "actores".

## Alguém levou com uma coisa, ou apanhou-a.
signal chegou(depois: Dictionary)

const PASSO := 1.0 / 12.0
## O chão, em metros, e a gravidade a olho.
const GRAVIDADE := 16.0
## As coisas passam à frente dos bonecos.
const FRENTE := 0.45

var _soltos: Array[Dictionary] = []
var _relogio := 0.0


func _process(delta: float) -> void:
	_relogio += delta
	while _relogio >= PASSO:
		_relogio -= PASSO
		for o in _soltos.duplicate():
			_mexer(o)


## Dá o que tem na mão a outro. Os braços encontram-se a meio.
func dar(de: Personagem, a: Personagem, nome := "") -> void:
	var lado := de.mao_com(nome)
	if lado == "":
		push_error("%s não tem %s para dar" % [de.id, nome if nome != "" else "nada"])
		return
	var outro := a.mao_livre(de.global_position)
	if outro == "":
		push_error("%s tem as duas mãos ocupadas" % a.id)
		return
	var meio := (de.sitio_da_mao(lado) + a.sitio_da_mao(outro)) * 0.5
	meio.y = maxf(de.sitio_da_mao(lado).y, a.sitio_da_mao(outro).y) + 0.1
	de.estender(lado, meio)
	await _esperar(0.25)
	a.estender(outro, meio)
	await _esperar(0.4)
	var coisa := de.na_mao(lado)
	if coisa.nome == "":
		return
	de.segurar(lado, "")
	a.segurar(outro, coisa.nome, coisa.tamanho)
	a.impulso(0.03)
	await _esperar(0.2)
	de.recolher(lado)
	await _esperar(0.15)
	a.recolher(outro)


## Atira o que tem na mão: a alguém ("a") ou para um sítio ("em", em pontos do cenário).
## Quem leva com ela assusta-se e ela cai; com "apanha", fica-lhe na mão.
func atirar(de: Personagem, d: Dictionary, alvo: Personagem, sitio: Vector3) -> void:
	var lado := de.mao_com(d.get("coisa", ""))
	if lado == "":
		push_error("%s não tem nada para atirar" % de.id)
		return
	# Puxa o braço atrás, encolhe-se e só depois atira.
	de.por_mao(lado, Vector2(46, 96))
	de.impulso(-0.06)
	await _esperar(0.34)
	var coisa := de.na_mao(lado)
	var no := de.largar(lado)
	if no == null:
		return
	add_child(no)
	no.global_position = de.sitio_da_mao(lado) + Vector3(0, 0, FRENTE)
	var ate := sitio
	if alvo:
		ate = alvo.cabeca.global_position + Vector3(0, 0, FRENTE)
	de.estender(lado, ate)
	de.impulso(0.06)
	var dura := maxf(float(d.get("dura", 0.5)), PASSO)
	var o := {"no": no, "nome": coisa.nome, "tamanho": coisa.tamanho, "tempo": 0.0, "dura": dura, "de": no.global_position, "ate": ate,
		"arco": float(d.get("arco", 60)) * Recorte.ESCALA, "gira": deg_to_rad(float(d.get("gira", 420))) * -signf(ate.x - no.global_position.x),
		"alvo": alvo, "apanha": d.get("apanha", false), "depois": d.get("ao_chegar", {}), "chao": de.global_position.y, "voa": true}
	if alvo:
		o.chao = alvo.global_position.y
		if o.apanha:
			o.mao = alvo.mao_livre(no.global_position)
			if o.mao == "":
				o.apanha = false
			else:
				alvo.estender(o.mao, ate)
	_soltos.append(o)
	await _esperar(0.3)
	de.recolher(lado)


## Deixa cair o que tem na mão.
func deixar_cair(p: Personagem, nome := "") -> void:
	var lado := p.mao_com(nome)
	if lado == "":
		return
	var em := p.sitio_da_mao(lado) + Vector3(0, 0, FRENTE)
	var coisa := p.na_mao(lado)
	var no := p.largar(lado)
	add_child(no)
	no.global_position = em
	_soltos.append({"no": no, "nome": coisa.nome, "tamanho": coisa.tamanho, "voa": false, "vel": Vector2.ZERO, "roda": 0.0, "chao": p.global_position.y})


## Baixa-se e apanha uma coisa que esteja caída. Tem de lhe chegar perto antes.
func agarrar(p: Personagem, nome: String) -> void:
	var o := _caido(nome, p)
	if o.is_empty():
		push_error("Não há nenhum %s caído para %s apanhar" % [nome, p.id])
		return
	var lado := p.mao_livre(o.no.global_position)
	if lado == "":
		push_error("%s tem as duas mãos ocupadas" % p.id)
		return
	p.estender(lado, o.no.global_position)
	p.baixar(true)
	await _esperar(0.42)
	_apagar(o)
	p.segurar(lado, o.nome, o.tamanho)
	p.baixar(false)
	await _esperar(0.12)
	p.recolher(lado)


## O mesmo, sem se ver. Serve para começar a meio do guião.
func ja(p: Personagem, d: Dictionary, actores: Dictionary) -> void:
	for verbo: String in ["da", "atira"]:
		if not d.has(verbo):
			continue
		var pedido: Dictionary = d[verbo] if d[verbo] is Dictionary else {"a": d[verbo]}
		var lado := p.mao_com(pedido.get("coisa", ""))
		if lado == "":
			continue
		var coisa := p.na_mao(lado)
		var alvo: Personagem = actores.get(pedido.get("a", ""))
		if verbo == "da" or pedido.get("apanha", false):
			p.segurar(lado, "")
			alvo.segurar(alvo.mao_livre(p.global_position), coisa.nome, coisa.tamanho)
		else:
			_cair_ja(p, alvo if alvo else p, coisa.nome)
	if d.has("larga"):
		_cair_ja(p, p, d.larga if d.larga is String else "")
	if d.has("agarra"):
		var o := _caido(d.agarra, p)
		if not o.is_empty():
			_apagar(o)
			p.segurar(p.mao_livre(p.global_position), o.nome, o.tamanho)


func _cair_ja(p: Personagem, onde: Personagem, nome: String) -> void:
	deixar_cair(p, nome)
	if not _soltos.is_empty():
		var o: Dictionary = _soltos[-1]
		o.no.global_position = Vector3(onde.global_position.x + 0.9, onde.global_position.y + _meia_altura(o), onde.global_position.z + FRENTE)
		o.parado = true


func _mexer(o: Dictionary) -> void:
	var no: Node3D = o.no
	if o.get("parado", false):
		return
	if o.voa:
		o.tempo += PASSO
		var t := minf(o.tempo / o.dura, 1.0)
		no.global_position = o.de.lerp(o.ate, t) + Vector3(0, 4.0 * t * (1.0 - t) * o.arco, 0)
		no.rotation.z += o.gira * PASSO
		if t >= 1.0:
			_acertar(o)
		return
	o.vel.y -= GRAVIDADE * PASSO
	no.global_position += Vector3(o.vel.x, o.vel.y, 0) * PASSO
	no.rotation.z += o.roda * PASSO
	var chao: float = o.chao + _meia_altura(o)
	if no.global_position.y <= chao:
		no.global_position.y = chao
		if absf(o.vel.y) < 2.2:
			o.parado = true
		o.vel = Vector2(o.vel.x * 0.55, -o.vel.y * 0.38)
		o.roda *= 0.5


func _acertar(o: Dictionary) -> void:
	o.voa = false
	var para := signf(o.ate.x - o.de.x)
	if o.alvo and o.apanha:
		_apagar(o)
		o.alvo.segurar(o.mao, o.nome, o.tamanho)
		o.alvo.impulso(-0.04)
		o.alvo.recolher(o.mao)
	else:
		if o.alvo:
			o.alvo.levar_pancada(para)
			o.vel = Vector2(-para * 1.6, 2.4)
		else:
			o.vel = Vector2(para * 1.0, 0.0)
		o.roda = -para * 5.0
	if not o.depois.is_empty():
		chegou.emit(o.depois)


func _meia_altura(o: Dictionary) -> float:
	var meia := 0.0
	for f in o.no.find_children("*", "MeshInstance3D", true, false):
		var caixa: AABB = f.mesh.get_aabb()
		meia = maxf(meia, minf(caixa.size.x, caixa.size.y) * 0.5)
	return meia * o.no.scale.y


func _caido(nome: String, perto: Node3D) -> Dictionary:
	var melhor := {}
	for o in _soltos:
		if o.nome == nome and not o.voa and (melhor.is_empty() or o.no.global_position.distance_to(perto.global_position) < melhor.no.global_position.distance_to(perto.global_position)):
			melhor = o
	return melhor


func _apagar(o: Dictionary) -> void:
	_soltos.erase(o)
	o.no.queue_free()


func _esperar(s: float) -> void:
	await get_tree().create_timer(s, false).timeout
