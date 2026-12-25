@tool
class_name ImagemRecortada
extends RefCounted
## Recorta uma imagem pelo contorno e cola-a em cartolina, com espessura e sombra como as
## peças do Recorte.

const PAPEL := preload("imagem.gdshader")

## Malha e material de cada imagem, que são iguais em todos os bonecos.
static var _feitas := {}


## O centro da imagem fica na origem. "escala" são pontos por píxel.
static func folha(caminho: String, escala: float, cor := Color.WHITE) -> MeshInstance3D:
	var no := MeshInstance3D.new()
	var feita := _fazer(caminho, escala)
	if feita.is_empty():
		return no
	no.mesh = feita.malha
	no.material_override = feita.material
	no.set_instance_shader_parameter("cor", cor)
	return no


static func _fazer(caminho: String, escala: float) -> Dictionary:
	var chave := "%s %s" % [caminho, escala]
	if _feitas.has(chave):
		return _feitas[chave]
	var textura: Texture2D = load(caminho) if ResourceLoader.exists(caminho) else null
	if textura == null:
		push_error("Não há a imagem %s" % caminho)
		return {}
	var imagem := textura.get_image()
	if imagem.is_compressed():
		imagem.decompress()
	var tamanho := Vector2(imagem.get_size())
	var opaco := BitMap.new()
	opaco.create_from_image_alpha(imagem, 0.5)
	var polis: Array[PackedVector2Array] = []
	for p in opaco.opaque_to_polygons(Rect2i(Vector2i.ZERO, imagem.get_size()), 0.8):
		for i in p.size():
			p[i] = Vector2(p[i].x - tamanho.x * 0.5, tamanho.y * 0.5 - p[i].y) * escala
		polis.append(p)
	var material := ShaderMaterial.new()
	material.shader = PAPEL
	material.set_shader_parameter("imagem", textura)
	material.set_shader_parameter("tamanho", tamanho * escala * Recorte.ESCALA)
	_feitas[chave] = {"malha": Recorte.malha(polis), "material": material}
	return _feitas[chave]
