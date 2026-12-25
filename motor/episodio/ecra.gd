class_name EcraDoEpisodio
extends CanvasLayer
## O que se escreve por cima da imagem: legendas, nome de quem aparece, cartões e créditos.

@export var legendas := true

## As medidas do ecrã são para esta altura; noutras resoluções cresce tudo por igual.
const ALTURA := 648.0
## Uma legenda maior do que isto passa em vários bocados.
const MAXIMO := 84

var _falas: Array[Dictionary] = []
var _entrada: Tween

@onready var _legenda: Label = $Area/Legenda
@onready var _oraculo: Control = $Area/Oraculo
@onready var _cartao: Control = $Area/Cartao


func _ready() -> void:
	_oraculo.hide()
	_cartao.hide()
	marca("")
	get_viewport().size_changed.connect(_medir)
	_medir()


func _medir() -> void:
	var tamanho := get_viewport().get_visible_rect().size
	var s := tamanho.y / ALTURA
	$Area.scale = Vector2.ONE * s
	$Area.size = tamanho / s


## Quando há duas pessoas a falar, ficam as duas falas, cada uma com o seu travessão.
func legenda(quem: String, texto: String, segundos := 0.0) -> void:
	tirar_legenda(quem)
	var fala := {"quem": quem, "texto": ""}
	_falas.append(fala)
	while _falas.size() > 2:
		_falas.pop_front()
	for bocado in repartir(texto):
		if not fala in _falas:
			return
		fala.texto = bocado
		_escrever()
		await get_tree().create_timer(maxf(segundos * bocado.length() / texto.length(), 0.01)).timeout


## Parte um texto comprido no fim das frases ou, à falta delas, nas vírgulas e nos espaços.
static func repartir(texto: String) -> PackedStringArray:
	if texto.length() <= MAXIMO:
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
	return repartir(texto.left(melhor)) + repartir(texto.substr(melhor + 1))


func tirar_legenda(quem: String) -> void:
	_falas = _falas.filter(func(f: Dictionary) -> bool: return f.quem != quem)
	_escrever()


func _escrever() -> void:
	if not legendas:
		return
	var linhas := PackedStringArray()
	for f in _falas:
		linhas.append(("– " if _falas.size() > 1 else "") + str(f.texto))
	_legenda.text = "\n".join(linhas)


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
