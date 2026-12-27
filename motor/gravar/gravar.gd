class_name Gravar
extends Control
## Grava tudo o que é preciso para publicar, com um botão: cada língua, deitado e ao alto,
## legendas e miniatura. Abre-se com F6. Sem janela, para deixar a gravar:
##   godot --path . motor/gravar/gravar.tscn -- ja [pasta=res://…] [altura=720]
##
## "so=short,miniatura" grava só o que começar por esses nomes.
##
## Cada vídeo é gravado por outro Godot, um de cada vez, para a janela não ficar presa.

const DESTINO := "gravacoes"
const MEDIDAS := "res://override.cfg"
const MARCA := "; posto por motor/gravar enquanto grava"
const GUARDADO := "res://override.cfg.guardado"
const ALTURAS := [720, 1080, 1440]

var _pasta: OptionButton
var _altura: OptionButton
var _linguas: HBoxContainer
var _deitado: CheckBox
var _shorts: CheckBox
var _miniatura: CheckBox
var _queimar: CheckBox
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


func _ready() -> void:
	OS.low_processor_usage_mode = true
	# Se da última vez o Godot fechou a meio, as medidas ainda lá estão.
	_pus_medidas = FileAccess.get_file_as_string(MEDIDAS).begins_with(MARCA) if FileAccess.file_exists(MEDIDAS) else false
	_tirar_medidas()
	_desenhar()
	_ffmpeg = "ffmpeg" if OS.execute("ffmpeg", ["-version"]) == 0 else ""
	for p in guioes("res://"):
		_pasta.add_item(p)
	var escolhida := Serie.episodio()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("pasta="):
			escolhida = arg.trim_prefix("pasta=")
		elif arg.begins_with("altura="):
			_altura.add_item(arg.trim_prefix("altura=") + "p")
			_altura.select(_altura.item_count - 1)
	for i in _pasta.item_count:
		if _pasta.get_item_text(i) == escolhida:
			_pasta.select(i)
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
	var falas: Array = []
	for parte: Dictionary in guiao.get("partes", []):
		falas.append_array(parte.falas.filter(func(f: Dictionary) -> bool: return f.has("vozes")))
	var linguas := {}
	for f: Dictionary in falas:
		for l: String in f.vozes:
			linguas[l] = int(linguas.get(l, 0)) + 1
	for l: String in guiao.get("titulo", {}):
		linguas.get_or_add(l, 0)
	for l: String in linguas:
		var c := CheckBox.new()
		var faltam: int = falas.size() - linguas[l]
		c.text = l if faltam == 0 else "%s (faltam %d falas)" % [l, faltam]
		c.disabled = faltam > 0
		c.button_pressed = faltam == 0
		c.set_meta("lingua", l)
		_linguas.add_child(c)
	var n: int = guiao.get("shorts", []).size()
	_shorts.text = "Ao alto, para Shorts (%s)" % ("%d bocados" % n if n > 0 else "o episódio inteiro")


func _gravar() -> void:
	if _processo > 0:
		OS.kill(_processo)
		_processo = -1
		_fila.clear()
		_acabar("Parado.")
		return
	var pasta := _pasta.get_item_text(_pasta.selected)
	var guiao := _guiao()
	var altura := int(_altura.get_item_text(_altura.selected))
	var deitado := Vector2i(roundi(altura * 16.0 / 18.0) * 2, altura)
	_saida = ProjectSettings.globalize_path("res://").path_join(DESTINO).path_join(pasta.get_file())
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
		if _miniatura.button_pressed:
			_fila.append({"nome": "miniatura-" + l, "tamanho": Vector2i(1280, 720), "args": ["lingua=" + l], "foto": true})
		if _deitado.button_pressed:
			_fila.append({"nome": "video-" + l, "tamanho": deitado, "args": ["lingua=" + l]})
		if _shorts.button_pressed:
			var bocados: Array = guiao.get("shorts", [])
			if bocados.is_empty():
				_fila.append({"nome": "short-" + l, "tamanho": Vector2i(deitado.y, deitado.x), "args": ["lingua=" + l, "sem_generico"]})
			for b: Dictionary in bocados:
				_fila.append({"nome": "short-%s-%s" % [b.nome, l], "tamanho": Vector2i(deitado.y, deitado.x),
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
	var base := _saida.path_join(t.nome)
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
	if _processo < 0 or OS.is_process_running(_processo):
		return
	_processo = -1
	var t: Dictionary = _fila[0]
	var ok := FileAccess.file_exists(t.feito) and FileAccess.open(t.feito, FileAccess.READ).get_length() > 10000
	if ok and t.feito.ends_with(".avi") and _ffmpeg != "":
		# O AVI do Godot é enorme. Em MP4 fica dez vezes mais pequeno e vê-se no telemóvel.
		var mp4: String = t.feito.get_basename() + ".mp4"
		_diz.text = "A comprimir " + t.nome
		_processo = OS.create_process(_ffmpeg, ["-y", "-loglevel", "error", "-i", t.feito, "-c:v", "libx264", "-crf", "18", "-preset", "medium",
			"-pix_fmt", "yuv420p", "-c:a", "aac", "-b:a", "192k", "-movflags", "+faststart", mp4])
		t.avi = t.feito
		t.feito = mp4
		return
	if ok and t.has("avi"):
		DirAccess.remove_absolute(t.avi)
	_acabou_uma(ok)


## Quanto tempo levou a gravar e a comprimir, desde que se carregou no botão.
func _demorou() -> String:
	var s := (Time.get_ticks_msec() - _comecou) / 1000
	return "%d min %02d s" % [s / 60, s % 60]


func _acabou_uma(ok: bool) -> void:
	if not ok:
		_falhas.append(_fila[0].nome)
	_fila.pop_front()
	_feitas += 1
	_seguinte()


## O tamanho do vídeo é o do projecto, e não se pode pedir de outra maneira. O override.cfg
## muda-o sem tocar no project.godot, e só existe enquanto se grava.
func _por_medidas(t: Vector2i) -> void:
	if FileAccess.file_exists(MEDIDAS) and not FileAccess.file_exists(GUARDADO) and not _pus_medidas:
		DirAccess.rename_absolute(MEDIDAS, GUARDADO)
	_pus_medidas = true
	_escrever(MEDIDAS, MARCA + "\n[display]\nwindow/size/viewport_width=%d\nwindow/size/viewport_height=%d\nwindow/size/window_width_override=0\nwindow/size/window_height_override=0\n" % [t.x, t.y])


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
	_botao = Button.new()
	_botao.text = "Gravar tudo"
	_botao.custom_minimum_size.y = 56
	_botao.pressed.connect(_gravar)
	_barra = ProgressBar.new()
	_diz = Label.new()
	_diz.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for no: Control in [_pasta, _linguas, _altura, _deitado, _shorts, _miniatura, _queimar, _botao, _barra, _diz]:
		v.add_child(no)


func _caixa(texto: String) -> CheckBox:
	var c := CheckBox.new()
	c.text = texto
	c.button_pressed = true
	return c


static func _escrever(caminho: String, texto: String) -> void:
	FileAccess.open(caminho, FileAccess.WRITE).store_string(texto)


static func guioes(pasta: String) -> PackedStringArray:
	var saida := PackedStringArray()
	if FileAccess.file_exists(pasta.path_join("guiao.json")):
		saida.append(pasta)
	for d in DirAccess.get_directories_at(pasta):
		if not d.begins_with("."):
			saida.append_array(guioes(pasta.path_join(d)))
	return saida
