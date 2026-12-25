class_name Acabamento
extends CanvasLayer
## O aspecto final da imagem, por baixo das transições e das legendas. Cada estilo é um shader
## da pasta "estilos". Escolhe-se no serie.json ou no guião:
## "acabamento": "cinema"  ou  {"nome": "cinema", "forca": 0.8}. Vazio: sem acabamento.
## Os outros campos passam ao shader com o mesmo nome, como "grao" e "cantos" no cinema.
## As cores escrevem-se "#rrggbb".

const PASTA := "estilos"

var _folha := ColorRect.new()


func _init() -> void:
	layer = -1
	_folha.set_anchors_preset(Control.PRESET_FULL_RECT)
	_folha.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_folha)
	hide()


func usar(pedido: Variant) -> void:
	var d: Dictionary = pedido if pedido is Dictionary else {"nome": pedido}
	var nome := str(d.get("nome", ""))
	visible = nome != ""
	if not visible:
		return
	if not existe(nome):
		push_error("Acabamento desconhecido: %s" % nome)
		hide()
		return
	var m := ShaderMaterial.new()
	m.shader = load(_caminho(nome))
	for campo: String in d:
		if campo != "nome":
			m.set_shader_parameter(campo, Color.html(d[campo]) if d[campo] is String else d[campo])
	_folha.material = m


static func existe(nome: String) -> bool:
	return ResourceLoader.exists(_caminho(nome))


static func _caminho(nome: String) -> String:
	return (Acabamento as Script).resource_path.get_base_dir().path_join(PASTA).path_join(nome + ".gdshader")
