class_name Menu
extends Control
## O menu inicial: escolhe-se o episódio e o que fazer com ele. Esc volta aqui de qualquer lado.
##
## Com mais de um canal, escolhe-se primeiro o canal. No assets/serie.json, "menu" junta botões com
## outras cenas: [{"nome": "Personagens", "cena": "ferramentas/elenco/elenco.tscn"}].

const EPISODIO := "../episodio/episodio.tscn"
const EDITOR := "../editor/editor.tscn"
const GRAVAR := "../gravar/gravar.tscn"
const PRETO := Color("#17131f")
const AMARELO := Color("#f2c23c")
const CREME := Color("#fff3dc")
const DO_PRINCIPIO := "Do princípio"

## Se se passou pelo menu. Quem abre uma cena com F6 não volta para um menu que não viu.
static var aberto := false
static var _legendas := true
static var _lingua := ""

var _guiao := {}
var _fundo := SubViewport.new()
var _canal := OptionButton.new()
var _linha_do_canal := HBoxContainer.new()
var _episodio := OptionButton.new()
var _cena := OptionButton.new()
var _linguas := OptionButton.new()
var _titulo := Label.new()
var _coluna := VBoxContainer.new()
var _aviso := Label.new()


static func voltar(arvore: SceneTree) -> void:
	arvore.paused = false
	arvore.change_scene_to_file((Menu as Script).resource_path.get_base_dir().path_join("menu.tscn"))


## Um botão para as outras cenas porem no canto. Null se não se veio do menu.
static func botao_de_voltar() -> Button:
	if not aberto:
		return null
	var b := Button.new()
	b.text = "‹ Menu"
	b.tooltip_text = "Voltar ao menu (Esc)"
	b.focus_mode = Control.FOCUS_NONE
	return b


func _ready() -> void:
	aberto = true
	_arrumar_janela()
	Serie.usar(Serie.CONTEUDO)
	_desenhar()
	var escolhida := Serie.episodio()
	for c in Serie.canais():
		_canal.add_item(Serie.nome_do_canal(c))
		_canal.set_item_metadata(_canal.item_count - 1, c)
		if c == Serie.canal_de(escolhida):
			_canal.select(_canal.item_count - 1)
	# Com vários canais, o nome já está na lista, e o título só tirava espaço aos botões.
	_linha_do_canal.visible = _canal.item_count > 1
	_titulo.visible = not _linha_do_canal.visible
	_listar(escolhida)


func _mudar_de_canal(i: int) -> void:
	_listar(Serie.primeiro(_canal.get_item_metadata(i)))


## Os episódios do canal escolhido. Sem nenhum, mostra-se o exemplo que vem com o motor.
func _listar(escolhida: String) -> void:
	var canal: String = _canal.get_selected_metadata() if _canal.item_count > 0 else Serie.CONTEUDO
	var lista := Serie.episodios(canal)
	_aviso.visible = lista.is_empty()
	if lista.is_empty():
		lista.append(Serie.exemplo())
		_aviso.text = "Ainda não há episódios em %s. Este é o exemplo que vem com o motor. Em motor/LEIAME.md está como se junta conteúdo." % canal
	_episodio.clear()
	for p in lista:
		_episodio.add_item(_nome(p))
		_episodio.set_item_metadata(_episodio.item_count - 1, p)
		if p == escolhida:
			_episodio.select(_episodio.item_count - 1)
	_escolher(_episodio.selected)


## O editor e o gravador mudam a janela. Aqui volta ao que o projecto manda.
func _arrumar_janela() -> void:
	var janela := get_window()
	janela.content_scale_mode = {"canvas_items": Window.CONTENT_SCALE_MODE_CANVAS_ITEMS, "viewport": Window.CONTENT_SCALE_MODE_VIEWPORT}.get(
		ProjectSettings.get_setting("display/window/stretch/mode"), Window.CONTENT_SCALE_MODE_DISABLED)
	janela.content_scale_factor = 1.0
	get_tree().auto_accept_quit = true
	OS.low_processor_usage_mode = false


func _nome(pasta: String) -> String:
	var titulo: Variant = Recorte.da_lingua(Recorte.ler_json(pasta.path_join("guiao.json")).get("titulo", {}), "pt-PT")
	return str(titulo) if titulo else pasta.get_file()


func _escolher(i: int) -> void:
	var pasta: String = _episodio.get_item_metadata(i)
	Serie.escolhido = pasta
	Serie.usar(pasta)
	_guiao = Recorte.ler_json(pasta.path_join("guiao.json"))
	_titulo.text = Serie.nome_do_canal(Serie.exemplo()) if _canal.item_count == 0 else _canal.get_item_text(_canal.selected)
	_cena.clear()
	_cena.add_item(DO_PRINCIPIO)
	# Uma língua a meio da tradução só se vê no editor.
	var linguas := Serie.linguas(_guiao).filter(func(l: String) -> bool: return Serie.faltam_falas(_guiao, l) == 0)
	for p: Dictionary in _guiao.get("partes", []):
		_cena.add_item(str(p.get("titulo", p.nome)))
		_cena.set_item_metadata(_cena.item_count - 1, p.nome + ":1")
	_linguas.clear()
	for l: String in linguas:
		_linguas.add_item(l)
		if l == (_lingua if _lingua in linguas else Serie.lingua()):
			_linguas.select(_linguas.item_count - 1)
	_linguas.visible = linguas.size() > 1
	_por_fundo(pasta)


## Atrás do menu está o episódio, na fala da miniatura, sem som nem letras.
func _por_fundo(pasta: String) -> void:
	for f in _fundo.get_children():
		_fundo.remove_child(f)
		f.queue_free()
	var onde := str(_guiao.get("miniatura", {}).get("fala", ""))
	var copia := _guiao.duplicate(true)
	for p: Dictionary in copia.get("partes", []):
		for i: int in p.falas.size():
			var f: Dictionary = p.falas[i]
			if onde == "" and f.has("personagem"):
				onde = "%s:%d" % [p.nome, i + 1]
			if onde == "%s:%d" % [p.nome, i + 1]:
				for campo: String in ["som", "ambiente", "oraculo", "cortes", "transicao", "cartao"]:
					f.erase(campo)
				f["plano"] = "geral"
				for l: String in f.get("vozes", {}):
					f.vozes[l].erase("audio")
	if onde == "":
		return
	var e: Episodio = _cena_do_motor(EPISODIO).instantiate()
	e.pasta = pasta
	e.guiao_dado = copia
	e.fala = onde
	e.ate = onde
	e.legendas = false
	e.com_generico = false
	e.ficar = true
	_fundo.add_child(e)


func _ver() -> void:
	_lingua = _linguas.get_item_text(_linguas.selected) if _linguas.item_count > 0 else ""
	var de: Variant = _cena.get_item_metadata(_cena.selected)
	Episodio.preparar({"pasta": Serie.escolhido, "lingua": _lingua, "legendas": _legendas, "fala": de if de else ""})
	_abrir(EPISODIO)


func _abrir(cena: String) -> void:
	get_tree().change_scene_to_packed(_cena_do_motor(cena))


func _cena_do_motor(relativa: String) -> PackedScene:
	return load((get_script() as Script).resource_path.get_base_dir().path_join(relativa).simplify_path())


# --- Aspecto ----------------------------------------------------------------

func _desenhar() -> void:
	var imagem := SubViewportContainer.new()
	imagem.stretch = true
	imagem.mouse_filter = MOUSE_FILTER_IGNORE
	imagem.set_anchors_preset(PRESET_FULL_RECT)
	imagem.add_child(_fundo)
	add_child(imagem)
	var painel := PanelContainer.new()
	painel.add_theme_stylebox_override("panel", _caixa(Color(CREME, 0.95), 5, 18, 22))
	painel.set_anchors_preset(PRESET_CENTER_LEFT)
	painel.grow_vertical = GROW_DIRECTION_BOTH
	painel.offset_left = 36
	painel.theme = _tema()
	add_child(painel)
	_coluna.custom_minimum_size.x = 330
	_coluna.add_theme_constant_override("separation", 9)
	painel.add_child(_coluna)

	_titulo.add_theme_font_override("font", Recorte.TIPO)
	_titulo.add_theme_font_size_override("font_size", 36)
	_titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_coluna.add_child(_titulo)
	_linha_do_canal.add_theme_constant_override("separation", 12)
	var diz := Label.new()
	diz.text = "Canal"
	_linha_do_canal.add_child(diz)
	_canal.size_flags_horizontal = SIZE_EXPAND_FILL
	_linha_do_canal.add_child(_canal)
	_canal.item_selected.connect(_mudar_de_canal)
	_coluna.add_child(_linha_do_canal)
	_por_escolha("Episódio", _episodio)
	_aviso.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_aviso.add_theme_font_size_override("font_size", 14)
	_coluna.add_child(_aviso)
	_por_escolha("Começar em", _cena)
	_episodio.item_selected.connect(_escolher)
	var legendas := CheckBox.new()
	legendas.text = "Com legendas"
	legendas.button_pressed = _legendas
	legendas.toggled.connect(func(sim: bool) -> void: _legendas = sim)
	legendas.size_flags_horizontal = SIZE_EXPAND_FILL
	var linha := HBoxContainer.new()
	linha.add_child(legendas)
	linha.add_child(_linguas)
	_coluna.add_child(linha)
	_por_som()

	var ver := _botao("Ver o episódio", _ver, Color("#e2453a"), 60)
	ver.add_theme_font_size_override("font_size", 24)
	ver.grab_focus.call_deferred()
	_botao("Editar", _abrir.bind(EDITOR))
	_botao("Gravar o vídeo", _abrir.bind(GRAVAR))
	for d: Dictionary in Serie.dado("menu", []):
		_botao(d.nome, func() -> void: get_tree().change_scene_to_file("res://".path_join(d.cena)))
	_botao("Sair", func() -> void: get_tree().quit(), CREME)


## O volume da música a ver o episódio. Os do vídeo estão no ecrã de gravar.
func _por_som() -> void:
	var nivel := Audicao.ler()
	var linha := HBoxContainer.new()
	linha.add_theme_constant_override("separation", 10)
	var ligado := CheckBox.new()
	ligado.text = "Música"
	ligado.tooltip_text = "Liga e desliga a música quando se vê o episódio neste computador"
	ligado.button_pressed = nivel.musica_ligada
	linha.add_child(ligado)
	var barra := HSlider.new()
	barra.step = 5
	barra.value = nivel.musica
	barra.editable = nivel.musica_ligada
	barra.size_flags_horizontal = SIZE_EXPAND_FILL
	barra.size_flags_vertical = SIZE_SHRINK_CENTER
	linha.add_child(barra)
	var diz := Label.new()
	diz.custom_minimum_size.x = 54
	diz.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	diz.text = "%d %%" % nivel.musica
	linha.add_child(diz)
	var mudou := func() -> void:
		barra.editable = ligado.button_pressed
		diz.text = "%d %%" % barra.value
		Audicao.guardar({"musica": barra.value, "musica_ligada": ligado.button_pressed})
	ligado.toggled.connect(func(_sim: bool) -> void: mudou.call())
	barra.value_changed.connect(func(_valor: float) -> void: mudou.call())
	_coluna.add_child(linha)
	var nota := Label.new()
	nota.text = "Só para ouvir aqui. Não muda o vídeo gravado."
	nota.add_theme_font_size_override("font_size", 13)
	_coluna.add_child(nota)


func _por_escolha(nome: String, lista: OptionButton) -> void:
	var l := Label.new()
	l.text = nome
	l.add_theme_font_size_override("font_size", 14)
	_coluna.add_child(l)
	lista.clip_text = true
	lista.fit_to_longest_item = false
	_coluna.add_child(lista)


func _botao(texto: String, faz: Callable, cor := AMARELO, altura := 44) -> Button:
	var b := Button.new()
	b.text = texto
	b.custom_minimum_size.y = altura
	for estado: Array in [["normal", cor], ["hover", cor.lightened(0.25)], ["pressed", cor.darkened(0.15)]]:
		b.add_theme_stylebox_override(estado[0], _caixa(estado[1], 4, 12, 8))
	if cor.get_luminance() < 0.4:
		for nome: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			b.add_theme_color_override(nome, Color.WHITE)
	b.pressed.connect(faz)
	_coluna.add_child(b)
	return b


func _tema() -> Theme:
	var t := Theme.new()
	t.default_font_size = 18
	for tipo: String in ["Label", "Button", "OptionButton", "CheckBox"]:
		for nome: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
			t.set_color(nome, tipo, PRETO)
	t.set_font_size("font_size", "OptionButton", 15)
	t.set_color("checkbox_unchecked_color", "CheckBox", PRETO)
	t.set_color("checkbox_checked_color", "CheckBox", PRETO)
	t.set_color("arrow", "OptionButton", PRETO)
	for estado: String in ["normal", "hover", "pressed"]:
		t.set_stylebox(estado, "OptionButton", _caixa(Color.WHITE, 3, 9, 7))
	t.set_stylebox("slider", "HSlider", _caixa(Color(PRETO, 0.35), 0, 4, 4))
	for estado: String in ["grabber_area", "grabber_area_highlight"]:
		t.set_stylebox(estado, "HSlider", _caixa(PRETO, 0, 4, 4))
	var foco := _caixa(Color.TRANSPARENT, 3, 14, 0)
	foco.border_color = Color("#3f7fd0")
	foco.set_expand_margin_all(4)
	t.set_stylebox("focus", "Button", foco)
	t.set_stylebox("focus", "OptionButton", foco)
	return t


static func _caixa(cor: Color, borda: int, canto: int, margem: int) -> StyleBoxFlat:
	var c := StyleBoxFlat.new()
	c.bg_color = cor
	c.border_color = PRETO
	c.set_border_width_all(borda)
	c.set_corner_radius_all(canto)
	c.set_content_margin_all(margem)
	return c
