@tool
class_name CamaraCena
extends Camera3D
## Câmara de frente, com planos por nome. Os planos vêm do JSON do cenário:
## {"centro": [x, y], "altura": pontos visíveis de alto a baixo}
## Opcionais: "seguir" (nome de um actor: a câmara anda com ele), "limites" ([x mínimo, x máximo]
## do centro, para não mostrar o fim do cenário), "sem" (actores que não entram neste plano), "angulo" (graus, roda à volta do centro; no máximo 15, senão os bonecos
## ficam um risco) e "desfoque" (true desfoca o que está para trás).

const ANGULO := 35.0

var planos: Dictionary
var plano := ""
var _centro := Vector2.ZERO
var _altura := 900.0
var _angulo := 0.0
var _desfoque := false
var _movimento: Tween


func _init() -> void:
	fov = ANGULO


## Corte seco.
func cortar(nome: String) -> void:
	if not planos.has(nome):
		push_error("Plano desconhecido: %s" % nome)
		return
	if _movimento:
		_movimento.kill()
	plano = nome
	_angulo = deg_to_rad(clampf(float(planos[nome].get("angulo", 0)), -15.0, 15.0))
	_desfoque = planos[nome].get("desfoque", false)
	_por(Recorte.v2(planos[nome].centro), float(planos[nome].altura))


## Aproximação lenta, para as falas tensas. 0.9 = fica com 90 % da altura.
func aproximar(factor := 0.9, segundos := 4.0) -> void:
	if _movimento:
		_movimento.kill()
	_movimento = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_movimento.tween_method(func(a: float) -> void: _por(_centro, a), _altura, _altura * factor, segundos)


## Acompanha um actor na horizontal. "ja" salta para lá, para os cortes.
func seguir_x(x: float, ja: bool, delta: float) -> void:
	var l: Array = planos[plano].get("limites", [-INF, INF])
	x = clampf(x, l[0], l[1])
	_por(Vector2(x if ja else lerpf(_centro.x, x, 1.0 - exp(-4.5 * delta)), _centro.y), _altura)


## Pancada: treme um instante, também a 12 imagens por segundo.
func abanar(forca := 0.06) -> void:
	for v: Vector2 in [Vector2(0.3, -1), Vector2(-0.4, 0.7), Vector2(0.2, -0.35), Vector2.ZERO]:
		h_offset = v.x * forca
		v_offset = v.y * forca
		await get_tree().create_timer(1.0 / 12.0).timeout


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
