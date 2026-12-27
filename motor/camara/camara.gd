@tool
class_name CamaraCena
extends Camera3D
## Câmara de frente, com planos por nome. Os planos vêm do JSON do cenário:
## {"centro": [x, y], "altura": pontos visíveis de alto a baixo}
## Opcionais: "seguir" (nome de um actor: a câmara anda com ele, e sobe se ele subir),
## "limites" ([x mínimo, x máximo] do centro, para não mostrar o fim do cenário), "sem" (actores
## que não entram neste plano), "angulo" (graus, roda à volta do centro; no máximo 15, senão os
## bonecos ficam um risco), "desfoque" (true desfoca o que está para trás, se o serie.json tiver "desfoque": true em "camara") e "mao" (quanto treme,
## como se alguém a segurasse: 1 é muito; sem isto, vale o "camara" do serie.json) e "ao_alto"
## ({"centro", "altura"} para um ecrã ao alto; sem isto, o cenário enquadra quem o plano mostra).

const ANGULO := 35.0

var planos: Dictionary
var plano := ""
var _centro := Vector2.ZERO
var _altura := 900.0
var _angulo := 0.0
var _desfoque := false
var _movimento: Tween
## Num ecrã ao alto é o cenário que diz onde a câmara está, e a aproximação faz-se por cima disso.
var _acompanha := false
var _zoom := 1.0
var _altura_dita := 900.0
var _pancada := Vector2.ZERO
var _mao := 0.0
var _tempo := 0.0


func _init() -> void:
	fov = ANGULO


## Corte seco.
func cortar(nome: String) -> void:
	if not _escolher(nome):
		return
	_angulo = _angulo_de(planos[nome])
	_por(Recorte.v2(planos[nome].centro), float(planos[nome].altura))


## Vai de um plano ao outro sem cortar.
func levar(nome: String, segundos: float) -> void:
	var de := [_centro, _altura, _angulo]
	if not _escolher(nome):
		return
	var p: Dictionary = planos[nome]
	_movimento = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_movimento.tween_method(func(t: float) -> void:
		_angulo = lerpf(de[2], _angulo_de(p), t)
		_por((de[0] as Vector2).lerp(Recorte.v2(p.centro), t), lerpf(de[1], float(p.altura), t)), 0.0, 1.0, maxf(segundos, 0.01))


func _escolher(nome: String) -> bool:
	if not planos.has(nome):
		push_error("Plano desconhecido: %s" % nome)
		return false
	if _movimento:
		_movimento.kill()
	plano = nome
	_acompanha = false
	_zoom = 1.0
	_desfoque = planos[nome].get("desfoque", false) and Serie.dado("camara", {}).get("desfoque", false)
	_mao = float(planos[nome].get("mao", Serie.dado("camara", {}).get("mao", 0.0)))
	return true


static func _angulo_de(p: Dictionary) -> float:
	return deg_to_rad(clampf(float(p.get("angulo", 0)), -15.0, 15.0))


## Aproximação lenta, para as falas tensas. 0.9 = fica com 90 % da altura.
func aproximar(factor := 0.9, segundos := 4.0) -> void:
	if _movimento:
		_movimento.kill()
	_movimento = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if _acompanha:
		_movimento.tween_property(self, "_zoom", _zoom * factor, segundos)
		return
	_movimento.tween_method(func(a: float) -> void: _por(_centro, a), _altura, _altura * factor, segundos)


## Acompanha um actor. "ja" salta para lá, para os cortes. "sobe" é quanto ele está acima da marca.
func seguir(x: float, sobe: float, ja: bool, delta: float) -> void:
	var l: Array = planos[plano].get("limites", [-INF, INF])
	var para := Vector2(clampf(x, l[0], l[1]), float(planos[plano].centro[1]) + sobe)
	_por(para if ja else _centro.lerp(para, 1.0 - exp(-4.5 * delta)), _altura)


## Vai para onde o cenário manda, a cada imagem. "ja" salta para lá, para os cortes.
func acompanhar(centro: Vector2, altura: float, ja: bool, delta: float) -> void:
	if ja or not _acompanha:
		if _movimento and not _acompanha:
			_movimento.kill()
		_acompanha = true
		_altura_dita = altura
		_por(centro, altura * _zoom)
		return
	var t := 1.0 - exp(-3.0 * delta)
	_altura_dita = lerpf(_altura_dita, altura, t)
	_por(_centro.lerp(centro, t), _altura_dita * _zoom)


## Pancada: treme um instante, também a 12 imagens por segundo.
func abanar(forca := 0.06) -> void:
	for v: Vector2 in [Vector2(0.3, -1), Vector2(-0.4, 0.7), Vector2(0.2, -0.35), Vector2.ZERO]:
		_pancada = v * forca
		_tremer()
		await get_tree().create_timer(1.0 / 12.0, false).timeout


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_tempo += delta
	_tremer()


## A mão de quem segura a câmara: ondas lentas que nunca batem certo umas com as outras.
func _tremer() -> void:
	var t := _tempo
	var forca := _mao * _altura / 900.0
	h_offset = _pancada.x + (sin(t * 0.83) + 0.6 * sin(t * 1.91 + 1.3) + 0.25 * sin(t * 4.7)) * 0.05 * forca
	v_offset = _pancada.y + (sin(t * 0.71 + 2.1) + 0.6 * sin(t * 1.63) + 0.25 * sin(t * 5.3 + 0.7)) * 0.04 * forca
	rotation.z = (sin(t * 0.57 + 0.4) + 0.5 * sin(t * 1.37)) * deg_to_rad(0.45) * _mao


static func distancia(altura: float) -> float:
	return altura * 0.5 * Recorte.ESCALA / tan(deg_to_rad(ANGULO * 0.5))


func _por(centro: Vector2, altura: float) -> void:
	_centro = centro
	_altura = altura
	var d := distancia(altura)
	position = Vector3(centro.x * Recorte.ESCALA + sin(_angulo) * d, centro.y * Recorte.ESCALA, cos(_angulo) * d)
	rotation.y = _angulo
	if not _desfoque:
		attributes = null
		return
	if attributes == null:
		attributes = CameraAttributesPractical.new()
		attributes.dof_blur_far_enabled = true
		attributes.dof_blur_far_transition = 1.5
		attributes.dof_blur_amount = 0.05
	attributes.dof_blur_far_distance = d + 0.6
