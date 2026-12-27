class_name Realizador
extends RefCounted
## Escolhe os planos quando o guião não os traz: quem fala, os dois quando respondem depressa,
## toda a gente de vez em quando, e a cara de quem ouve a meio de uma fala comprida.
##
## Liga-se com "planos": "auto" no guião, numa parte ou no serie.json. Uma fala que tenha
## "plano" fica com o dela, e assim só se corrige o que não estiver bem.
##
## Também serve para enquadrar pessoas pelo nome, sem fazer contas:
## "plano": {"quem": ["graca", "artur"], "como": "perto"}

## Altura do plano de uma pessoa só, em pontos, e onde fica o centro em relação à cabeça.
const TAMANHOS := {"rosto": [330.0, -22.0], "perto": [440.0, -62.0], "meio": [600.0, -120.0], "inteiro": [880.0, -200.0]}
## Uma fala mais curta do que isto não pede um corte só para ela.
const CURTA := 1.3
## A partir daqui, vale a pena ver a cara de quem ouve.
const LONGA := 4.2
## Um plano geral, pelo menos, de tantas em tantas falas.
const GERAL_CADA := 7

var _desde_geral := 99
var _anterior := ""
var _antes_dele := ""
var _acaso := RandomNumberGenerator.new()


## Para bonecos de outra estatura, o serie.json troca-os: "enquadramentos": {"perto": [500, -40]}.
static func tamanho(como: String) -> Array:
	return Serie.dado("enquadramentos", {}).get(como, TAMANHOS.get(como, TAMANHOS.perto))


## O plano para uma fala, ou {} para ficar como está.
func escolher(f: Dictionary, c: Cenario, nova_parte: bool) -> Dictionary:
	var quem := str(f.get("personagem", ""))
	if quem == "":
		return _de_um_momento(f, c, nova_parte)
	if f.get("voz_off", false) or not c.actores.has(quem):
		return {}
	_acaso.seed = hash([quem, f.get("vozes")])
	var lado: String = f.lado if c.tem_marca(quem, str(f.get("lado", ""))) else c.lado_para([quem, _com_quem(f, quem, c)])
	var outro := _com_quem(f, quem, c)
	if outro != "" and not c.tem_marca(outro, lado):
		outro = ""
	var zangado: bool = f.get("expressao", "") in ["zangado", "berros"]
	var curta := _segundos(f) < CURTA
	_desde_geral += 1
	var plano := {}
	if f.get("actores", {}).get(quem, {}).has("anda"):
		plano = {"quem": [quem], "como": "meio", "lado": lado, "seguir": true}
	elif nova_parte or (_desde_geral >= GERAL_CADA and not zangado and not curta):
		_desde_geral = 0
		plano = {"quem": "todos", "lado": lado, "principal": quem}
	elif outro != "" and (curta or (quem == _antes_dele and _acaso.randf() < 0.35)):
		plano = {"quem": [quem, outro], "como": "perto", "lado": lado}
	else:
		plano = {"quem": [quem], "limpo": true, "como": "rosto" if zangado and _acaso.randf() < 0.6 else "perto", "lado": lado}
		# De vez em quando, numa conversa calma, a câmara vai de um ao outro em vez de cortar.
		if not zangado and not curta and quem != _anterior and _acaso.randf() < 0.3:
			plano["leva"] = 0.55
	if quem != _anterior:
		_antes_dele = _anterior
	_anterior = quem
	return plano


## Numa fala comprida: devagar para dentro, e um corte para quem ouve.
func a_meio(f: Dictionary, c: Cenario, dura: float) -> Array:
	var quem := str(f.get("personagem", ""))
	if dura < LONGA or quem == "" or f.has("cortes") or f.get("actores", {}).get(quem, {}).has("anda") or c.camara.plano == "":
		return []
	var ouve := _com_quem(f, quem, c)
	if ouve == "":
		return []
	var volta: Variant = c.camara.plano
	var de := _acaso.randf_range(0.42, 0.55)
	return [{"em": de, "plano": {"quem": [ouve], "como": "perto"}}, {"em": minf(de + 1.4 / dura, 0.92), "plano": volta}]


func _de_um_momento(f: Dictionary, c: Cenario, nova_parte: bool) -> Dictionary:
	for id: String in f.get("actores", {}):
		if f.actores[id].has("anda") and c.actores.has(id):
			_desde_geral = 0
			return {"quem": [id], "como": "inteiro", "lado": f.get("lado", c.lado_para([id])), "seguir": true}
	if nova_parte:
		_desde_geral = 0
		return {"quem": "todos", "lado": f.get("lado", c.lado)}
	return {}


## Com quem está a falar: para quem olha ou, à falta disso, quem falou antes.
func _com_quem(f: Dictionary, quem: String, c: Cenario) -> String:
	for id: String in [str(f.get("olha", "")), _anterior, _antes_dele]:
		if id != quem and c.actores.has(id):
			return id
	return ""


## Quanto deve durar, antes de se abrir o áudio. Umas 15 letras por segundo.
static func _segundos(f: Dictionary) -> float:
	var falas: Dictionary = f.get("vozes", {})
	return str(falas.values()[0].fala).length() / 15.0 if not falas.is_empty() else 0.0
