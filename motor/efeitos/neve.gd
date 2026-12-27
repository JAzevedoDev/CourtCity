@tool
class_name Neve
extends Node3D
## Neve em três folhas, para haver flocos à frente e atrás de toda a gente.
## No guião: "efeitos": {"neve": 0.6}.

const SHADER := preload("neve.gdshader")
## Profundidade em metros e tamanho dos flocos.
const FOLHAS := [[-2.1, 0.75], [-0.75, 1.0], [0.8, 1.5]]

var forca := 0.0: set = _por_forca
var _materiais: Array[ShaderMaterial] = []


func _init() -> void:
	for f: Array in FOLHAS:
		var q := QuadMesh.new()
		q.size = Vector2(60, 16)
		var m := ShaderMaterial.new()
		m.shader = SHADER
		m.set_shader_parameter("tamanho", f[1])
		_materiais.append(m)
		var no := MeshInstance3D.new()
		no.mesh = q
		no.material_override = m
		no.position = Vector3(0, 7.5, f[0])
		no.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(no)
	forca = 0.0


func _por_forca(valor: float) -> void:
	forca = clampf(valor, 0.0, 1.0)
	visible = forca > 0.0
	for m in _materiais:
		m.set_shader_parameter("forca", forca)
