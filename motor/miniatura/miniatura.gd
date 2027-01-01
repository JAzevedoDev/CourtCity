class_name Miniatura
extends CanvasLayer
## Desenha a miniatura do vídeo por cima da imagem do episódio, a partir do molde do canal.
##
## O molde está em "miniatura", no serie.json, e é igual em todos os vídeos: uma lista de camadas, da
## de trás para a da frente. Cada episódio só traz o que muda (imagem, figura e textos), em
## "miniatura", no guiao.json. Ver motor/miniatura/LEIAME.md.

## As medidas do molde são para esta imagem.
const TAMANHO := Vector2(1280, 720)
const CAMADAS := ["imagem", "degrade", "raios", "figura", "faixa", "texto", "moldura"]
const CONTORNO := preload("contorno.gdshader")
const RAIOS := preload("raios.gdshader")
## A figura desenha-se maior do que se vê, para ficar lisa.
const FINURA := 2.0
## Sítio do sol da figura, igual ao dos cenários.
const SOL := Vector3(-0.54, -0.52, 0)

var _area := Control.new()
var _pasta := ""
var _lingua := ""


func _init() -> void:
	layer = 90
	_area.size = TAMANHO
	_area.clip_contents = true
	add_child(_area)


## "d" é a "miniatura" do guião. Os textos que não existirem nele ficam por desenhar.
func montar(molde: Dictionary, d: Dictionary, pasta: String, lingua: String) -> void:
	_pasta = pasta
	_lingua = lingua
	_area.scale = Vector2.ONE * (get_viewport().get_visible_rect().size.y / TAMANHO.y)
	for c: Dictionary in molde.get("camadas", []):
		match str(c.get("tipo", "")):
			"imagem":
				_imagem(c, d)
			"degrade":
				_degrade(c)
			"raios":
				_raios(c)
			"figura":
				_figura(c, d.get("figura"))
			"faixa":
				_faixa(c, _texto_de(c, d))
			"texto":
				_texto(c, _texto_de(c, d))
			"moldura":
				_moldura(c)


## Os erros do molde e do que o episódio pede, para o verificador os dizer todos.
static func erros(molde: Dictionary, d: Dictionary, pasta: String) -> PackedStringArray:
	var saida := PackedStringArray()
	for c: Dictionary in molde.get("camadas", []):
		if not c.get("tipo") in CAMADAS:
			saida.append("o molde tem uma camada desconhecida \"%s\"; há: %s" % [c.get("tipo", ""), ", ".join(CAMADAS)])
		if c.has("letra") and not ResourceLoader.exists(Serie.caminho("miniatura", c.letra)):
			saida.append("o molde pede a letra \"%s\", que não existe" % c.letra)
	var figura: Variant = d.get("figura")
	if figura is Dictionary and not Serie.existe("elenco", str(figura.get("quem", ""))):
		saida.append("a figura pede o boneco \"%s\", que não existe" % figura.get("quem", ""))
	for f: Variant in [figura, d.get("imagem")]:
		if f is String and not FileAccess.file_exists(pasta.path_join(f)):
			saida.append("não há a imagem \"%s\"" % f)
	return saida


# --- Camadas ----------------------------------------------------------------

## Uma imagem da pasta do episódio, a encher tudo. Sem ela, fica a cena do episódio.
func _imagem(c: Dictionary, d: Dictionary) -> void:
	if not d.has(c.get("campo", "imagem")):
		return
	var no := TextureRect.new()
	no.texture = _ler(str(d[c.get("campo", "imagem")]))
	no.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	no.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_por(no, c)


## Vai da "de" para a "ate" pelo ângulo pedido: 0 é da esquerda para a direita, 90 de cima para baixo.
func _degrade(c: Dictionary) -> void:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array(c.get("pontos", [0.0, 1.0]))
	g.colors = PackedColorArray((c.cores as Array).map(func(cor: String) -> Color: return Color.html(cor)))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.width = 640
	t.height = 360
	if c.has("centro"):
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Recorte.v2(c.centro) / TAMANHO
		t.fill_to = t.fill_from + Vector2(float(c.get("raio", 640)) / TAMANHO.x, 0)
	else:
		var para := Vector2.from_angle(deg_to_rad(float(c.get("angulo", 0))))
		t.fill_from = Vector2(0.5, 0.5) - para * 0.5
		t.fill_to = Vector2(0.5, 0.5) + para * 0.5
	var no := TextureRect.new()
	no.texture = t
	no.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_misturar(no, c)
	_por(no, c)


func _raios(c: Dictionary) -> void:
	var no := ColorRect.new()
	var m := ShaderMaterial.new()
	m.shader = RAIOS
	m.set_shader_parameter("centro", Recorte.v2(c.get("centro", [640, 360])) / TAMANHO)
	m.set_shader_parameter("cor", Color.html(c.get("cor", "#ffffff40")))
	m.set_shader_parameter("quantos", float(c.get("quantos", 14)))
	no.material = m
	_por(no, c)


## Um boneco do elenco em grande, ou uma imagem com fundo transparente, com contorno e brilho.
func _figura(c: Dictionary, quem: Variant) -> void:
	if quem == null:
		return
	var caixa := _caixa(c)
	var no := TextureRect.new()
	no.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	no.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	no.texture = _ler(quem) if quem is String else _boneco(quem, caixa.size)
	var m := ShaderMaterial.new()
	m.shader = CONTORNO
	m.set_shader_parameter("medida", caixa.size)
	for campo: String in ["contorno", "brilho"]:
		m.set_shader_parameter(campo, float(c.get(campo, 0)))
	for campo: String in ["cor_contorno", "cor_brilho"]:
		if c.has(campo):
			m.set_shader_parameter(campo, Color.html(c[campo]))
	no.material = m
	_por(no, c)


## O boneco num mundo só dele, com a mesma luz dos cenários e fundo transparente.
func _boneco(d: Dictionary, tamanho: Vector2) -> Texture2D:
	var mundo := SubViewport.new()
	mundo.size = Vector2i(tamanho * FINURA)
	mundo.own_world_3d = true
	mundo.transparent_bg = true
	mundo.msaa_3d = Viewport.MSAA_4X
	mundo.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(mundo)
	var ar := WorldEnvironment.new()
	ar.environment = Environment.new()
	ar.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	ar.environment.ambient_light_color = Color(0.86, 0.88, 1)
	ar.environment.ambient_light_energy = 0.6
	mundo.add_child(ar)
	var sol := DirectionalLight3D.new()
	sol.rotation = SOL
	sol.light_color = Color(1, 0.93, 0.82)
	sol.light_energy = 1.3
	sol.light_angular_distance = 2.5
	sol.shadow_enabled = true
	sol.shadow_bias = 0.05
	sol.shadow_normal_bias = 1.0
	sol.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sol.directional_shadow_max_distance = 24.0
	sol.directional_shadow_pancake_size = 0.0
	mundo.add_child(sol)
	var p := Personagem.new()
	p.id = d.quem
	mundo.add_child(p)
	for lado: String in d.get("segura", {}):
		p.segurar(lado, d.segura[lado] if d.segura[lado] else "")
	var nome := str(d.get("expressao", "neutro"))
	if d.has("cara"):
		# Uma cara só para a miniatura: a expressão pedida, com o que aqui se mudar.
		Cara.expressoes()["_miniatura"] = Cara.expressoes()[nome].merged(d.cara, true)
		nome = "_miniatura"
	p.mostrar(nome)
	if d.get("gesto", "pose") != "pose":
		p.gesto(d.gesto)
	if d.get("vira", false):
		p.virado = true
		p.scale.x = -1
	if not d.get("maos", true):
		p.esconder_bracos()
	p.rotation.z = deg_to_rad(float(d.get("tomba", 0)))
	var camara := CamaraCena.new()
	var altura := float(d.get("altura", 420))
	var centro := Recorte.v2(d.get("centro", [0, float(p.dados.cabeca.y)]))
	camara.position = Vector3(centro.x * Recorte.ESCALA, centro.y * Recorte.ESCALA, CamaraCena.distancia(altura))
	camara.set_process(false)
	mundo.add_child(camara)
	camara.make_current()
	return mundo.get_texture()


## Um texto curto em cima de uma tira inclinada, que cresce com ele.
func _faixa(c: Dictionary, texto: String) -> void:
	if texto == "":
		return
	var tipo := _letra(c)
	var tamanho := int(c.get("tamanho", 40))
	var folga := Recorte.v2(c.get("folga", [22, 8]))
	var largura := tipo.get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1, tamanho).x + folga.x * 2.0
	var altura := tamanho * 1.1 + folga.y * 2.0
	var inclina := float(c.get("inclina", 0))
	var tira := Polygon2D.new()
	tira.polygon = PackedVector2Array([Vector2(inclina, 0), Vector2(largura + inclina, 0), Vector2(largura, altura), Vector2(0, altura)])
	tira.color = Color.html(c.get("cor_faixa", "#c8281e"))
	tira.antialiased = true
	tira.position = Recorte.v2(c.em)
	_area.add_child(tira)
	_linha(texto, tipo, tamanho, tira.position + Vector2(inclina * 0.5 + folga.x, altura * 0.5), c)


## Cada linha do texto enche a largura da caixa, como nos cartazes. O que estiver entre * fica com a
## "cor_forte". Sem mudanças de linha no texto, o motor parte-o.
func _texto(c: Dictionary, texto: String) -> void:
	if texto == "":
		return
	var tipo := _letra(c)
	var caixa := _caixa(c)
	if c.get("maiusculas", true):
		texto = texto.to_upper()
	var linhas := texto.split("\n", false)
	if linhas.size() == 1:
		linhas = Recorte.caber(texto, tipo, caixa.size.y / float(c.get("linhas", 3)), caixa.size.x, int(c.get("linhas", 3))).linhas
	var maximo := float(c.get("maximo", 220))
	var tamanhos: Array[float] = []
	var alto := 0.0
	# Da letra só conta a altura das maiúsculas: o espaço por baixo dela não se vê.
	var cheia := _altura_da_letra(tipo)
	var entre := float(c.get("entre", 18))
	for l in linhas:
		var largura := tipo.get_string_size(l.replace("*", ""), HORIZONTAL_ALIGNMENT_LEFT, -1, 100).x
		tamanhos.append(minf(100.0 * caixa.size.x / maxf(largura, 1.0), maximo))
		alto += tamanhos[-1] * cheia
	var cabe := minf((caixa.size.y - entre * (linhas.size() - 1)) / alto, 1.0)
	var y := caixa.position.y + (caixa.size.y - alto * cabe - entre * (linhas.size() - 1)) * float(c.get("encosta", 0.5))
	# Uma palavra marcada pode passar de uma linha para a outra.
	var forte := false
	for i in linhas.size():
		var t := tamanhos[i] * cabe
		y += t * cheia * 0.5
		forte = _linha(linhas[i], tipo, roundi(t), Vector2(caixa.position.x, y), c, forte)
		y += t * cheia * 0.5 + entre


## Uma linha, com o meio das maiúsculas em "em". Devolve se acabou a meio de um texto marcado.
func _linha(texto: String, tipo: Font, tamanho: int, em: Vector2, c: Dictionary, forte := false) -> bool:
	var base := em.y + tamanho * _altura_da_letra(tipo) * 0.5
	var bocados := texto.split("*")
	# Primeiro as sombras e os contornos todos, para nenhum tapar a letra do lado.
	for passo in 2:
		var x := em.x
		var aceso := forte
		for i in bocados.size():
			if i > 0:
				aceso = not aceso
			if bocados[i] == "":
				continue
			var l := Label.new()
			l.text = bocados[i]
			var s := LabelSettings.new()
			s.font = tipo
			s.font_size = tamanho
			s.font_color = Color.html(c.get("cor_forte" if aceso and c.has("cor_forte") else "cor", "#ffffff"))
			if passo == 0:
				s.font_color = Color.html(c.get("cor_contorno", "#000000"))
				s.outline_color = s.font_color
				s.outline_size = int(c.get("contorno", 0)) * 2
				if c.has("sombra"):
					s.shadow_offset = Recorte.v2(c.sombra)
					s.shadow_color = Color.html(c.get("cor_sombra", "#00000099"))
					s.shadow_size = s.outline_size
			l.label_settings = s
			l.position = Vector2(x, base - tipo.get_ascent(tamanho))
			if passo == 1 or c.get("contorno", 0) > 0 or c.has("sombra"):
				_area.add_child(l)
			else:
				l.free()
			x += tipo.get_string_size(bocados[i], HORIZONTAL_ALIGNMENT_LEFT, -1, tamanho).x
	return forte != (bocados.size() % 2 == 0)


func _moldura(c: Dictionary) -> void:
	var no := Panel.new()
	var s := StyleBoxFlat.new()
	s.draw_center = false
	s.set_border_width_all(int(c.get("largura", 10)))
	s.border_color = Color.html(c.get("cor", "#ffffff"))
	no.add_theme_stylebox_override("panel", s)
	_por(no, c)


# --- Apoio ------------------------------------------------------------------

func _texto_de(c: Dictionary, d: Dictionary) -> String:
	var campo: Variant = d.get(c.get("campo", "texto"), c.get("omissao", ""))
	var t: Variant = Recorte.da_lingua(campo, _lingua) if campo is Dictionary else campo
	return str(t) if t != null else ""


func _letra(c: Dictionary) -> Font:
	return load(Serie.caminho("miniatura", c.letra)) if c.has("letra") else Recorte.TIPO


## A altura das maiúsculas, em partes do tamanho da letra.
static func _altura_da_letra(tipo: Font) -> float:
	var servidor := TextServerManager.get_primary_interface()
	var rid: RID = tipo.get_rids()[0]
	var t := Vector2i(200, 0)
	var qual := servidor.font_get_glyph_index(rid, 200, "H".unicode_at(0), 0)
	servidor.font_render_glyph(rid, t, qual)
	return -servidor.font_get_glyph_offset(rid, t, qual).y / 200.0


static func _caixa(c: Dictionary) -> Rect2:
	var q: Array = c.get("caixa", [0, 0, TAMANHO.x, TAMANHO.y])
	return Rect2(q[0], q[1], q[2], q[3])


func _por(no: Control, c: Dictionary) -> void:
	_area.add_child(no)
	no.position = _caixa(c).position
	no.size = _caixa(c).size


static func _misturar(no: CanvasItem, c: Dictionary) -> void:
	var modos := {"multiplicar": CanvasItemMaterial.BLEND_MODE_MUL, "somar": CanvasItemMaterial.BLEND_MODE_ADD}
	if modos.has(c.get("mistura", "")):
		var m := CanvasItemMaterial.new()
		m.blend_mode = modos[c.mistura]
		no.material = m


## Lê sem passar pela importação do Godot, para servir logo depois de se pôr o ficheiro na pasta.
func _ler(nome: String) -> Texture2D:
	var i := Image.load_from_file(ProjectSettings.globalize_path(_pasta.path_join(nome)))
	return ImageTexture.create_from_image(i) if i else null
