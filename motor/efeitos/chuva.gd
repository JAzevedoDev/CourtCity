@tool
class_name Chuva
extends Node3D
## Chuva em três folhas, para haver gotas à frente e atrás de toda a gente, e salpicos no chão.
## No guião: "efeitos": {"chuva": 0.8}. Também escurece e arrefece a luz do cenário.

const SHADER := preload("chuva.gdshader")
## Profundidade em metros e tamanho das gotas.
const FOLHAS := [[-2.1, 0.8], [-0.75, 1.0], [0.8, 1.35]]
const LUZ_DE_CHUVA := Color(0.74, 0.85, 1.0)

var forca := 0.0: set = _por_forca
var _materiais: Array[ShaderMaterial] = []
var _luz: DirectionalLight3D
var _energia := 1.0
var _cor := Color.WHITE


func preparar(luz: DirectionalLight3D) -> void:
	_luz = luz
	if luz:
		_energia = luz.light_energy
		_cor = luz.light_color
	for f: Array in FOLHAS:
		var q := QuadMesh.new()
		q.size = Vector2(40, 14)
		_folha(q, Vector3(0, 7, f[0]), f[1], false)
	var p := PlaneMesh.new()
	p.size = Vector2(40, 8)
	_folha(p, Vector3(0, 0.01, 0), 1.0, true)
	forca = 0.0


func _folha(malha: Mesh, em: Vector3, tamanho: float, chao: bool) -> void:
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("tamanho", tamanho)
	m.set_shader_parameter("chao", chao)
	_materiais.append(m)
	var no := MeshInstance3D.new()
	no.mesh = malha
	no.material_override = m
	no.position = em
	no.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(no)


func _por_forca(valor: float) -> void:
	forca = clampf(valor, 0.0, 1.0)
	visible = forca > 0.0
	for m in _materiais:
		m.set_shader_parameter("forca", forca)
	if _luz:
		_luz.light_energy = _energia * (1.0 - 0.35 * forca)
		_luz.light_color = _cor.lerp(LUZ_DE_CHUVA, forca)
