@tool
extends Cenario
## Tribunal de ensaio. Teclas:
## 1 a 5 todos juntos · 6 a 8 as partes com a plateia (os dois, Graça, Artur) ·
## 9 o júri · 0 o juiz visto pelas partes · J a apresentadora à frente do júri ·
## setas mudam a expressão de quem está em plano · F fala
## A a apresentadora atravessa a sala, com a câmara atrás · P toda a gente de pé ou sentada ·
## M o juiz bate o martelo · L troca a língua dos letreiros

## Um episódio a correr põe isto a false, para as teclas não estragarem a cena.
var ensaio := true
var _de_pe_todos := false

const PLANOS := ["geral", "graca", "artur", "juiz", "apresentadora", "partes", "graca_plateia", "artur_plateia",
	"juri", "juiz_mesa"]
const ENSAIOS := {
	"graca": "As pinhas dele partem-me as telhas da churrasqueira!",
	"artur": "Estava a ver o pinheiro!",
	"juiz": "Tirei eu Direito para isto.",
	"apresentadora": "Tensão máxima. O pinheiro recusou prestar declarações.",
}


func _ready() -> void:
	super()
	if Engine.is_editor_hint() or not ensaio:
		return
	var som := SomDeSala.new()
	add_child(som)
	pediu_som.connect(func(nome: String) -> void: som.tocar(nome))
	som.ambiente({"burburinho": 0.35})
	agitacao = 0.5


func montar() -> void:
	super()
	if Engine.is_editor_hint() or actores.is_empty():
		return
	actores.graca.olhar_para(actores.artur)
	actores.apresentadora.olhar_para(actores.graca)
	actores.artur.olhar_para(actores.graca)
	for id: String in actores:
		if not id in ["juiz", "apresentadora", "graca", "artur"]:
			actores[id].olhar_para(actores.graca)
	# Para abrir logo num plano: godot cenarios/tribunal/tribunal.tscn -- plano=artur
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("plano="):
			cortar(arg.trim_prefix("plano="))


func _unhandled_key_input(ev: InputEvent) -> void:
	if not ensaio or not ev.is_pressed() or ev.is_echo():
		return
	var tecla: Key = ev.keycode
	if tecla >= KEY_0 and tecla <= KEY_9:
		cortar(PLANOS[posmod(tecla - KEY_1, 10)])
		return
	var quem := camara.plano.get_slice("_", 0)
	if not ENSAIOS.has(quem):
		quem = "graca"
	var p: Personagem = actores[quem]
	match tecla:
		KEY_RIGHT:
			_mudar_expressao(p, 1)
		KEY_LEFT:
			_mudar_expressao(p, -1)
		KEY_F:
			for id: String in actores:
				if id != quem:
					actores[id].olhar_para(p)
			p.falar(ENSAIOS[quem], quem == "graca")
		KEY_J:
			cortar("apresentadora_juri")
		KEY_M:
			actores.juiz.accao("martelo")
		KEY_P:
			_de_pe_todos = not _de_pe_todos
			levantar(_de_pe_todos)
		KEY_A:
			_atravessar()
		KEY_L:
			lingua = "en" if lingua == "pt-PT" else "pt-PT"


func _atravessar() -> void:
	por_em("apresentadora", "plateia", [-195, 0, 0.25])
	cortar("travessia")
	andar("apresentadora", [200], 4.0)


func _mudar_expressao(p: Personagem, passo: int) -> void:
	var nomes := Cara.expressoes().keys()
	p.mostrar(nomes[posmod(nomes.find(p.cara.expressao) + passo, nomes.size())])
