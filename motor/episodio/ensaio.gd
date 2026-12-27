class_name Ensaio
extends CanvasLayer
## Comandos de quem vê o episódio e ajuda de quem escreve o guião. Só existe quando se corre o
## episódio à mão, nunca numa gravação.
##
## Mexer o rato mostra em baixo a barra do episódio: carrega-se nela para ir para qualquer ponto.
## Salta-se de fala em fala, porque é onde o episódio sabe recomeçar.
##
## Guardar um JSON faz recomeçar na fala em que se ia, já com o que mudou. Se o guião tiver
## erros, ficam escritos no ecrã até se corrigirem.
##   seta direita e esquerda: fala seguinte e anterior     espaço: parar e continuar
##   R: repetir a fala                                      Home: do princípio
##   Esc: voltar ao menu, se se veio de lá

const DE_QUANTO_EM_QUANTO := 0.5
## Medidas para um ecrã com a altura de EcraDoEpisodio.ALTURA; noutros cresce tudo por igual.
const ALTO := 54.0
## Quanto tempo a barra fica depois de se parar de mexer o rato.
const FICA := 2.5

## Pede para recomeçar numa fala, por exemplo "entrevistas:5".
signal recomecar(fala: String)
## A barra apareceu ou saiu, e quanto ocupa do fundo do ecrã.
signal barra(altura: float)

## Todas as falas do guião por ordem, e aquela em que se vai.
var falas := PackedStringArray()
## A fala em que se vai. Antes da primeira, no genérico, é -1.
var onde := -1

var _pastas := PackedStringArray()
var _visto := 0
var _espera := 0.0
var _texto := Label.new()
var _fundo := ColorRect.new()
var _comandos := Control.new()
var _linha := Linha.new()
var _parar := Button.new()
var _nome := Label.new()
var _relogio := Timer.new()


func _init() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_fundo.color = Color(0, 0, 0, 0.7)
	_texto.position = Vector2(12, 8)
	add_child(_fundo)
	add_child(_texto)
	_fundo.hide()
	_texto.hide()
	_desenhar()


func _ready() -> void:
	get_viewport().size_changed.connect(_medir)
	_medir()


## Dá à barra as falas todas do episódio, por ordem.
func preparar(fila: Array) -> void:
	falas = PackedStringArray(fila.map(func(f: Dictionary) -> String: return f._onde))
	_linha.usar(fila)
	_aparecer()


func vigiar(pastas: Array) -> void:
	for p: String in pastas:
		if not p in _pastas and DirAccess.dir_exists_absolute(p):
			_pastas.append(p)
	_visto = _mais_recente()


func vai_em(i: int) -> void:
	onde = i
	_linha.vai_em(i)
	_nome.text = "%s   %d de %d" % [falas[i], i + 1, falas.size()]


func erros(lista: PackedStringArray) -> void:
	_texto.text = "O guião tem erros. Corrige e guarda, que recomeça sozinho.\n\n" + "\n".join(lista)
	_fundo.size = _texto.get_minimum_size() + Vector2(24, 16)
	_texto.show()
	_fundo.show()


func _process(delta: float) -> void:
	_espera += delta
	if _espera < DE_QUANTO_EM_QUANTO:
		return
	_espera = 0.0
	if _mais_recente() > _visto:
		_ir(onde)


func _unhandled_key_input(tecla: InputEvent) -> void:
	if not tecla.is_pressed() or tecla.is_echo():
		return
	match (tecla as InputEventKey).keycode:
		KEY_RIGHT:
			_ir(onde + 1)
		KEY_LEFT:
			_ir(onde - 1)
		KEY_R:
			_ir(onde)
		KEY_HOME:
			_ir(0)
		KEY_ESCAPE when Menu.aberto:
			Menu.voltar(get_tree())
		KEY_SPACE:
			_pausa()


func _input(e: InputEvent) -> void:
	if e is InputEventMouseMotion or e is InputEventMouseButton:
		_aparecer()


## Parado, a barra fica à vista.
func _pausa() -> void:
	get_tree().paused = not get_tree().paused
	_parar.text = "Continuar" if get_tree().paused else "Parar"
	_aparecer()


func _ir(i: int) -> void:
	get_tree().paused = false
	# Antes da primeira fala volta ao genérico, se o houver.
	recomecar.emit(falas[mini(i, falas.size() - 1)] if i >= 0 and not falas.is_empty() else "")


func _mais_recente() -> int:
	var maior := 0
	for p in _pastas:
		maior = maxi(maior, _data(p))
	return maior


func _data(pasta: String) -> int:
	var maior := 0
	for f in DirAccess.get_files_at(pasta):
		if f.ends_with(".json"):
			maior = maxi(maior, FileAccess.get_modified_time(pasta.path_join(f)))
	for d in DirAccess.get_directories_at(pasta):
		maior = maxi(maior, _data(pasta.path_join(d)))
	return maior


# --- Barra ------------------------------------------------------------------

func _desenhar() -> void:
	_comandos.hide()
	add_child(_comandos)
	var fundo := ColorRect.new()
	fundo.color = Color(0.07, 0.06, 0.1, 0.82)
	fundo.set_anchors_preset(Control.PRESET_FULL_RECT)
	_comandos.add_child(fundo)
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 8)
	fila.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 9)
	_comandos.add_child(fila)
	_botao(fila, Button.new(), "‹", "Fala anterior (seta esquerda)", 34, func() -> void: _ir(onde - 1))
	_botao(fila, _parar, "Parar", "Parar e continuar (espaço)", 92, _pausa)
	_botao(fila, Button.new(), "›", "Fala seguinte (seta direita)", 34, func() -> void: _ir(onde + 1))
	_linha.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_linha.escolheu.connect(_ir)
	fila.add_child(_linha)
	_nome.add_theme_font_size_override("font_size", 14)
	_nome.custom_minimum_size.x = 170
	_nome.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	fila.add_child(_nome)
	_relogio.one_shot = true
	_relogio.timeout.connect(_desaparecer)
	add_child(_relogio)


func _botao(fila: Control, b: Button, texto: String, dica: String, largo: float, faz: Callable) -> void:
	b.text = texto
	b.tooltip_text = dica
	b.custom_minimum_size.x = largo
	# Sem foco, senão o espaço e as setas ficavam presos ao botão.
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(faz)
	fila.add_child(b)


func _medir() -> void:
	var ecra := get_viewport().get_visible_rect().size
	var s := ecra.y / EcraDoEpisodio.ALTURA
	_comandos.scale = Vector2.ONE * s
	_comandos.size = Vector2(ecra.x / s, ALTO)
	_comandos.position.y = ecra.y - ALTO * s


func _aparecer() -> void:
	if falas.is_empty():
		return
	_relogio.start(FICA)
	if not _comandos.visible:
		_comandos.show()
		barra.emit(ALTO)


func _desaparecer() -> void:
	if get_tree().paused:
		return
	_comandos.hide()
	barra.emit(0.0)


## A linha do episódio: um bocado por parte, com o comprimento que se calcula que ela dure.
class Linha extends Control:
	signal escolheu(fala: int)

	const GROSSA := 10.0
	const LETRAS_POR_SEGUNDO := 15.0

	## Onde começa cada fala, de 0 a 1, e no fim o 1.
	var _de := PackedFloat32Array()
	var _titulos := PackedStringArray()
	var _vai := -1

	func usar(fila: Array) -> void:
		var soma := 0.0
		for f: Dictionary in fila:
			_de.append(soma)
			_titulos.append(f._titulo)
			var letras := 0
			for lingua: String in f.get("vozes", {}):
				letras = maxi(letras, str(f.vozes[lingua].get("fala", "")).length())
			soma += maxf(float(f.get("dura", 0.0)) + letras / LETRAS_POR_SEGUNDO + float(f.get("antes", 0.0)) + float(f.get("depois", 0.0)), 0.1)
		_de.append(soma)
		for i in _de.size():
			_de[i] /= maxf(soma, 0.1)

	func vai_em(i: int) -> void:
		_vai = i
		queue_redraw()

	func _em(x: float) -> int:
		return clampi(_de.bsearch(x / size.x, false) - 1, 0, _titulos.size() - 1)

	func _draw() -> void:
		var y := (size.y - GROSSA) * 0.5
		for i in _titulos.size():
			# Um intervalo entre partes, para se verem.
			var falha := 3.0 if i + 1 < _titulos.size() and _titulos[i + 1] != _titulos[i] else 0.0
			var cor := Color("#f2c23c") if i < _vai else Color.WHITE if i == _vai else Color(1, 1, 1, 0.3)
			draw_rect(Rect2(_de[i] * size.x, y, (_de[i + 1] - _de[i]) * size.x - falha, GROSSA), cor)

	func _get_tooltip(onde: Vector2) -> String:
		return _titulos[_em(onde.x)] if not _titulos.is_empty() else ""

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and not _titulos.is_empty():
			accept_event()
			escolheu.emit(_em(e.position.x))
