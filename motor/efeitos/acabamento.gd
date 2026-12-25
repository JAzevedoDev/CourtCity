class_name Acabamento
extends CanvasLayer
## O aspecto final da imagem, por baixo das transições e das legendas. Liga-se no serie.json
## com "acabamento": 0 a 1, ou ao gravar com  -- acabamento=1

const SHADER := preload("acabamento.gdshader")

var forca := 0.0
var _folha := ColorRect.new()


func _ready() -> void:
	layer = -1
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("forca", forca)
	_folha.material = m
	_folha.set_anchors_preset(Control.PRESET_FULL_RECT)
	_folha.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_folha)
	visible = forca > 0.0


## Uma luz por trás, que desenha o contorno das peças.
func iluminar(cenario: Cenario) -> void:
	if forca <= 0.0 or cenario.has_node("Contraluz"):
		return
	var luz := DirectionalLight3D.new()
	luz.name = "Contraluz"
	luz.rotation = Vector3(-0.75, PI + 0.55, 0)
	luz.light_color = Color(1.0, 0.95, 0.86)
	luz.light_energy = 1.5 * forca
	cenario.add_child(luz)
