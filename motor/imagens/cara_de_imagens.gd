@tool
class_name CaraDeImagens
extends Cara
## A cara de um boneco de imagens. Usa as mesmas expressões e bocas dos outros, encaixadas nos
## olhos da imagem. Sem "vivos", os olhos são só a imagem e a expressão vê-se na boca.

var _dados: Dictionary
var _pack: Dictionary
var _descanso: Node3D
var _de_origem := ""


func montar_imagens(dados: Dictionary, pack: Dictionary) -> void:
	_dados = dados
	_pack = pack
	_cfg = dados.get("cara", {})
	_pele = Color.html(str(dados.pele))
	_paleta = dados.get("cores", {}).duplicate()
	_paleta.merge({"labio": "#24121a", "dente": "#f7f4ea", "lingua": "#d2605a",
		"sombra_pele": _pele.darkened(0.2).to_html(false), "labio_claro": "#24121a"})
	_de_origem = str(dados.get("expressao", "neutro"))
	if _cfg.has("olhos"):
		add_child(_imagem(str(_cfg.olhos)))
	if _vivos():
		for olho: Array in pack.cara.olhos:
			var r := float(pack.cara.pupila) * float(pack.escala) * (float(olho[2]) / 44.0 + 1.0) * 0.5
			var pupila := Recorte.folha([Recorte.elipse(Vector2.ZERO, Vector2(r, r), 14)], TINTA, 1.6)
			add_child(pupila)
			_pupilas.append(pupila)
	_palpebras = _grupo(5.5)
	_sobrancelhas = _grupo(26)
	_boca = _grupo(3)
	var medida := Recorte.v2(pack.cara.boca_escala)
	_boca.scale = Vector3(medida.x, medida.y, 1)
	_extras = _grupo(28)
	if _cfg.has("boca"):
		_descanso = _imagem(str(_cfg.boca))
		add_child(_descanso)
	actualizar()


func _vivos() -> bool:
	return _cfg.get("vivos", false)


func _imagem(nome: String) -> Node3D:
	var no := ImagemRecortada.folha(_pack.pasta.path_join(nome + ".png"), float(_pack.escala))
	no.position = _do_pack(_pack.imagens[nome], 0.0)
	return no


## De píxeis da imagem original para o sítio na cabeça.
func _do_pack(em: Array, z: float) -> Vector3:
	var p := (Recorte.v2(em) - Recorte.v2(_pack.centros.cabeca)) * float(_pack.escala)
	return _em(p.x, -p.y, z)


func _raio(i: int) -> Vector2:
	var o: Array = _pack.cara.olhos[i]
	return Vector2(o[2], o[3]) * float(_pack.escala)


func _por_pupilas(r: Dictionary) -> void:
	var o := (olhar + Recorte.v2(r.get("olhar", [0, 0]))).limit_length(1.0)
	for i in _pupilas.size():
		var curso := _raio(i) * Vector2(0.52, 0.55)
		_pupilas[i].position = _do_pack(_pack.cara.olhos[i], 3) + _em(o.x * curso.x, o.y * curso.y)
		_pupilas[i].scale = Vector3.ONE * float(r.get("pupila", 1.0))


func _por_palpebras(r: Dictionary) -> void:
	if not _vivos():
		return
	var chave := "%s %s" % [expressao, olhos_fechados]
	if _palpebras.get_meta("chave", "") == chave:
		return
	_palpebras.set_meta("chave", chave)
	_limpar(_palpebras)
	var cima := _par(r.get("palpebras", 0))
	var baixo := _par(r.get("baixo", 0))
	var inclina := _par(r.get("inclina", 0))
	for i in 2:
		var no := Node3D.new()
		no.position = _do_pack(_pack.cara.olhos[i], 0)
		# A pálpebra faz-se redonda, como nos outros bonecos, e estica-se para o olho da imagem.
		var medida := (_raio(i) + Vector2.ONE * 3.0) / (RAIO + 2.0)
		no.scale = Vector3(medida.x, medida.y, 1)
		_palpebras.add_child(no)
		var fechado: bool = olhos_fechados or cima[i] >= 0.97
		_tapar(no, 1.0 if fechado else float(cima[i]), 0.0 if fechado else deg_to_rad(inclina[i]) * (-1 if i == 0 else 1), true)
		_tapar(no, 0.0 if fechado else float(baixo[i]), 0.0, false)


func _tapar(pai: Node3D, tapa: float, ang: float, de_cima: bool) -> void:
	if tapa <= 0.0:
		return
	var dono := _palpebras
	_palpebras = pai
	_palpebra(Vector2.ZERO, minf(tapa, 0.86), ang, de_cima, _pele.darkened(0.12))
	_palpebras = dono


func _por_sobrancelhas(r: Dictionary) -> void:
	if not _cfg.has("sobrancelha"):
		return
	if _sobrancelhas.get_child_count() == 0:
		var cor := Recorte.ler_cor(_cfg.sobrancelha, _paleta)
		for i in 2:
			var meia := _raio(i).x * 0.95
			_sobrancelhas.add_child(Recorte.folha(Recorte.linha(PackedVector2Array([Vector2(-meia, 0), Vector2(meia, 0)]), 13.0), cor))
	var sobe := _par(r.get("sobe", 0))
	var ang := _par(r.get("sobrancelhas", 0))
	for i in 2:
		var no: Node3D = _sobrancelhas.get_child(i)
		no.position = _do_pack(_pack.cara.olhos[i], 0) + _em(0, _raio(i).y + 20.0 + sobe[i])
		no.rotation.z = deg_to_rad(ang[i]) * (-1 if i == 0 else 1)


## Calado e com a expressão de origem, mostra a boca da imagem.
func _por_boca(nome: String) -> void:
	var original := _descanso != null and boca == "" and expressao == _de_origem
	if _descanso:
		_descanso.visible = original
	_boca.visible = not original
	super(nome)
	_boca.position = _do_pack(_pack.cara.boca, 3)


func _por_extras(r: Dictionary) -> void:
	super(r)
	_extras.position = _do_pack(_pack.cara.olhos[0], 28)
