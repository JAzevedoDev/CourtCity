class_name Gravar
extends Control
## Grava tudo o que é preciso para publicar, com um botão: cada língua, deitado e ao alto,
## legendas e miniatura. Os volumes acertam-se aqui, a ouvir um excerto. Abre-se com F6. Sem janela, para deixar a gravar:
##   godot --path . motor/gravar/gravar.tscn -- ja [pasta=res://…] [altura=720] [linguas=en,pt-PT]
##
## "so=short,miniatura" grava só o que começar por esses nomes.
##
## Cada vídeo é gravado por outro Godot, um de cada vez, para a janela não ficar presa.

const DESTINO := "gravacoes"
const MEDIDAS := "res://override.cfg"
const MARCA := "; posto por motor/gravar enquanto grava"
const GUARDADO := "res://override.cfg.guardado"
const ALTURAS := [720, 1080, 1440]
## Qualidade das imagens do AVI, de 0 a 1. O valor de origem do Godot, 0.75, deixa manchas nas cores
## lisas. Com ffmpeg o AVI é só de passagem e pode ser enorme: em 6 minutos, uns 6 GB a 1080p e 9 GB a 1440p.
const QUALIDADE := 0.95
## Sem ffmpeg, o AVI é o vídeo final e tem de caber em LIMITE_AVI. Até 1080p, e acima disso.
const QUALIDADE_SEM_FFMPEG := [0.85, 0.75]
## Acima disto, o AVI do Godot fica com o índice estragado e só o ffmpeg o lê até ao fim.
const LIMITE_AVI := 4 * 1024 * 1024 * 1024
## Com menos do que isto livre no disco, pára-se de gravar.
const DISCO_MINIMO := 1024 * 1024 * 1024
const VOLUMES := {"total": "Total", "vozes": "Vozes", "fundos": "Música e fundos", "sons": "Efeitos"}

var _pasta: OptionButton
var _altura: OptionButton
var _linguas: HBoxContainer
var _deitado: CheckBox
var _shorts: CheckBox
var _miniatura: CheckBox
var _queimar: CheckBox
## Nome em VOLUMES -> controlo deslizante.
var _volumes := {}
var _de_onde: OptionButton
var _ouvir: Button
var _ecra: SubViewport
var _excerto: Episodio
var _botao: Button
## Volta ao menu. A gravar não se pode, que se perdia o vídeo.
var _menu: Button
var _diz: Label
var _barra: ProgressBar
var _fila: Array[Dictionary] = []
var _feitas := 0
## Quando começou a gravação, em milissegundos.
var _comecou := 0
var _processo := -1
var _saida := ""
var _falhas := PackedStringArray()
var _sozinho := false
var _pus_medidas := false
var _ffmpeg := ""
## Porque falhou o último vídeo, se se souber.
var _razao := ""


func _ready() -> void:
	OS.low_processor_usage_mode = true
	# Se da última vez o Godot fechou a meio, as medidas ainda lá estão.
	_pus_medidas = FileAccess.get_file_as_string(MEDIDAS).begins_with(MARCA) if FileAccess.file_exists(MEDIDAS) else false
	_tirar_medidas()
	_desenhar()
	_ffmpeg = "ffmpeg" if OS.execute("ffmpeg", ["-version"]) == 0 else ""
	var escolhida := Serie.episodio()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("pasta="):
			escolhida = arg.trim_prefix("pasta=")
		elif arg.begins_with("altura="):
			_altura.add_item(arg.trim_prefix("altura=") + "p")
			_altura.select(_altura.item_count - 1)
	Serie.encher(_pasta, escolhida)
	_mudou()
	if "ja" in OS.get_cmdline_user_args():
		_sozinho = true
		_gravar()


func _guiao() -> Dictionary:
	return Recorte.ler_json(_pasta.get_item_text(_pasta.selected).path_join("guiao.json"))


## Mostra as línguas do guião. As que ainda não têm as falas todas não se podem gravar.
func _mudou() -> void:
	for f in _linguas.get_children():
		_linguas.remove_child(f)
		f.queue_free()
	var guiao := _guiao()
	Serie.usar(_pasta.get_item_text(_pasta.selected))
	var prontas: Array[String] = []
	for l in Serie.linguas(guiao):
		var c := CheckBox.new()
		var falas := Serie.faltam_falas(guiao, l)
		var letreiros := Serie.faltam_letreiros(guiao, l)
		c.text = l
		if falas > 0:
			c.text += " (faltam %d falas)" % falas
		elif letreiros > 0:
			c.text += " (faltam %d letreiros)" % letreiros
			c.tooltip_text = "Pode gravar-se, mas esses textos aparecem noutra língua."
		c.disabled = falas > 0
		c.button_pressed = false
		if falas == 0 and letreiros == 0:
			prontas.append(l)
		c.set_meta("lingua", l)
		_linguas.add_child(c)
	var marcadas := _de_origem(prontas)
	for c: CheckBox in _linguas.get_children():
		c.button_pressed = c.get_meta("lingua") in marcadas
	_calar()
	_por_niveis(Mistura.ler(_pasta.get_item_text(_pasta.selected)))
	_de_onde.clear()
	for parte: Dictionary in guiao.get("partes", []):
		_de_onde.add_item(str(parte.get("titulo", parte.nome)))
		_de_onde.set_item_metadata(_de_onde.item_count - 1, parte.nome + ":1")
	var n: int = guiao.get("shorts", []).size()
	_shorts.text = "Ao alto, para Shorts (%s)" % ("%d bocados" % n if n > 0 else "o episódio inteiro")


## As línguas que vêm marcadas: as de "linguas=" na linha de comandos ou as de "gravar" no serie.json.
## Se nenhuma estiver pronta, a primeira que estiver, que é a principal do canal.
func _de_origem(prontas: Array[String]) -> Array:
	var pedidas: Array = Serie.dado("gravar", prontas)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("linguas="):
			pedidas = Array(arg.trim_prefix("linguas=").split(","))
	var saida := prontas.filter(func(l: String) -> bool: return l in pedidas)
	return saida if not saida.is_empty() else prontas.slice(0, 1)


func _gravar() -> void:
	if _processo > 0:
		OS.kill(_processo)
		_processo = -1
		_fila.clear()
		_acabar("Parado.")
		return
	_calar()
	var pasta := _pasta.get_item_text(_pasta.selected)
	var guiao := _guiao()
	var altura := int(_altura.get_item_text(_altura.selected))
	var deitado := Vector2i(roundi(altura * 16.0 / 18.0) * 2, altura)
	_saida = ProjectSettings.globalize_path("res://").path_join(DESTINO)
	DirAccess.make_dir_recursive_absolute(_saida)
	# Para o Godot não importar os vídeos e o Git não os enviar.
	_escrever(ProjectSettings.globalize_path("res://").path_join(DESTINO).path_join(".gdignore"), "")
	_escrever(ProjectSettings.globalize_path("res://").path_join(DESTINO).path_join(".gitignore"), "*\n")
	_fila.clear()
	_falhas.clear()
	_feitas = 0
	_comecou = Time.get_ticks_msec()
	for c: CheckBox in _linguas.get_children():
		if not c.button_pressed:
			continue
		var l: String = c.get_meta("lingua")
		var sitio := Serie.sitio(pasta, l)
		if _miniatura.button_pressed:
			_fila.append({"nome": "miniatura-" + l, "sitio": sitio, "tamanho": Vector2i(1280, 720), "args": ["lingua=" + l], "foto": true})
		if _deitado.button_pressed:
			_fila.append({"nome": "video-" + l, "sitio": sitio, "tamanho": deitado, "args": ["lingua=" + l]})
		if _shorts.button_pressed:
			var bocados: Array = guiao.get("shorts", [])
			if bocados.is_empty():
				_fila.append({"nome": "short-" + l, "sitio": sitio, "tamanho": Vector2i(deitado.y, deitado.x), "args": ["lingua=" + l, "sem_generico"]})
			for b: Dictionary in bocados:
				_fila.append({"nome": "short-%s-%s" % [b.nome, l], "sitio": sitio, "tamanho": Vector2i(deitado.y, deitado.x),
					"args": ["lingua=" + l, "sem_generico", "fala=" + b.de, "ate=" + b.ate]})
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("so="):
			var so := arg.trim_prefix("so=").split(",")
			_fila = _fila.filter(func(t: Dictionary) -> bool: return Array(so).any(func(s: String) -> bool: return t.nome.begins_with(s)))
	for t in _fila:
		t.args.append("pasta=" + pasta)
	if _fila.is_empty():
		_acabar("Não há nada escolhido para gravar.")
		return
	_botao.text = "Parar"
	if _menu:
		_menu.disabled = true
	_barra.max_value = _fila.size()
	_seguinte()


func _seguinte() -> void:
	_barra.value = _feitas
	if _fila.is_empty():
		_acabar("Pronto em %s: %d ficheiros em %s" % [_demorou(), _feitas - _falhas.size(), _saida] if _falhas.is_empty() else "Falhou: " + ", ".join(_falhas))
		return
	var t: Dictionary = _fila[0]
	_diz.text = "%d de %d: %s" % [_feitas + 1, _feitas + _fila.size(), t.nome]
	var base := _saida.path_join(t.sitio).path_join(t.nome)
	DirAccess.make_dir_recursive_absolute(base.get_base_dir())
	_por_medidas(t.tamanho)
	var args: Array = ["--path", ProjectSettings.globalize_path("res://"), "--fixed-fps", "24"]
	if t.get("foto", false):
		t.feito = base + ".png"
		t.args.append("foto=" + t.feito)
	else:
		t.feito = base + ".avi"
		args.append_array(["--write-movie", t.feito])
		t.args.append("srt=" + base + ".srt")
		# Num Short as legendas vão sempre na imagem, que quase toda a gente os vê sem som.
		if not _queimar.button_pressed and t.tamanho.x > t.tamanho.y:
			t.args.append("sem_legendas")
	if FileAccess.file_exists(t.feito):
		DirAccess.remove_absolute(t.feito)
	args.append_array([(get_script() as Script).resource_path.get_base_dir().get_base_dir().path_join("episodio/episodio.tscn"), "--"])
	args.append_array(t.args)
	_processo = OS.create_process(OS.get_executable_path(), args)
	if _processo < 0:
		_acabou_uma(false)


func _unhandled_key_input(e: InputEvent) -> void:
	if e.is_pressed() and (e as InputEventKey).keycode == KEY_ESCAPE and _menu and not _menu.disabled:
		Menu.voltar(get_tree())


func _process(_delta: float) -> void:
	if _processo < 0:
		return
	if OS.is_process_running(_processo):
		if Engine.get_process_frames() % 60 == 0 and _disco_livre() < DISCO_MINIMO:
			OS.kill(_processo)
			_processo = -1
			_razao = "o disco está quase cheio"
			_acabou_uma(false)
		return
	var codigo := OS.get_process_exit_code(_processo)
	_processo = -1
	var t: Dictionary = _fila[0]
	var ok := FileAccess.file_exists(t.feito) and FileAccess.open(t.feito, FileAccess.READ).get_length() > 10000
	if not t.has("avi") and codigo == 1:
		ok = false
		_razao = "o episódio tem um erro; vê-se ao abri-lo no menu"
	elif ok and t.feito.ends_with(".avi"):
		if not _avi_inteiro(t.feito):
			ok = false
			_razao = "a gravação foi interrompida"
		elif _ffmpeg == "" and FileAccess.open(t.feito, FileAccess.READ).get_length() >= LIMITE_AVI:
			ok = false
			_razao = "passou dos 4 GB e o vídeo pode aparecer cortado; instala o ffmpeg ou escolhe um tamanho menor"
	elif t.has("avi") and (not ok or codigo != 0):
		# Fica o AVI, para não se perder a gravação.
		ok = false
		_razao = "o ffmpeg não conseguiu comprimir; a gravação ficou em " + str(t.avi).get_file()
	if ok and t.feito.ends_with(".avi") and _ffmpeg != "":
		# O AVI do Godot é enorme. Em MP4 fica dez vezes mais pequeno e vê-se no telemóvel.
		var mp4: String = t.feito.get_basename() + ".mp4"
		_diz.text = "A comprimir " + t.nome
		_processo = OS.create_process(_ffmpeg, ["-y", "-loglevel", "error", "-fflags", "+ignidx", "-i", t.feito,
			# As cores passam para a norma dos vídeos HD, que é a que o YouTube espera.
			"-vf", "scale=out_color_matrix=bt709:out_range=tv:flags=accurate_rnd+full_chroma_int", "-colorspace", "bt709",
			"-color_primaries", "bt709", "-color_trc", "bt709", "-color_range", "tv",
			"-c:v", "libx264", "-crf", "19", "-preset", "medium", "-pix_fmt", "yuv420p", "-c:a", "aac", "-b:a", "192k", "-movflags", "+faststart", mp4])
		t.avi = t.feito
		t.feito = mp4
		return
	if ok and t.has("avi"):
		DirAccess.remove_absolute(t.avi)
	_acabou_uma(ok)


## O Godot só escreve o número de imagens no princípio do AVI quando a gravação chega ao fim.
static func _avi_inteiro(caminho: String) -> bool:
	var f := FileAccess.open(caminho, FileAccess.READ)
	f.seek(48)
	return f.get_32() > 0


func _disco_livre() -> int:
	var d := DirAccess.open(_saida)
	return d.get_space_left() if d else DISCO_MINIMO


func _qualidade(t: Vector2i) -> float:
	return QUALIDADE if _ffmpeg != "" else QUALIDADE_SEM_FFMPEG[0 if mini(t.x, t.y) <= 1080 else 1]


# --- Volumes ----------------------------------------------------------------

func _niveis() -> Dictionary:
	var n := {}
	for nome: String in _volumes:
		n[nome] = _volumes[nome].value
	return n


func _por_niveis(niveis: Dictionary) -> void:
	for nome: String in _volumes:
		_volumes[nome].set_value_no_signal(niveis[nome])
		_volumes[nome].get_meta("diz").text = "%d %%" % niveis[nome]


## Ouve-se logo a diferença, e fica guardado na pasta do episódio.
func _mexeu_no_volume(_valor: float) -> void:
	var niveis := _niveis()
	_por_niveis(niveis)
	Mistura.usar(niveis)
	Mistura.guardar(_pasta.get_item_text(_pasta.selected), niveis)


func _ouvir_ou_calar() -> void:
	if is_instance_valid(_excerto):
		_calar()
		return
	OS.low_processor_usage_mode = false
	_excerto = load((get_script() as Script).resource_path.get_base_dir().get_base_dir().path_join("episodio/episodio.tscn")).instantiate()
	_excerto.pasta = _pasta.get_item_text(_pasta.selected)
	for c: CheckBox in _linguas.get_children():
		if c.button_pressed:
			_excerto.lingua = c.get_meta("lingua")
			break
	_excerto.fala = _de_onde.get_selected_metadata()
	_excerto.com_generico = false
	_excerto.acabou.connect(_calar, CONNECT_DEFERRED)
	_ecra.add_child(_excerto)
	_ouvir.text = "Parar o excerto"


func _calar() -> void:
	if is_instance_valid(_excerto):
		_excerto.free()
	_ouvir.text = "Ouvir um excerto"
	OS.low_processor_usage_mode = true


## Quanto tempo levou a gravar e a comprimir, desde que se carregou no botão.
func _demorou() -> String:
	var s := (Time.get_ticks_msec() - _comecou) / 1000
	return "%d min %02d s" % [s / 60, s % 60]


func _acabou_uma(ok: bool) -> void:
	if not ok:
		_falhas.append(_fila[0].nome + (" (%s)" % _razao if _razao != "" else ""))
	_razao = ""
	_fila.pop_front()
	_feitas += 1
	_seguinte()


## O tamanho do vídeo é o do projecto, e não se pode pedir de outra maneira. O override.cfg
## muda-o sem tocar no project.godot, e só existe enquanto se grava. A qualidade vai pelo mesmo caminho.
func _por_medidas(t: Vector2i) -> void:
	if FileAccess.file_exists(MEDIDAS) and not FileAccess.file_exists(GUARDADO) and not _pus_medidas:
		DirAccess.rename_absolute(MEDIDAS, GUARDADO)
	_pus_medidas = true
	_escrever(MEDIDAS, MARCA + "\n[display]\nwindow/size/viewport_width=%d\nwindow/size/viewport_height=%d\nwindow/size/window_width_override=0\nwindow/size/window_height_override=0\n\n[editor]\nmovie_writer/video_quality=%s\n" % [t.x, t.y, _qualidade(t)])


func _tirar_medidas() -> void:
	if not _pus_medidas:
		return
	_pus_medidas = false
	DirAccess.remove_absolute(MEDIDAS)
	if FileAccess.file_exists(GUARDADO):
		DirAccess.rename_absolute(GUARDADO, MEDIDAS)


func _exit_tree() -> void:
	if _processo > 0:
		OS.kill(_processo)
	_tirar_medidas()


func _acabar(texto: String) -> void:
	_tirar_medidas()
	_diz.text = texto
	_botao.text = "Gravar tudo"
	if _menu:
		_menu.disabled = false
	print(texto)
	if _sozinho:
		get_tree().quit(0 if _falhas.is_empty() else 1)
	elif _falhas.is_empty() and _feitas > 0:
		OS.shell_open(_saida)


func _desenhar() -> void:
	var margem := MarginContainer.new()
	margem.set_anchors_preset(Control.PRESET_FULL_RECT)
	for lado: String in ["left", "right", "top", "bottom"]:
		margem.add_theme_constant_override("margin_" + lado, 40)
	add_child(margem)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	margem.add_child(v)
	_menu = Menu.botao_de_voltar()
	if _menu:
		_menu.size_flags_horizontal = SIZE_SHRINK_BEGIN
		_menu.pressed.connect(func() -> void: Menu.voltar(get_tree()))
		v.add_child(_menu)
	_pasta = OptionButton.new()
	_pasta.item_selected.connect(func(_i: int) -> void: _mudou())
	_linguas = HBoxContainer.new()
	_altura = OptionButton.new()
	for a: int in ALTURAS:
		_altura.add_item("%dp" % a)
	_altura.select(1)
	_deitado = _caixa("Deitado, para o YouTube")
	_shorts = _caixa("Ao alto, para Shorts")
	_miniatura = _caixa("Miniatura")
	_queimar = _caixa("Legendas na imagem do vídeo deitado (o ficheiro .srt sai sempre)")
	_queimar.button_pressed = false
	_botao = Button.new()
	_botao.text = "Gravar tudo"
	_botao.custom_minimum_size.y = 56
	_botao.pressed.connect(_gravar)
	_barra = ProgressBar.new()
	_diz = Label.new()
	_diz.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for no: Control in [_pasta, _linha([_linguas, _altura]), _linha([_deitado, _shorts, _miniatura]), _queimar, _desenhar_volumes(), _botao, _barra, _diz]:
		v.add_child(no)


func _linha(nos: Array) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 24)
	for no: Control in nos:
		h.add_child(no)
	return h


## Os volumes à esquerda e, à direita, o excerto que se está a ouvir.
func _desenhar_volumes() -> Control:
	var lado_a_lado := HBoxContainer.new()
	lado_a_lado.add_theme_constant_override("separation", 24)
	var grelha := GridContainer.new()
	grelha.columns = 3
	grelha.size_flags_horizontal = SIZE_EXPAND_FILL
	grelha.add_theme_constant_override("h_separation", 12)
	for nome: String in VOLUMES:
		var l := Label.new()
		l.text = VOLUMES[nome]
		grelha.add_child(l)
		var s := HSlider.new()
		s.max_value = 200
		s.step = 5
		s.size_flags_horizontal = SIZE_EXPAND_FILL
		s.size_flags_vertical = SIZE_SHRINK_CENTER
		grelha.add_child(s)
		var diz := Label.new()
		diz.custom_minimum_size.x = 60
		grelha.add_child(diz)
		s.set_meta("diz", diz)
		s.value_changed.connect(_mexeu_no_volume)
		_volumes[nome] = s
	var normal := Button.new()
	normal.text = "Repor"
	normal.tooltip_text = "Volta ao normal: música a %d %%, e o resto a 100 %%" % Mistura.NORMAL.fundos
	normal.pressed.connect(func() -> void:
		_por_niveis(Mistura.NORMAL)
		_mexeu_no_volume(0.0))
	_de_onde = OptionButton.new()
	_de_onde.clip_text = true
	_ouvir = Button.new()
	_ouvir.pressed.connect(_ouvir_ou_calar)
	for no: Control in [_ouvir, _de_onde, normal]:
		no.size_flags_horizontal = SIZE_FILL
		grelha.add_child(no)
	lado_a_lado.add_child(grelha)
	var moldura := SubViewportContainer.new()
	moldura.stretch = true
	moldura.custom_minimum_size = Vector2(320, 180)
	moldura.mouse_filter = MOUSE_FILTER_IGNORE
	_ecra = SubViewport.new()
	moldura.add_child(_ecra)
	lado_a_lado.add_child(moldura)
	return lado_a_lado


func _caixa(texto: String) -> CheckBox:
	var c := CheckBox.new()
	c.text = texto
	c.button_pressed = true
	return c


static func _escrever(caminho: String, texto: String) -> void:
	FileAccess.open(caminho, FileAccess.WRITE).store_string(texto)
