class_name EcraDoEpisodio
extends CanvasLayer
## O que se escreve por cima da imagem: legendas, nome de quem aparece, cartões e créditos.

@export var legendas := true

## As medidas do ecrã são para esta altura; noutras resoluções cresce tudo por igual.
const ALTURA := 648.0
## Ao alto (telemóvel), é a largura que manda.
const LARGURA_AO_ALTO := 620.0
## E o fundo do ecrã fica livre, que é onde as aplicações põem os botões.
const FUNDO_AO_ALTO := 250.0
## Uma legenda maior do que isto passa em vários bocados.
const MAXIMO := 84
const MAXIMO_AO_ALTO := 46
const AUMENTO_AO_ALTO := 1.4
## No ficheiro .srt, uma legenda que dure menos do que isto só se via piscar.
const PISCA := 0.35

var _falas: Array[Dictionary] = []
var _ao_alto := false
## Legendas para um ficheiro .srt: [de, até, texto], em segundos.
var _escritas: Array = []
var _relogio := 0.0
var _entrada: Tween
## Quanto as letras sobem para deixarem ver o que está no fundo do ecrã.
var _folga := 0.0

@onready var _legenda: Label = $Area/Legenda
@onready var _oraculo: Control = $Area/Oraculo
@onready var _cartao: Control = $Area/Cartao


func _ready() -> void:
	_oraculo.hide()
	_cartao.hide()
	marca("")
	get_viewport().size_changed.connect(_medir)
	_medir()


## Sobe as legendas e o nome de quem aparece, nas medidas de um ecrã com ALTURA. Zero volta ao sítio.
func subir(quanto: float) -> void:
	_folga = quanto
	_medir()


func _medir() -> void:
	var tamanho := get_viewport().get_visible_rect().size
	_ao_alto = tamanho.y > tamanho.x
	var s := tamanho.x / LARGURA_AO_ALTO if _ao_alto else tamanho.y / ALTURA
	for no: Control in [_legenda, _oraculo]:
		if not no.has_meta("casa"):
			no.set_meta("casa", [no.offset_top, no.offset_bottom])
		var casa: Array = no.get_meta("casa")
		no.offset_top = casa[0] - (FUNDO_AO_ALTO if _ao_alto else 0.0) - _folga
		no.offset_bottom = casa[1] - (FUNDO_AO_ALTO if _ao_alto else 0.0) - _folga
	if not _legenda.has_meta("letra"):
		_legenda.label_settings = _legenda.label_settings.duplicate()
		_legenda.set_meta("letra", _legenda.label_settings.font_size)
	_legenda.label_settings.font_size = roundi(_legenda.get_meta("letra") * (AUMENTO_AO_ALTO if _ao_alto else 1.0))
	_legenda.offset_left = 30.0 if _ao_alto else 70.0
	_legenda.offset_right = -_legenda.offset_left
	$Area.scale = Vector2.ONE * s
	$Area.size = tamanho / s


## Quando há duas pessoas a falar, ficam as duas falas, cada uma com o seu travessão.
func legenda(quem: String, texto: String, segundos := 0.0) -> void:
	tirar_legenda(quem)
	var fala := {"quem": quem, "texto": ""}
	_falas.append(fala)
	while _falas.size() > 2:
		_falas.pop_front()
	for bocado in repartir(texto, MAXIMO_AO_ALTO if _ao_alto else MAXIMO):
		if not fala in _falas:
			return
		fala.texto = bocado
		_escrever()
		await get_tree().create_timer(maxf(segundos * bocado.length() / texto.length(), 0.01), false).timeout


## Parte um texto comprido no fim das frases ou, à falta delas, nas vírgulas e nos espaços.
static func repartir(texto: String, maximo := MAXIMO) -> PackedStringArray:
	if texto.length() <= maximo:
		return [texto]
	var melhor := -1
	var pontos := -INF
	for i in range(1, texto.length() - 1):
		if texto[i] != " ":
			continue
		var valor := -absf(i - texto.length() * 0.5)
		if texto[i - 1] in ".!?":
			valor += 45.0
		elif texto[i - 1] in ",;:":
			valor += 22.0
		if valor > pontos:
			pontos = valor
			melhor = i
	if melhor < 0:
		return [texto]
	return repartir(texto.left(melhor), maximo) + repartir(texto.substr(melhor + 1), maximo)


func tirar_legenda(quem: String) -> void:
	_falas = _falas.filter(func(f: Dictionary) -> bool: return f.quem != quem)
	_escrever()


func _process(delta: float) -> void:
	_relogio += delta


## O que se leu, no formato .srt, que o YouTube aceita.
func srt() -> String:
	_fechar_escrita()
	var fica: Array = []
	for i in range(_escritas.size() - 1, -1, -1):
		var e: Array = _escritas[i].duplicate()
		if not fica.is_empty() and e[1] - e[0] < PISCA and fica[0][0] - e[1] < 0.05:
			fica[0][0] = e[0]
		else:
			fica.push_front(e)
	var saida := ""
	for i in fica.size():
		saida += "%d\n%s --> %s\n%s\n\n" % [i + 1, _hora(fica[i][0]), _hora(fica[i][1]), fica[i][2]]
	return saida


static func _hora(s: float) -> String:
	var ms := roundi(s * 1000.0)
	return "%02d:%02d:%02d,%03d" % [ms / 3600000, ms / 60000 % 60, ms / 1000 % 60, ms % 1000]


func _fechar_escrita() -> void:
	if not _escritas.is_empty() and _escritas[-1][1] < 0.0:
		_escritas[-1][1] = _relogio
		if _relogio - _escritas[-1][0] < 0.05:
			_escritas.pop_back()


func _escrever() -> void:
	var linhas := PackedStringArray()
	for f in _falas:
		linhas.append(("– " if _falas.size() > 1 else "") + str(f.texto))
	var texto := "\n".join(linhas)
	_fechar_escrita()
	if texto.strip_edges() not in ["", "–"]:
		_escritas.append([_relogio, -1.0, texto])
	if legendas:
		_legenda.text = texto


## Título grande para a miniatura do vídeo.
func cartaz(texto: String) -> void:
	_legenda.hide()
	_oraculo.hide()
	var l := Label.new()
	l.text = texto.to_upper()
	l.label_settings = LabelSettings.new()
	l.label_settings.font = Recorte.TIPO
	l.label_settings.font_size = 74
	l.label_settings.font_color = Color("#ffe14a")
	l.label_settings.outline_size = 26
	l.label_settings.outline_color = Color("#241d33")
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	$Area.add_child(l)
	l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 28)


## Nome e descrição de quem aparece, à esquerda, por cima das legendas.
func oraculo(nome: String, descricao: String, segundos := 3.5) -> void:
	$Area/Oraculo/Nome.text = nome
	$Area/Oraculo/Descricao.text = descricao
	var largo := maxf(520.0, 74.0 + maxf(_largura($Area/Oraculo/Nome), _largura($Area/Oraculo/Descricao)))
	$Area/Oraculo/Fundo.size.x = largo
	_oraculo.size.x = largo
	if _entrada:
		_entrada.kill()
	_oraculo.show()
	_oraculo.position.x = -_oraculo.size.x
	_entrada = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_entrada.tween_property(_oraculo, "position:x", 0.0, 0.4)
	_entrada.tween_interval(segundos)
	_entrada.set_ease(Tween.EASE_IN)
	_entrada.tween_property(_oraculo, "position:x", -_oraculo.size.x, 0.3)
	_entrada.tween_callback(_oraculo.hide)


func tirar_oraculo() -> void:
	if _entrada:
		_entrada.kill()
	_oraculo.hide()


func cartao(titulo: String, texto: String) -> void:
	$Area/Cartao/Titulo.text = titulo
	$Area/Cartao/Texto.text = texto
	_cartao.show()


func tirar_cartao() -> void:
	_cartao.hide()


## Etiqueta que fica no canto até ser tirada, como "EM DIRECTO".
func marca(texto: String) -> void:
	$Area/Marca/Texto.text = texto
	$Area/Marca.visible = texto != ""
	$Area/Marca.size.x = maxf(200.0, 48.0 + _largura($Area/Marca/Texto))


## Um texto comprido alarga a tira, em vez de sair dela.
static func _largura(l: Label) -> float:
	var tipo := l.label_settings
	return (tipo.font if tipo.font else l.get_theme_default_font()).get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, tipo.font_size).x


func creditos(linhas: Array) -> void:
	$Area/Creditos.text = "\n".join(PackedStringArray(linhas))
