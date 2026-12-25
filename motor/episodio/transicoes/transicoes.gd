class_name Transicoes
extends CanvasLayer
## Efeitos entre uma imagem e a seguinte, por cima da cena e por baixo das legendas.
##
## "sonho" ondula, "rasgao" rasga a imagem ao meio, "folha" passa uma folha de cartão,
## "mistura" funde, e "adereco" cresce um objecto da pasta de adereços até tapar o ecrã.

const MODOS := ["sonho", "rasgao", "folha", "mistura"]
const FILTROS := ["", "memoria", "preto_e_branco"]
const DURACAO := {"sonho": 1.3, "rasgao": 0.7, "folha": 0.75, "mistura": 0.6, "adereco": 1.0}

var _filtro := ColorRect.new()
var _efeito := ColorRect.new()
var _objecto := Node2D.new()
var _pecas: Array = []
var _cores := {}
var _foto: TextureRect
var _tween: Tween


static func nomes() -> Array:
	return MODOS + ["adereco"]


func _ready() -> void:
	layer = 0
	_filtro.material = _material("filtro.gdshader")
	_efeito.material = _material("transicao.gdshader")
	_foto = TextureRect.new()
	_foto.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	for c: Control in [_filtro, _foto, _efeito]:
		c.set_anchors_preset(Control.PRESET_FULL_RECT)
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.hide()
	# Quem lê o ecrã precisa de uma cópia feita depois do filtro.
	var copia := BackBufferCopy.new()
	copia.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	for no: Node in [_filtro, copia, _efeito, _foto, _objecto]:
		add_child(no)
	_objecto.draw.connect(_desenhar)
	_objecto.hide()


func filtrar(nome: String) -> void:
	_filtro.visible = nome != ""
	(_filtro.material as ShaderMaterial).set_shader_parameter("modo", FILTROS.find(nome))


## Fotografa o ecrã e começa o efeito. Quem chama muda a cena logo a seguir.
func comecar(d: Variant) -> void:
	var pedido: Dictionary = d if d is Dictionary else {"nome": d}
	var nome: String = pedido.nome
	var dura := float(pedido.get("dura", DURACAO.get(nome, 0.8)))
	if DisplayServer.get_name() == "headless":
		await get_tree().process_frame
		return  # sem imagem não há nada para fotografar
	await RenderingServer.frame_post_draw
	var foto := ImageTexture.create_from_image(get_viewport().get_texture().get_image())
	if _tween:
		_tween.kill()
	_efeito.hide()
	_foto.hide()
	_objecto.hide()
	_tween = create_tween()
	if nome == "adereco":
		var ad := Serie.ler("aderecos", str(pedido.adereco))
		_pecas = ad.get("tras", []) + ad.get("frente", [])
		_cores = ad.get("cores", {})
		_foto.texture = foto
		_foto.show()
		_objecto.show()
		_objecto.position = get_viewport().get_visible_rect().size * 0.5
		_tween.tween_method(_crescer, 0.0, 1.0, dura)
		_tween.tween_callback(_objecto.hide)
		return
	var m: ShaderMaterial = _efeito.material
	m.set_shader_parameter("modo", MODOS.find(nome))
	m.set_shader_parameter("antiga", foto)
	if pedido.has("cor"):
		m.set_shader_parameter("cartao", Color.html(pedido.cor))
	_passo(0.0)
	_efeito.show()
	_tween.tween_method(_passo, 0.0, 1.0, dura)
	_tween.tween_callback(_efeito.hide)


## Como os bonecos, os efeitos de cartão andam a 12 imagens por segundo; o sonho é contínuo.
func _passo(t: float) -> void:
	(_efeito.material as ShaderMaterial).set_shader_parameter("t", t)


## Até meio cresce por cima da imagem antiga; daí em diante encolhe por cima da nova.
func _crescer(t: float) -> void:
	_foto.visible = t < 0.5
	var q := 1.0 - absf(t * 2.0 - 1.0)
	var alto := get_viewport().get_visible_rect().size.length()
	_objecto.scale = Vector2(1, -1) * maxf(q * q * alto / 60.0, 0.001)
	_objecto.rotation = (t - 0.5) * 1.6


func _desenhar() -> void:
	for d: Dictionary in _pecas:
		if d.has("texto") or d.has("efeito"):
			continue
		for desvio: Array in d.get("vezes", [[0, 0]]):
			for p in Recorte.poligonos(d):
				_objecto.draw_colored_polygon(Transform2D(0.0, Recorte.v2(desvio)) * p, Recorte.ler_cor(d.cor, _cores))


func _material(ficheiro: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load((get_script() as Script).resource_path.get_base_dir().path_join(ficheiro))
	return m
