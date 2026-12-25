@tool
class_name BonecoDeImagens
extends Personagem
## Um boneco montado com imagens recortadas, em vez de formas. Para o guião é igual aos
## outros: fala, olha, gesticula, anda e muda de expressão. Ver motor/imagens/LEIAME.md.

const Z := {"asa_esq": -8.0, "asa_dir": -8.0, "pe_esq": 0.0, "pe_dir": 0.0, "corpo": 6.0, "cabeca": 14.0,
	"mao_esq": 50.0, "mao_dir": 50.0}
const MAOS := {"mao_esq": "esq", "mao_dir": "dir"}
## Quanto se afasta a mão por cada ponto de um gesto. É mais para os lados, porque a cabeça é larga.
const ALCANCE := Vector2(1.8, 1.0)

var _pack: Dictionary
var _grupos := {}
var _pista := ""
var _quadro := 0
var _repouso := {}


## O boneco certo para cada ficheiro do elenco.
static func criar(nome: String) -> Personagem:
	var p: Personagem = BonecoDeImagens.new() if Serie.ler("elenco", nome).has("imagens") else Personagem.new()
	p.id = nome
	return p


func montar() -> void:
	for f in get_children():
		if f.has_meta("recorte"):
			remove_child(f)
			f.queue_free()
	_grupos.clear()
	_pista = ""
	cara = null
	if id == "":
		return
	dados = Serie.ler("elenco", id)
	if dados.is_empty():
		return
	var ficheiro := Serie.caminho(str(dados.imagens))
	_pack = Recorte.ler_json(ficheiro)
	if _pack.is_empty():
		return
	_pack.pasta = ficheiro.get_base_dir().path_join(str(_pack.pasta))
	_acaso.seed = hash(id)
	_pisca_em = _acaso.randi_range(15, 50)
	_quadro = _acaso.randi_range(0, 11)

	var pecas: Dictionary = dados.pecas
	for parte: String in pecas:
		var no := _grupo(parte.to_pascal_case(), Z[parte])
		_grupos[parte] = no
		var z := 0.0
		for d: Dictionary in pecas[parte]:
			z = float(d.get("z", z))
			_colar(d, no, parte, z)
			z += Recorte.PASSO
	cabeca = _grupos.cabeca
	var face := CaraDeImagens.new()
	face.name = "Cara"
	face.expressao = expressao if expressao != "" else str(dados.get("expressao", "neutro"))
	face.position.z = Recorte.PASSO * Recorte.ESCALA
	cabeca.add_child(face)
	face.montar_imagens(dados, _pack)
	cara = face

	gesto("repouso")
	_repouso = _alvo_mao.duplicate()
	if dados.has("pose"):
		_por_maos(dados.pose)
	_mao = _alvo_mao.duplicate()
	_por_pista(str(_pack.parado))


func _colar(d: Dictionary, pai: Node3D, parte: String, z: float) -> void:
	var cor := Recorte.ler_cor(d.get("cor", "#ffffff"), {"pele": dados.pele}.merged(dados.get("cores", {})))
	var no := ImagemRecortada.folha(_pack.pasta.path_join(str(d.imagem) + ".png"), float(_pack.escala), cor)
	var em := (Recorte.v2(_pack.imagens[d.imagem]) - Recorte.v2(_pack.centros[parte])) * float(_pack.escala)
	no.position = Vector3(em.x, -em.y, z) * Recorte.ESCALA
	pai.add_child(no)


## Além do que fazem os outros bonecos, uma acção pode ter "pista": um movimento do pack.
func accao(nome: String) -> void:
	for p: Dictionary in dados.get("accoes", {}).get(nome, []):
		if p.has("pista"):
			_pista = p.pista
			_quadro = 0
			break
	await super(nome)


func pose_inicial() -> void:
	_pista = ""
	super()


func _animar() -> void:
	if _passo >= _pisca_em + 2:
		_pisca_em = _passo + _acaso.randi_range(25, 60)
	cara.olhos_fechados = _passo >= _pisca_em
	if _passo >= _olhar_em:
		cara.olhar = cara.olhar.lerp(_olhar_novo, 0.6)
	if _fala != "":
		if _fala_passo >= _fala_bocas.size():
			_fala = ""
			cara.boca = ""
			cara.boca_zangada = false
		else:
			cara.boca = _fala_bocas[_fala_passo]
			_fala_passo += 1
	for lado: String in _mao:
		_mao[lado] = _mao[lado].lerp(_alvo_mao[lado], 0.5)

	_quadro += 1
	var pista := str(_pack.andar if a_andar else _pack.parado)
	if _pista != "" and not a_andar:
		var d: Dictionary = _pack.pistas[_pista]
		if not d.get("fica", false) and _quadro >= _duracao(d):
			_pista = ""
		else:
			pista = _pista
	elif dados.has("pista"):
		pista = dados.pista
	_por_pista(pista)

	if _fala != "":
		var forte := cara.boca_zangada
		cabeca.position.y += (14.0 if forte else 8.0) * Recorte.ESCALA * (1.0 if _passo % 4 < 2 else 0.0)
		cabeca.rotation.z += deg_to_rad(4.0 if forte else 2.2) * [0.0, 1.0, 0.0, -1.0][(_passo / 2) % 4]
	_animar_cochicho()
	_animar_aceno()
	if _tombo != _tombo_alvo:
		_tombo = move_toward(_tombo, _tombo_alvo, deg_to_rad(9.0))
		rotation.z = _tombo
	cara.actualizar()


func _duracao(pista: Dictionary) -> int:
	return int(pista.passos) * (pista.quadros.values()[0] as Array).size()


## Cada quadro de uma pista tem, por parte do corpo, [x, y, graus] em relação ao boneco parado.
func _por_pista(nome: String) -> void:
	var d: Dictionary = _pack.pistas[nome]
	var i := _quadro / int(d.passos)
	var chao := Recorte.v2(_pack.chao)
	var escala := float(_pack.escala)
	for parte: String in _grupos:
		var em := Recorte.v2(_pack.centros[parte]) - chao
		em.y = -em.y
		var rodar := 0.0
		if d.quadros.has(parte):
			var quadros: Array = d.quadros[parte]
			var q: Array = quadros[mini(i, quadros.size() - 1) if d.get("fica", false) else i % quadros.size()]
			var peso := 1.0
			if MAOS.has(parte):
				# Uma mão ocupada com um gesto não balança com o resto do corpo.
				peso = clampf(1.0 - _gesto_da_mao(parte).length() / 60.0, 0.0, 1.0) if a_andar else 1.0
			em += Vector2(q[0], q[1]) * peso
			rodar = float(q[2])
		em *= escala
		if MAOS.has(parte) and _pista == "":
			var g := _gesto_da_mao(parte) * ALCANCE
			em += Vector2(-g.x if parte == "mao_esq" else g.x, g.y)
			if _fala != "":
				em.y += [0.0, 14.0, 6.0, -8.0][(_passo / 2) % 4] * (1.6 if cara.boca_zangada else 1.0)
		var no: Node3D = _grupos[parte]
		no.position = Vector3(em.x, em.y, Z[parte]) * Recorte.ESCALA
		no.rotation.z = deg_to_rad(rodar)


func _gesto_da_mao(parte: String) -> Vector2:
	return _mao[MAOS[parte]] - _repouso[MAOS[parte]]
