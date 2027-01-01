@tool
class_name Abertura
extends Cenario
## Genérico da série. A cidade levanta-se, as letras caem uma a uma e o juiz fecha a conversa.
## Os tempos acertam com a música (120 bpm); ver assets/canais/tribunal/ferramentas/sons/gerar.py.

signal terminou

const DURACAO := 9.0
const LETRAS := 2.0
const ESPREITAR := 4.5
const PANCADA := 6.0

## 0 = genérico completo. PANCADA = só o remate, para o fim do episódio.
var comecar_em := 0.0
var _tempo := 0.0
var _casa := {}
var _bateu := false
var _acabou := false


func _ready() -> void:
	super()
	_tempo = comecar_em
	if Engine.is_editor_hint():
		return
	_por(_tempo)
	$Musica.play(comecar_em)


func montar() -> void:
	super()
	_casa.clear()
	for f in get_children():
		if f is Node3D and f.has_meta("recorte"):
			_casa[f.name] = f.position


func _process(delta: float) -> void:
	if Engine.is_editor_hint() or _acabou:
		return
	_tempo += delta
	_por(floorf(_tempo * 12.0) / 12.0)
	if _tempo >= DURACAO:
		_acabou = true
		terminou.emit()


func _por(t: float) -> void:
	_mover("Nuvem1", Vector3(0, (1.0 - _salto(t, 0.0, 0.5)) * 4.0, 0) + Vector3(t * 0.05, 0, 0))
	_mover("Nuvem2", Vector3(0, (1.0 - _salto(t, 0.25, 0.5)) * 4.0, 0) - Vector3(t * 0.05, 0, 0))
	_mover("PrediosFundo", Vector3(0, (_salto(t, 0.0, 0.5) - 1.0) * 9.0, 0))
	_mover("Predios", Vector3(0, (_salto(t, 0.5, 0.5) - 1.0) * 8.0, 0))
	_mover("Tribunal", Vector3(0, (_salto(t, 1.0, 0.5) - 1.0) * 8.0, 0))
	_mover("Placa", Vector3(0, (_salto(t, 1.5, 0.42) - 1.0) * 6.0, 0))
	for i in 9:
		# A letra assenta em cima da nota.
		var q := clampf((t - (LETRAS + i * 0.25 - 0.17)) / 0.17, 0.0, 1.0)
		_mover("Letra%d" % i, Vector3(0, (1.0 - q * q) * 8.0, 0), q > 0.0)
	var ordem := ["apresentadora", "graca", "artur", "juiz"]
	for i in 4:
		var p: Personagem = actores[ordem[i]]
		var q := _salto(t, ESPREITAR + i * 0.25 - 0.08, 0.3)
		_mover(p.name, Vector3(0, (q - 1.0) * 6.0, 0), q > 0.0)
	var s := _salto(t, PANCADA - 0.09, 0.25)
	_mover("Subtitulo", Vector3(0, 0, (1.0 - s) * 2.5), s > 0.0)
	if t >= PANCADA - 0.45 and t < PANCADA - 0.05:
		actores.juiz.gesto("martelo_alto")
	elif t >= PANCADA - 0.05 and not _bateu:
		_bateu = true
		actores.juiz.gesto("martelo_bate")
		actores.graca.mostrar("espantado")
		actores.artur.mostrar("espantado")
		actores.apresentadora.mostrar("espantado")
		if not Engine.is_editor_hint() and is_inside_tree():
			camara.abanar(0.12)
	elif t >= 7.2 and actores.artur.expressao == "espantado":
		# Cada um volta ao que era, na última nota.
		actores.graca.mostrar("zangado")
		actores.artur.mostrar("mentir")
		actores.apresentadora.mostrar("farto")
		actores.juiz.pose_inicial()


## Enquanto não entra, a peça fica escondida para não fazer sombra.
func _mover(nome: String, desvio: Vector3, a_vista := true) -> void:
	get_node(nome).visible = a_vista
	get_node(nome).position = _casa[nome] + desvio


## De 0 a 1, passando um bocadinho do sítio antes de assentar.
func _salto(t: float, inicio: float, dura: float) -> float:
	var x := clampf((t - inicio) / dura, 0.0, 1.0)
	if x <= 0.0:
		return 0.0
	var y := x - 1.0
	return 1.0 + 2.4 * y * y * y + 1.4 * y * y
