class_name Ensaio
extends CanvasLayer
## Ajuda de quem escreve o guião. Só existe quando se corre o episódio à mão, nunca numa gravação.
##
## Guardar um JSON faz recomeçar na fala em que se ia, já com o que mudou. Se o guião tiver
## erros, ficam escritos no ecrã até se corrigirem.
##   seta direita e esquerda: fala seguinte e anterior     espaço: parar e continuar
##   R: repetir a fala                                      Home: do princípio
##   Esc: voltar ao menu, se se veio de lá

const DE_QUANTO_EM_QUANTO := 0.5

## Pede para recomeçar numa fala, por exemplo "entrevistas:5".
signal recomecar(fala: String)

## Todas as falas do guião por ordem, e aquela em que se vai.
var falas := PackedStringArray()
var onde := 0

var _pastas := PackedStringArray()
var _visto := 0
var _espera := 0.0
var _texto := Label.new()
var _fundo := ColorRect.new()
var _some: Tween


func _init() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_fundo.color = Color(0, 0, 0, 0.7)
	_texto.position = Vector2(12, 8)
	add_child(_fundo)
	add_child(_texto)
	_fundo.hide()
	_texto.hide()


func vigiar(pastas: Array) -> void:
	for p: String in pastas:
		if not p in _pastas and DirAccess.dir_exists_absolute(p):
			_pastas.append(p)
	_visto = _mais_recente()


func vai_em(i: int) -> void:
	onde = i
	_mostrar("%s   (%d de %d)" % [falas[i], i + 1, falas.size()], 1.5)


func erros(lista: PackedStringArray) -> void:
	_mostrar("O guião tem erros. Corrige e guarda, que recomeça sozinho.\n\n" + "\n".join(lista))


func _mostrar(texto: String, segundos := 0.0) -> void:
	if _some:
		_some.kill()
	_texto.text = texto
	_texto.modulate.a = 1.0
	_texto.show()
	_fundo.show()
	_fundo.modulate.a = 1.0
	_fundo.size = _texto.get_minimum_size() + Vector2(24, 16)
	if segundos > 0.0:
		_some = create_tween()
		_some.tween_interval(segundos)
		_some.tween_property(_texto, "modulate:a", 0.0, 0.3)
		_some.parallel().tween_property(_fundo, "modulate:a", 0.0, 0.3)


func _process(delta: float) -> void:
	_espera += delta
	if _espera < DE_QUANTO_EM_QUANTO:
		return
	_espera = 0.0
	if _mais_recente() > _visto:
		_ir(onde)


func _unhandled_key_input(tecla: InputEvent) -> void:
	if not tecla.is_pressed() or tecla.is_echo():
		return
	match (tecla as InputEventKey).keycode:
		KEY_RIGHT:
			_ir(onde + 1)
		KEY_LEFT:
			_ir(onde - 1)
		KEY_R:
			_ir(onde)
		KEY_HOME:
			_ir(0)
		KEY_ESCAPE when Menu.aberto:
			Menu.voltar(get_tree())
		KEY_SPACE:
			get_tree().paused = not get_tree().paused


func _ir(i: int) -> void:
	get_tree().paused = false
	recomecar.emit(falas[clampi(i, 0, falas.size() - 1)] if not falas.is_empty() else "")


func _mais_recente() -> int:
	var maior := 0
	for p in _pastas:
		maior = maxi(maior, _data(p))
	return maior


func _data(pasta: String) -> int:
	var maior := 0
	for f in DirAccess.get_files_at(pasta):
		if f.ends_with(".json"):
			maior = maxi(maior, FileAccess.get_modified_time(pasta.path_join(f)))
	for d in DirAccess.get_directories_at(pasta):
		maior = maxi(maior, _data(pasta.path_join(d)))
	return maior
