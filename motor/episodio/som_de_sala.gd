class_name SomDeSala
extends Node
## Sons soltos (vários ao mesmo tempo) e fundos em contínuo, como o burburinho da sala.
## Os ficheiros são os .ogg da pasta "sons" do serie.json.

const MUDO := -60.0
const CANAL := "Sons"
## Os fundos em contínuo e a música têm canal próprio, para se lhes acertar o volume à parte.
const CANAL_FUNDOS := "Fundos"

var _fundos := {}


func tocar(nome: String, volume_db := 0.0) -> void:
	var som := _ler(nome)
	if som == null:
		return
	var p := AudioStreamPlayer.new()
	p.stream = som
	p.volume_db = volume_db
	p.bus = CANAL
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()


## {"burburinho": 0.6}: volume de 0 a 1 de cada fundo. Muda em "segundos".
func ambiente(niveis: Dictionary, segundos := 0.8) -> void:
	for nome: String in niveis:
		var p: AudioStreamPlayer = _fundos.get(nome)
		if p == null:
			var som := _ler(nome)
			if som == null:
				continue
			som = som.duplicate()
			som.loop = true
			p = AudioStreamPlayer.new()
			p.stream = som
			p.volume_db = MUDO
			p.bus = Audicao.CANAL if nome in Serie.dado("musicas", []) else CANAL_FUNDOS
			add_child(p)
			p.play()
			_fundos[nome] = p
		var nivel := float(niveis[nome])
		var t := create_tween()
		t.tween_property(p, "volume_db", linear_to_db(nivel) if nivel > 0.0 else MUDO, segundos)


func calar_tudo(segundos := 0.4) -> void:
	for nome: String in _fundos:
		ambiente({nome: 0.0}, segundos)


func _ler(nome: String) -> AudioStream:
	var caminho := Serie.pasta("sons").path_join(nome + ".ogg")
	if not ResourceLoader.exists(caminho):
		push_error("Som desconhecido: %s" % caminho)
		return null
	return load(caminho)
