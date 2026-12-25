@tool
class_name Pernas
extends Node3D
## O andar de um boneco. As duas pernas alternam, dobram no joelho, e o pé que está no chão
## fica no mesmo sítio enquanto o corpo passa por cima dele. O passo sai da distância andada.
##
## O estilo de cada um vem de "andar", no JSON do boneco:
## passada (tamanho do passo), pe (altura a que o levanta), salto (quanto sobe e desce o corpo),
## ginga (graus para os lados), inclina (graus para a frente), bracos (graus de balanço),
## rodar (graus que se vira para onde vai).

const NORMAL := {"passada": 1.0, "pe": 20.0, "salto": 9.0, "ginga": 3.0, "inclina": 4.0, "bracos": 34.0, "rodar": 28.0}
## Parte do ciclo em que cada pé está no chão.
const APOIO := 0.56

## Para o resto do corpo acompanhar.
var altura := 0.0
var ginga := 0.0
var balanco := 0.0
## De 0 (parado) a 1 (a andar).
var marcha := 0.0
var sentido := 1.0
var estilo := NORMAL
## De lado: 1 ou -1. As pernas ficam uma atrás da outra e os pés apontam para lá.
var perfil := 0:
	set(v):
		perfil = v
		if v:
			sentido = v
		if marcha <= 0.0:
			_parar()

var _pernas: Array[Dictionary] = []
var _fase := 0.0
var _passada := 60.0
var _inteiras: Node3D


func montar(pecas: Array, paleta: Dictionary, andar: Dictionary) -> void:
	estilo = NORMAL.merged(andar, true)
	var aos_pares := not pecas.is_empty() and pecas.all(func(d: Dictionary) -> bool: return d.get("vezes", []).size() == 2)
	if not aos_pares:
		# Uma peça só, como a perna de quem vai de bicicleta: balança inteira.
		_inteiras = Node3D.new()
		add_child(_inteiras)
		Recorte.montar(pecas, _inteiras, paleta)
		return
	for i in 2:
		_pernas.append(_perna(pecas, i, paleta))


func _perna(pecas: Array, i: int, paleta: Dictionary) -> Dictionary:
	var no := Node3D.new()
	# Uma perna fica um pouco atrás da outra, para se poderem cruzar.
	no.position.z = (-3.0 if i == 1 else 0.0) * Recorte.ESCALA
	add_child(no)
	var k := {"no": no, "coxa": null, "pe": Node3D.new()}
	var membro: Dictionary = {}
	var sapatos: Array = []
	for d: Dictionary in pecas:
		if d.has("ret") and membro.is_empty():
			membro = d
		else:
			sapatos.append(d)
	var sola := Vector2.ZERO
	if not sapatos.is_empty() and sapatos[0].has("elipse"):
		sola = Vector2(sapatos[0].elipse[0] + sapatos[0].vezes[i][0], sapatos[0].elipse[1])
	var tornozelo := Vector2(sola.x, maxf(sola.y, 14.0))
	if not membro.is_empty():
		var r: Array = membro.ret
		tornozelo.x = r[0] + membro.vezes[i][0]
		# A anca fica mais acima do que se vê, escondida pelo corpo, para o passo ser mais largo.
		var anca := float(r[1]) + float(r[3]) * 0.5 + 22.0
		var meia := (anca - tornozelo.y) * 0.5
		k.merge({"anca": anca, "meia": meia, "coxa": Node3D.new(), "canela": Node3D.new()}, true)
		no.add_child(k.coxa)
		k.coxa.add_child(k.canela)
		k.canela.position.y = -meia * Recorte.ESCALA
		var osso := {"linha": [[0, 0], [0, -meia]], "largura": r[2], "cor": membro.cor}
		Recorte.peca(osso, k.coxa, paleta, 0)
		Recorte.peca(osso, k.canela, paleta, 0.4)
	k.x = tornozelo.x
	k.y = tornozelo.y
	# Os sapatos medem-se a partir do tornozelo, para rodarem à volta dele.
	k.fora = sola.x - tornozelo.x
	no.add_child(k.pe)
	for j in sapatos.size():
		var s: Dictionary = sapatos[j].duplicate()
		var desvio: Array = s.vezes[i]
		s["vezes"] = [[float(desvio[0]) - sola.x, float(desvio[1]) - tornozelo.y]]
		Recorte.peca(s, k.pe, paleta, Recorte.PASSO * (j + 1))
	_por(k, Vector2(k.x, k.y), 0.0, 0.0, 0.0)
	return k


## Um passo da animação. "andado" é o que o boneco avançou desde o último, em pontos dele.
func animar(andado: float, a_andar: bool) -> void:
	marcha = move_toward(marcha, 1.0 if a_andar else 0.0, 0.34)
	if absf(andado) > 0.01:
		sentido = signf(andado)
	if _inteiras:
		_inteiras.rotation.z = deg_to_rad(5.0) * sin(_fase * TAU) * marcha
		_fase += absf(andado) / 160.0
		return
	if _pernas.is_empty() or marcha <= 0.0:
		_parar()
		return
	var perna := float(_pernas[0].get("meia", 45.0)) * 2.0
	# Quem vai depressa dá passos maiores, até onde as pernas deixam.
	_passada = lerpf(_passada, clampf(absf(andado) * 4.2, perna * 0.5, perna * 1.05) * float(estilo.passada), 0.5)
	_fase = fposmod(_fase + absf(andado) / (_passada / APOIO), 1.0)
	var descida := 0.0
	var postos: Array = []
	for i in 2:
		var f := fposmod(_fase + 0.5 * i, 1.0)
		var x := 0.0
		var y := 0.0
		var roda := 0.0
		if f < APOIO:
			var t := f / APOIO
			x = lerpf(0.5, -0.5, t) * _passada
			# Pousa o calcanhar e despega-o no fim.
			roda = lerpf(18.0, 0.0, minf(t * 5.0, 1.0)) - 26.0 * smoothstep(0.78, 1.0, t)
			descida = maxf(descida, perna - sqrt(maxf(perna * perna - x * x, 0.0)))
		else:
			var t := (f - APOIO) / (1.0 - APOIO)
			x = lerpf(-0.5, 0.5, smoothstep(0.0, 1.0, t)) * _passada
			y = sin(t * PI) * float(estilo.pe)
			roda = lerpf(-34.0, 18.0, smoothstep(0.1, 0.9, t))
		postos.append([Vector2(x * sentido, y), deg_to_rad(roda) * sentido])
	var onda := absf(sin((_fase - APOIO * 0.5) * TAU))
	altura = (-minf(descida, 14.0) + (1.0 - onda) * float(estilo.salto)) * marcha
	ginga = sin(_fase * TAU + 0.6) * marcha
	balanco = cos(_fase * TAU) * marcha
	for i in 2:
		var k := _pernas[i]
		var junta: float = _junta(k, marcha)
		var pe: Vector2 = postos[i][0] * marcha + Vector2(junta, k.y)
		_por(k, pe, postos[i][1] * marcha, junta, altura)


func _parar() -> void:
	altura = 0.0
	ginga = 0.0
	balanco = 0.0
	_fase = 0.0
	for k in _pernas:
		var x := _junta(k, 0.0)
		_por(k, Vector2(x, k.y), 0.0, x, 0.0)


func _junta(k: Dictionary, m: float) -> float:
	return k.x * (0.3 if perfil else lerpf(1.0, 0.45, m))


## Põe o pé num sítio e dobra a perna até lá, com o joelho para a frente.
func _por(k: Dictionary, pe: Vector2, roda: float, anca_x: float, sobe: float) -> void:
	k.pe.position = Vector3(pe.x + lerpf(k.fora, 9.0 * sentido, 1.0 if perfil else marcha), pe.y, 0) * Recorte.ESCALA
	k.pe.rotation.z = roda
	if k.coxa == null:
		return
	if anca_x == 0.0:
		anca_x = pe.x
	var anca := Vector2(anca_x, k.anca + sobe)
	k.coxa.position = Vector3(anca.x, anca.y, 0) * Recorte.ESCALA
	var v := pe - anca
	var d := clampf(v.length(), 1.0, k.meia * 2.0)
	var abre := acos(clampf(d / (2.0 * k.meia), 0.0, 1.0)) * sentido
	var base := v.angle() + PI * 0.5
	k.coxa.rotation.z = base + abre
	k.canela.rotation.z = -2.0 * abre
