class_name Quadro
extends CanvasLayer
## O ecrã das frases: à esquerda a fotografia de uma pessoa, com o nome e quem foi; à direita, em
## grande, o que ela disse, com a data e a ocasião. Ao alto, a fotografia fica em cima.
##
## O aspecto está em "quadro", no serie.json do canal. A pessoa e as fotografias estão em "quadro", no
## guiao.json, e cada fala traz o que muda. Ver motor/quadro/LEIAME.md.

## As medidas são para um ecrã com esta altura, ou com esta largura se estiver ao alto.
const LADO := 1080.0
const COLUNA := 610.0
const FOTO := 740.0
const FOTO_AO_ALTO := 800.0
## O fundo de um vídeo ao alto fica livre, que é onde as aplicações põem os botões.
const FUNDO_AO_ALTO := 330.0
## Onde fica o meio da cara na fotografia, e que parte da altura ocupa, para ser igual em todas.
const CARA_EM := Vector2(0.5, 0.43)
const CARA_ALTO := 0.37
const LETRA := 200.0
const ENTRE := 0.96
## Quanto a fotografia se aproxima, devagar, e em quantos segundos.
const APROXIMA := 1.07
const DEMORA := 30.0
const DA_PESSOA := ["segundos", "pensar", "nome", "anos", "descricao", "cor", "cor_realce", "cor_anos", "fotos"]
const DA_FALA := ["foto", "texto", "realce", "quando", "ocasiao"]

var _pasta := ""
var _lingua := ""
var _pessoa := {}
var _molde := {}
var _foto := ""
var _imagens := {}
var _tipos := {}
var _ao_alto := false
var _passa: Tween
## O que está no ecrã foi posto à pressa por quem saltou para o meio, e ninguém o deve ver a sair.
var _de_salto := false

var _area := Control.new()
var _fundo := ColorRect.new()
var _coluna := ColorRect.new()
var _janela := Control.new()
var _retrato: TextureRect
var _nome := Label.new()
var _anos := Label.new()
var _descricao := Label.new()
var _frase := Control.new()


func _init() -> void:
	layer = 0
	hide()
	_coluna.color = Color("#161412")
	_janela.clip_contents = true
	add_child(_fundo)
	add_child(_area)
	_area.add_child(_coluna)
	_area.add_child(_janela)
	for l: Label in [_nome, _anos, _descricao]:
		_area.add_child(l)
	_area.add_child(_frase)


func usar(pessoa: Dictionary, pasta: String, lingua: String) -> void:
	_pessoa = pessoa
	_pasta = pasta
	_lingua = lingua
	_molde = Serie.dado("quadro", {})


func _exit_tree() -> void:
	_por_3d(true)


## O que está por trás não se vê: sem o desenhar, grava-se muito mais depressa.
func _por_3d(sim: bool) -> void:
	get_viewport().disable_3d = not sim


func tirar() -> void:
	if visible:
		hide()
		_por_3d(true)


## Passa para outra frase. "ja" é sem passagem, para quem salta para o meio do episódio.
func mostrar(d: Dictionary, dito: String, ja := false) -> void:
	var estava := visible
	show()
	_por_3d(false)
	if not estava:
		_montar()
	if _passa:
		_passa.kill()
	if d.has("foto") and (d.foto != _foto or not estava):
		_foto = d.foto
		_trocar_foto(ja or _de_salto or not estava)
	var nova := _escrever(d, _da_lingua(d.get("texto", dito)))
	var antes := _frase
	_frase = nova
	_area.add_child(nova)
	if _de_salto:
		antes.hide()
	_de_salto = ja
	if ja:
		antes.queue_free()
		return
	_passa = create_tween()
	_passa.tween_property(antes, "modulate:a", 0.0, 0.35)
	_passa.tween_callback(antes.queue_free)
	# As linhas entram uma a seguir à outra, e a data no fim.
	for i in nova.get_child_count():
		var linha: Control = nova.get_child(i)
		var casa := linha.position
		linha.modulate.a = 0.0
		linha.position.x += 36.0
		var t := _passa.parallel() if i > 0 else _passa
		var espera := 0.14 * i
		t.tween_property(linha, "modulate:a", 1.0, 0.5).set_delay(espera)
		_passa.parallel().tween_property(linha, "position", casa, 0.7).set_delay(espera).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


## Quantos segundos fica cada frase no ecrã. Uma voz mais comprida do que isto vai até ao fim.
func dura(voz: float) -> float:
	return dura_de(_pessoa, voz)


static func segundos_de(pessoa: Dictionary) -> float:
	return float(pessoa.get("segundos", Serie.dado("quadro", {}).get("segundos", 8.0)))


## Quanto dura uma frase cuja voz dura "voz" (0 sem voz): "segundos" ao todo, e nunca menos de
## "pensar" depois de a voz acabar, para dar tempo de pensar nela.
static func dura_de(pessoa: Dictionary, voz: float) -> float:
	var pensar := float(pessoa.get("pensar", Serie.dado("quadro", {}).get("pensar", 0.0)))
	return maxf(voz + pensar if voz > 0.0 else 0.0, segundos_de(pessoa))


# --- Erros ------------------------------------------------------------------

## O que está mal na pessoa e nas fotografias do guião.
static func erros_da_pessoa(pessoa: Dictionary, pasta: String) -> PackedStringArray:
	var saida := PackedStringArray()
	for campo: String in pessoa:
		if not campo in DA_PESSOA:
			saida.append("campo desconhecido \"%s\"" % campo)
	for nome: String in pessoa.get("fotos", {}):
		var f: Dictionary = pessoa.fotos[nome]
		if not FileAccess.file_exists(pasta.path_join(str(f.get("ficheiro", "")))):
			saida.append("não há a fotografia \"%s\"" % f.get("ficheiro", ""))
		if not f.get("cara") is Array or f.cara.size() != 3 or float(f.cara[2]) <= 0.0:
			saida.append("a fotografia \"%s\" precisa de \"cara\": [x, y, altura]" % nome)
	var molde: Dictionary = Serie.dado("quadro", {})
	for campo: String in ["letra", "letra_texto"]:
		if molde.has(campo) and not ResourceLoader.exists(Serie.caminho("quadro", molde[campo])):
			saida.append("o canal pede a letra \"%s\", que não existe" % molde[campo])
	return saida


## O que está mal numa fala. "dito" é o texto dela na língua que se vai passar.
static func erros(d: Dictionary, pessoa: Dictionary, dito: String, lingua: String) -> PackedStringArray:
	var saida := PackedStringArray()
	for campo: String in d:
		if not campo in DA_FALA:
			saida.append("quadro: campo desconhecido \"%s\"" % campo)
	if d.has("foto") and not pessoa.get("fotos", {}).has(d.foto):
		saida.append("quadro: não há a foto \"%s\" em \"fotos\"" % d.foto)
	var texto := str(Recorte.da_lingua(d.texto, lingua)) if d.has("texto") else dito
	var realce: Dictionary = d.get("realce", {})
	if realce.has(lingua) and not VozDoBoneco.sem_etiquetas(texto).contains(realce[lingua]):
		saida.append("quadro: o realce \"%s\" não está na frase" % realce[lingua])
	return saida


# --- Desenho ----------------------------------------------------------------

func _montar() -> void:
	var ecra := get_viewport().get_visible_rect().size
	_ao_alto = ecra.y > ecra.x
	var s := (ecra.x if _ao_alto else ecra.y) / LADO
	_area.scale = Vector2.ONE * s
	_area.size = ecra / s
	_fundo.size = ecra
	_fundo.color = Color.html(_pessoa.get("cor", "#a81f1c"))
	var foto := Vector2(_area.size.x, FOTO_AO_ALTO) if _ao_alto else Vector2(COLUNA, FOTO)
	_coluna.size = Vector2(_area.size.x, FOTO_AO_ALTO + 190.0) if _ao_alto else Vector2(COLUNA, _area.size.y)
	_janela.size = foto
	var x := 64.0 if _ao_alto else 56.0
	var y := foto.y + (18.0 if _ao_alto else 36.0)
	var largo := foto.x - x - 40.0
	var nome := _da_lingua(_pessoa.get("nome", ""))
	var c := Recorte.caber(nome, _tipo("letra"), 82.0, largo, 1)
	y += _por(_nome, nome, _tipo("letra"), c.tamanho, Color("#f6f1e6"), Vector2(x, y), largo)
	_por(_anos, _da_lingua(_pessoa.get("anos", "")), _tipo("letra_texto", 700), 29, Color.html(_pessoa.get("cor_anos", "#ef8a80")), Vector2(x, y + 2.0), largo)
	if _ao_alto:
		# Cabe tudo em duas linhas: as datas ficam ao lado do que a pessoa foi.
		x += _largura(_anos.text, _tipo("letra_texto", 700), 29) + 24.0
		largo = foto.x - x - 40.0
		y -= 42.0
	_por(_descricao, "\n".join(Recorte.caber(_da_lingua(_pessoa.get("descricao", "")), _tipo("letra_texto"), 29.0, largo, 1 if _ao_alto else 4).linhas),
		_tipo("letra_texto"), 29, Color("#d9d2c5"), Vector2(x, y + 44.0), largo)


func _escrever(d: Dictionary, texto: String) -> Control:
	var folha := Control.new()
	var em := Rect2(64.0, _coluna.size.y + 50.0, _area.size.x - 128.0, _area.size.y - _coluna.size.y - 50.0 - FUNDO_AO_ALTO) if _ao_alto \
		else Rect2(COLUNA + 100.0, 60.0, _area.size.x - COLUNA - 180.0, _area.size.y - 120.0)
	var fonte := PackedStringArray([_da_lingua(d.get("quando", "")), _da_lingua(d.get("ocasiao", ""))])
	var por_baixo := PackedStringArray()
	var rodape := 32.0
	for i in 2:
		por_baixo.append("\n".join(Recorte.caber(fonte[i], _tipo("letra_texto", 700 if i == 0 else 400), rodape, em.size.x, 2).linhas) if fonte[i] != "" else "")
	var alto_da_fonte := 0.0
	for t in por_baixo:
		alto_da_fonte += 45.0 * t.split("\n").size() if t != "" else 0.0
	# A letra é a maior que deixa a frase caber na altura toda.
	var tipo := _tipo("letra")
	var folga := 48.0 if alto_da_fonte > 0.0 else 0.0
	var letra := LETRA if not _ao_alto else LETRA * 0.8
	var linhas := PackedStringArray()
	while true:
		var c := Recorte.caber(texto, tipo, letra, em.size.x, 12)
		linhas = c.linhas
		letra = c.tamanho
		if linhas.size() * letra * ENTRE + folga + alto_da_fonte <= em.size.y or letra < 30.0:
			break
		letra -= 4.0
	var y := em.position.y
	if not _ao_alto:
		y += (em.size.y - linhas.size() * letra * ENTRE - folga - alto_da_fonte) * 0.5
	var realce := _da_lingua(d.get("realce", ""))
	var de := texto.rfind(realce) if realce != "" else -1
	var ate := de + realce.length()
	var passou := 0
	for l in linhas:
		var linha := Control.new()
		linha.position = Vector2(em.position.x, y)
		folha.add_child(linha)
		var a := clampi(de - passou, 0, l.length()) if de >= 0 else l.length()
		var b := clampi(ate - passou, 0, l.length()) if de >= 0 else l.length()
		var x := 0.0
		for bocado: Array in [[l.left(a), false], [l.substr(a, b - a), true], [l.substr(b), false]]:
			if bocado[0] != "":
				_por(_filho(linha), bocado[0], tipo, letra, Color.html(_pessoa.get("cor_realce", "#ffc94a")) if bocado[1] else Color("#f6f1e6"), Vector2(x, 0), 0.0)
				x += _largura(bocado[0], tipo, letra)
		passou += l.length() + 1
		y += letra * ENTRE
	y += folga
	for i in 2:
		if por_baixo[i] != "":
			_por(_filho(folha), por_baixo[i], _tipo("letra_texto", 700 if i == 0 else 400), rodape, Color("#f6f1e6"), Vector2(em.position.x, y), 0.0)
			y += 45.0 * por_baixo[i].split("\n").size()
	return folha


func _filho(de: Node) -> Label:
	var l := Label.new()
	de.add_child(l)
	return l


## Escreve numa etiqueta e diz que altura ocupa.
func _por(l: Label, texto: String, tipo: Font, tamanho: float, cor: Color, em: Vector2, largo: float) -> float:
	var s := LabelSettings.new()
	s.font = tipo
	s.font_size = floori(tamanho)
	s.font_color = cor
	s.line_spacing = 0.0
	l.label_settings = s
	l.text = texto
	l.position = em
	l.size = Vector2(largo, 0)
	return tipo.get_height(s.font_size) * maxi(texto.split("\n").size(), 1)


static func _largura(texto: String, tipo: Font, tamanho: float) -> float:
	return tipo.get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1, floori(tamanho)).x


func _tipo(campo: String, peso := 400) -> Font:
	var chave := "%s %d" % [campo, peso]
	if not _tipos.has(chave):
		# Uma letra de peso variável abre no mais fino; numa de peso fixo, isto não muda nada.
		var tipo := FontVariation.new()
		tipo.base_font = load(Serie.caminho("quadro", _molde[campo])) if _molde.has(campo) else Recorte.TIPO
		tipo.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): peso}
		_tipos[chave] = tipo
	return _tipos[chave]


func _da_lingua(v: Variant) -> String:
	var t: Variant = Recorte.da_lingua(v, _lingua) if v is Dictionary else v
	return VozDoBoneco.sem_etiquetas(str(t)) if t != null else ""


# --- Fotografia -------------------------------------------------------------

func _trocar_foto(ja: bool) -> void:
	var antes := _retrato
	_retrato = TextureRect.new()
	_retrato.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_retrato.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var f: Dictionary = _pessoa.fotos[_foto]
	_retrato.texture = _ler(str(f.ficheiro))
	_janela.add_child(_retrato)
	_enquadrar(_retrato, f.cara)
	# A aproximação é dela, e sai com ela.
	_retrato.create_tween().tween_property(_retrato, "scale", Vector2.ONE * APROXIMA, DEMORA)
	if antes == null:
		return
	if ja:
		antes.queue_free()
		return
	_retrato.modulate.a = 0.0
	var t := _retrato.create_tween()
	t.tween_property(_retrato, "modulate:a", 1.0, 1.1).set_trans(Tween.TRANS_SINE)
	t.tween_callback(antes.queue_free)


## Põe a cara sempre no mesmo sítio e do mesmo tamanho, sem deixar bordas à vista.
func _enquadrar(no: TextureRect, cara: Array) -> void:
	var folha := no.texture.get_size()
	var s := maxf(CARA_ALTO * _janela.size.y / (float(cara[2]) * folha.y), maxf(_janela.size.x / folha.x, _janela.size.y / folha.y))
	no.size = folha * s
	var meio := Vector2(float(cara[0]), float(cara[1])) * no.size
	no.position = (CARA_EM * _janela.size - meio).clamp(_janela.size - no.size, Vector2.ZERO)
	no.pivot_offset = CARA_EM * _janela.size - no.position


## Lê sem passar pela importação do Godot, para servir logo depois de se pôr o ficheiro na pasta.
func _ler(nome: String) -> Texture2D:
	if not _imagens.has(nome):
		var i := Image.load_from_file(ProjectSettings.globalize_path(_pasta.path_join(nome)))
		if i == null:
			return PlaceholderTexture2D.new()
		i.generate_mipmaps()
		_imagens[nome] = ImageTexture.create_from_image(i)
	return _imagens[nome]
