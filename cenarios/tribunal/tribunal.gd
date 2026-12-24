@tool
extends Cenario
## Tribunal de ensaio. Teclas:
## 1 a 5 planos · setas mudam a expressão de quem está em plano · F fala
## M o juiz bate o martelo · L troca a língua dos letreiros

const PLANOS := ["geral", "graca", "artur", "juiz", "jornalista"]
const ENSAIOS := {
	"graca": "As pinhas dele partem-me as telhas da churrasqueira!",
	"artur": "Estava a ver o pinheiro!",
	"juiz": "Tirei eu Direito para isto.",
	"jornalista": "Tensão máxima. O pinheiro recusou prestar declarações.",
}


func montar() -> void:
	super()
	if Engine.is_editor_hint() or actores.is_empty():
		return
	actores.graca.olhar_para(actores.artur)
	actores.jornalista.olhar_para(actores.graca)
	# Para abrir logo num plano: godot cenarios/tribunal/tribunal.tscn -- plano=artur
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("plano="):
			camara.cortar(arg.trim_prefix("plano="))


func _unhandled_key_input(ev: InputEvent) -> void:
	if not ev.is_pressed() or ev.is_echo():
		return
	var tecla: Key = ev.keycode
	if tecla >= KEY_1 and tecla <= KEY_5:
		camara.cortar(PLANOS[tecla - KEY_1])
		return
	var quem: String = camara.plano if actores.has(camara.plano) else "graca"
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
		KEY_M:
			_martelo()
		KEY_L:
			lingua = "en" if lingua == "pt" else "pt"


func _mudar_expressao(p: Personagem, passo: int) -> void:
	var nomes := Cara.expressoes().keys()
	p.mostrar(nomes[posmod(nomes.find(p.cara.expressao) + passo, nomes.size())])


func _martelo() -> void:
	var juiz: Personagem = actores.juiz
	juiz.gesto("martelo_alto")
	await get_tree().create_timer(0.5).timeout
	juiz.gesto("martelo_bate")
	await get_tree().create_timer(0.6).timeout
	juiz.pose_inicial()
