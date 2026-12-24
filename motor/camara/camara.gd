@tool
class_name CamaraCena
extends Camera3D
## Câmara de frente, com planos por nome. Os planos vêm do JSON do cenário:
## {"centro": [x, y], "altura": pontos visíveis de alto a baixo}

const ANGULO := 35.0

var planos: Dictionary
var plano := ""
var _centro := Vector2.ZERO
var _altura := 900.0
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
	_por(Recorte.v2(planos[nome].centro), float(planos[nome].altura))


## Aproximação lenta, para as falas tensas. 0.9 = fica com 90 % da altura.
func aproximar(factor := 0.9, segundos := 4.0) -> void:
	if _movimento:
		_movimento.kill()
	_movimento = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_movimento.tween_method(func(a: float) -> void: _por(_centro, a), _altura, _altura * factor, segundos)


static func distancia(altura: float) -> float:
	return altura * 0.5 * Recorte.ESCALA / tan(deg_to_rad(ANGULO * 0.5))


func _por(centro: Vector2, altura: float) -> void:
	_centro = centro
	_altura = altura
	position = Vector3(centro.x * Recorte.ESCALA, centro.y * Recorte.ESCALA, distancia(altura))
