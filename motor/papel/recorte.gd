@tool
class_name Recorte
extends RefCounted
## Transforma descrições de peças (dicionários vindos de JSON) em cartolina 3D.
##
## Medidas em "pontos": 100 pontos = 1 metro no Godot. O y cresce para cima.
## Ver assets/canais/tribunal/elenco/LEIAME.md para a lista de formas.

const ESCALA := 0.01
const ESPESSURA := 2.4
## Distância entre duas peças seguidas da mesma lista.
const PASSO := 3.0
const TREMOR := 0.9
## Em quantos bocados direitos se parte cada curva entre dois pontos.
const FACETAS := 3
const LISA := 10
const TIPO := preload("tipos/DejaVuSerif-Bold.ttf")
const PAPEL := preload("papel.gdshader")

static var _material: ShaderMaterial


static func material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = PAPEL
	return _material


static func ler_json(caminho: String) -> Dictionary:
	var texto := FileAccess.get_file_as_string(caminho)
	if texto.is_empty():
		push_error("Não consegui ler %s" % caminho)
		return {}
	var json := JSON.new()
	if json.parse(texto) != OK:
		push_error("%s, linha %d: %s" % [caminho, json.get_error_line(), json.get_error_message()])
		return {}
	return json.data


## Escolhe o texto de uma língua num dicionário {"pt-PT": …, "en": …}. Se faltar, serve uma
## variante da mesma língua (pt-BR usa pt-PT) e, à falta dela, a primeira que houver.
static func da_lingua(textos: Dictionary, lingua: String) -> Variant:
	if textos.has(lingua):
		return textos[lingua]
	for outra: String in textos:
		if outra.get_slice("-", 0) == lingua.get_slice("-", 0):
			return textos[outra]
	return textos.values()[0] if not textos.is_empty() else null


static func v2(a: Variant) -> Vector2:
	return Vector2(a[0], a[1]) if a is Array else Vector2.ZERO


## Aceita "#rrggbb" ou o nome de uma cor da paleta.
static func ler_cor(valor: Variant, paleta: Dictionary) -> Color:
	var s := str(valor)
	if paleta.has(s):
		s = str(paleta[s])
	if not Color.html_is_valid(s):
		push_error("Cor desconhecida: %s" % s)
		return Color.MAGENTA
	return Color.html(s)


## Monta uma lista de peças. Cada peça fica um PASSO à frente da anterior,
## a não ser que indique o seu próprio "z".
static func montar(pecas: Array, pai: Node3D, paleta: Dictionary, z_base := 0.0) -> void:
	var z := z_base
	for d: Dictionary in pecas:
		if d.has("z"):
			z = z_base + float(d.z)
		peca(d, pai, paleta, z)
		z += PASSO


static func peca(d: Dictionary, pai: Node3D, paleta: Dictionary, z: float) -> void:
	# O "traco" de um boneco dá o contorno, a sombra e o resto que a peça não disser.
	if paleta.has("_traco"):
		d = paleta._traco.merged(d, true)
	var cor := ler_cor(d.get("cor", "#eeebe4" if d.has("efeito") else "#ff00ff"), paleta)
	if d.has("texto"):
		_texto(d, pai, cor, z)
		return
	if d.has("efeito"):
		_efeito(d, pai, cor, z)
		return
	if d.has("mole"):
		pai = _solta(d.mole, pai)
		d = d.duplicate()
		var p := v2(d.mole.pivo)
		d["vezes"] = d.get("vezes", [[0, 0]]).map(func(v: Array) -> Array: return [v[0] - p.x, v[1] - p.y])
	var polis := poligonos(d)
	var espessura := float(d.get("espessura", ESPESSURA))
	# O contorno é um pouco mais fino do que a peça, para ficar atrás dela tanto de frente como
	# de costas. A sombra fica um nadinha à frente.
	var camadas: Array = [[polis, cor, 0.0, espessura]]
	if float(d.get("contorno", 0)) > 0.0:
		camadas.append([engrossar(polis, float(d.contorno)), ler_cor(d.get("cor_contorno", "#0f0c12"), paleta), 0.2, espessura - 0.4])
	if d.get("sombra"):
		camadas.append([_lado_escuro(polis, v2(d.sombra)), cor.darkened(0.3), 0.3, espessura])
	for desvio: Array in d.get("vezes", [[0, 0]]):
		for c: Array in camadas:
			if c[0].is_empty():
				continue
			var no := folha(c[0], c[1], c[3])
			no.position = Vector3(desvio[0], desvio[1], z + c[2]) * ESCALA
			pai.add_child(no)


static func folha(polis: Array[PackedVector2Array], cor: Color, espessura := ESPESSURA) -> MeshInstance3D:
	var no := MeshInstance3D.new()
	no.mesh = malha(polis, espessura)
	no.material_override = material()
	pintar(no, cor)
	return no


static func pintar(no: MeshInstance3D, cor: Color) -> void:
	no.set_instance_shader_parameter("cor", cor)
	no.set_instance_shader_parameter("semente", float(absi(hash(cor.to_html())) % 97))


static func _texto(d: Dictionary, pai: Node3D, cor: Color, z: float) -> void:
	var m := TextMesh.new()
	m.font = TIPO
	m.text = str(d.texto)
	m.font_size = 64
	m.pixel_size = float(d.get("tamanho", 26)) * ESCALA / 64.0
	m.depth = 1.6 * ESCALA
	var no := MeshInstance3D.new()
	no.mesh = m
	no.material_override = material()
	pintar(no, cor)
	no.position = Vector3(d.em[0], d.em[1], z) * ESCALA
	pai.add_child(no)


## Parte um texto em linhas para caber numa largura e, se nem assim couber, diminui a letra.
## Começa em "maior" vezes a letra pedida. Devolve {"linhas", "tamanho"}.
static func caber(texto: String, tipo: Font, tamanho: float, largura: float, linhas_max := 3, maior := 1.0) -> Dictionary:
	var palavras := texto.split(" ", false)
	var vezes := maior
	# As medidas tiram-se sempre com a mesma letra, que os tamanhos pequenos arredondam mal.
	var medir := func(t: String, v: float) -> float: return tipo.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 64).x * tamanho * v / 64.0
	# Só se aumenta a letra se isso não custar mais linhas.
	linhas_max = mini(linhas_max, _em_linhas(palavras, medir.bind(1.0), largura).size()) if maior > 1.0 else linhas_max
	while true:
		var com := medir.bind(vezes)
		var linhas := _em_linhas(palavras, com, largura)
		var cabe: bool = linhas.size() <= linhas_max and Array(linhas).all(func(l: String) -> bool: return com.call(l) <= largura)
		if cabe or vezes < 0.2:
			# Mais estreito, com as mesmas linhas, para não ficar uma palavra sozinha no fim.
			var estreita := largura
			while linhas.size() > 1 and estreita > largura * 0.4:
				estreita *= 0.95
				var outras := _em_linhas(palavras, com, estreita)
				if outras.size() > linhas.size() or Array(outras).any(func(l: String) -> bool: return com.call(l) > estreita):
					break
				linhas = outras
			return {"linhas": linhas, "tamanho": tamanho * vezes}
		vezes *= 0.95
	return {}


static func _em_linhas(palavras: PackedStringArray, medir: Callable, largura: float) -> PackedStringArray:
	var linhas := PackedStringArray()
	for p in palavras:
		if not linhas.is_empty() and medir.call(linhas[-1] + " " + p) <= largura:
			linhas[-1] += " " + p
		else:
			linhas.append(p)
	return linhas


## Uma ponta solta, que abana à volta de um ponto: "mole": {"pivo": [x, y], "forca": 1}.
## As peças da mesma lista com o mesmo pivô ficam juntas.
static func _solta(m: Dictionary, pai: Node3D) -> Node3D:
	var nome := "Mole_%d_%d" % [int(m.pivo[0]), int(m.pivo[1])]
	var no: Node3D = pai.get_node_or_null(nome)
	if no == null:
		no = Node3D.new()
		no.name = nome
		no.position = Vector3(m.pivo[0], m.pivo[1], 0) * ESCALA
		no.set_meta("mole", m.get("forca", 1.0))
		pai.add_child(no)
	return no


static func _efeito(d: Dictionary, pai: Node3D, cor: Color, z: float) -> void:
	if d.efeito != "fumo":
		push_error("Efeito desconhecido numa peça: %s" % d.efeito)
		return
	var no := Fumo.new()
	no.preparar(d, cor)
	no.position = Vector3(d.em[0], d.em[1], z) * ESCALA
	pai.add_child(no)


# --- Formas ---------------------------------------------------------------

static func poligonos(d: Dictionary) -> Array[PackedVector2Array]:
	var saida: Array[PackedVector2Array] = []
	if d.has("pontos"):
		saida.append(_pontos(d))
	elif d.has("elipse"):
		var e: Array = d.elipse
		saida.append(elipse(Vector2(e[0], e[1]), Vector2(e[2], e[3]), int(d.get("lados", 16))))
	elif d.has("ret"):
		saida.append(_retangulo(d.ret, float(d.get("canto", 0))))
	elif d.has("rets"):
		# Muitos rectângulos da mesma cor numa peça só, como os tijolos de um muro.
		for r: Array in d.rets:
			saida.append(_retangulo(r, 0.0))
	elif d.has("linha"):
		saida.append_array(linha(_vetores(d.linha), float(d.get("largura", 8)), d.get("redonda", true)))
	elif d.has("anel"):
		saida.append_array(_anel(d.anel, int(d.get("lados", 18))))
	elif d.has("flor"):
		saida.append(_flor(d.flor))
	elif d.has("gota"):
		var g: Array = d.gota
		var c := Vector2(g[0], g[1])
		var r: float = g[2]
		saida.append(PackedVector2Array([c + Vector2(0, r * 1.9), c + Vector2(-r * 0.6, r * 0.6),
			c + Vector2(-r, -r * 0.2), c + Vector2(-r * 0.6, -r * 0.85), c + Vector2(0, -r),
			c + Vector2(r * 0.6, -r * 0.85), c + Vector2(r, -r * 0.2), c + Vector2(r * 0.6, r * 0.6)]))
	else:
		push_error("Peça sem forma: %s" % d)
	if d.has("rodar"):
		var ang := deg_to_rad(float(d.rodar))
		for i in saida.size():
			var c := _centro(saida[i])
			for j in saida[i].size():
				saida[i][j] = c + (saida[i][j] - c).rotated(ang)
	return _tremer(saida, float(d.get("tremor", TREMOR)))


static func _vetores(a: Array) -> PackedVector2Array:
	var p := PackedVector2Array()
	for q: Array in a:
		p.append(Vector2(q[0], q[1]))
	return p


## "espelho": só se desenha a metade direita, de cima para baixo.
## "curva": arredonda. Com tremor ficam as facetas de tesoura; sem ele, a curva sai lisa.
static func _pontos(d: Dictionary) -> PackedVector2Array:
	var p := _vetores(d.pontos)
	if d.get("espelho", false):
		for i in range(p.size() - 1, -1, -1):
			if absf(p[i].x) > 0.01:
				p.append(Vector2(-p[i].x, p[i].y))
	if not d.get("curva", false):
		return p
	var saida := PackedVector2Array()
	var n := p.size()
	var passos := FACETAS if float(d.get("tremor", TREMOR)) > 0.0 else LISA
	for i in n:
		for k in passos:
			saida.append(p[i].cubic_interpolate(p[(i + 1) % n], p[(i - 1 + n) % n], p[(i + 2) % n], float(k) / passos))
	return saida


static func elipse(c: Vector2, r: Vector2, lados := 16) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in lados:
		var a := TAU * (i + 0.5) / lados
		p.append(c + Vector2(cos(a) * r.x, sin(a) * r.y))
	return p


static func _retangulo(r: Array, canto: float) -> PackedVector2Array:
	var x: float = r[0]
	var y: float = r[1]
	var w: float = r[2] * 0.5
	var h: float = r[3] * 0.5
	if canto <= 0.0:
		return PackedVector2Array([Vector2(x - w, y - h), Vector2(x + w, y - h), Vector2(x + w, y + h), Vector2(x - w, y + h)])
	var k := canto
	return PackedVector2Array([Vector2(x - w + k, y - h), Vector2(x + w - k, y - h), Vector2(x + w, y - h + k),
		Vector2(x + w, y + h - k), Vector2(x + w - k, y + h), Vector2(x - w + k, y + h),
		Vector2(x - w, y + h - k), Vector2(x - w, y - h + k)])


static func linha(p: PackedVector2Array, largura: float, redonda := true) -> Array[PackedVector2Array]:
	var fim := Geometry2D.END_ROUND if redonda else Geometry2D.END_BUTT
	var saida: Array[PackedVector2Array] = []
	# A ampliação evita que o Geometry2D arredonde pontas finas em demasiados pontos.
	for q in Geometry2D.offset_polyline(p, largura * 0.5, Geometry2D.JOIN_MITER, fim):
		saida.append(_simplificar(q))
	return saida


static func _simplificar(p: PackedVector2Array) -> PackedVector2Array:
	var saida := PackedVector2Array()
	for q in p:
		if saida.is_empty() or saida[-1].distance_to(q) > 1.2:
			saida.append(q)
	if saida.size() > 3 and saida[0].distance_to(saida[-1]) < 1.2:
		saida.remove_at(saida.size() - 1)
	return saida if saida.size() >= 3 else p


## [x, y, raio_x, raio_y, grossura], feito em duas metades.
static func _anel(a: Array, lados: int) -> Array[PackedVector2Array]:
	var c := Vector2(a[0], a[1])
	var fora := Vector2(a[2], a[3])
	var dentro := fora - Vector2.ONE * float(a[4])
	var saida: Array[PackedVector2Array] = []
	var meio := lados / 2
	for lado in 2:
		var p := PackedVector2Array()
		for i in meio + 1:
			var t := PI * lado + PI * i / meio
			p.append(c + Vector2(cos(t), sin(t)) * fora)
		for i in range(meio, -1, -1):
			var t := PI * lado + PI * i / meio
			p.append(c + Vector2(cos(t), sin(t)) * dentro)
		saida.append(p)
	return saida


static func _flor(f: Array) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in 20:
		var a := TAU * i / 20.0
		p.append(Vector2(f[0], f[1]) + Vector2(cos(a), sin(a)) * float(f[2]) * (0.86 + 0.18 * cos(a * 5.0)))
	return p


static func engrossar(polis: Array[PackedVector2Array], quanto: float) -> Array[PackedVector2Array]:
	var saida: Array[PackedVector2Array] = []
	for p in polis:
		if _area(p) < 0.0:
			p = p.duplicate()
			p.reverse()
		for q in Geometry2D.offset_polygon(p, quanto, Geometry2D.JOIN_ROUND):
			if not Geometry2D.is_polygon_clockwise(q):
				saida.append(_simplificar(q))
	return saida


## O que sobra da peça quando se lhe tira a própria forma, desviada para onde vem a luz.
## O desvio é uma parte da largura da peça, para servir a uma cabeça e a um braço.
static func _lado_escuro(polis: Array[PackedVector2Array], luz: Vector2) -> Array[PackedVector2Array]:
	var saida: Array[PackedVector2Array] = []
	for p in polis:
		var caixa := Rect2(p[0], Vector2.ZERO)
		for q in p:
			caixa = caixa.expand(q)
		var clara := Transform2D(0.0, luz * minf(caixa.size.x, caixa.size.y)) * p
		for q in Geometry2D.clip_polygons(p, clara):
			q = _simplificar(q)
			if not Geometry2D.is_polygon_clockwise(q) and absf(_area(q)) > 30.0:
				saida.append(q)
	return saida


static func _centro(p: PackedVector2Array) -> Vector2:
	var c := Vector2.ZERO
	for q in p:
		c += q
	return c / p.size()


## Tremor de tesoura. É sempre igual para a mesma peça.
static func _tremer(polis: Array[PackedVector2Array], forca: float) -> Array[PackedVector2Array]:
	if forca <= 0.0 or polis.size() != 1:
		return polis
	var acaso := RandomNumberGenerator.new()
	acaso.seed = hash(polis)
	for i in polis[0].size():
		polis[0][i] += Vector2(acaso.randf_range(-1, 1), acaso.randf_range(-1, 1)) * forca
	return polis


# --- Malha ----------------------------------------------------------------

static func malha(polis: Array[PackedVector2Array], espessura := ESPESSURA) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var f := espessura * ESCALA
	for poli in polis:
		var p := poli.duplicate()
		var idx := Geometry2D.triangulate_polygon(p)
		if idx.is_empty():
			push_warning("Não consegui recortar uma peça com %d pontos" % p.size())
			continue
		if _area(p) < 0.0:
			p.reverse()
			idx = Geometry2D.triangulate_polygon(p)
		for i in range(0, idx.size(), 3):
			var a := p[idx[i]] * ESCALA
			var b := p[idx[i + 1]] * ESCALA
			var c := p[idx[i + 2]] * ESCALA
			_triangulo(st, Vector3(a.x, a.y, f), Vector3(b.x, b.y, f), Vector3(c.x, c.y, f), Vector3.BACK)
			_triangulo(st, Vector3(a.x, a.y, 0), Vector3(b.x, b.y, 0), Vector3(c.x, c.y, 0), Vector3.FORWARD)
		for i in p.size():
			var a := p[i] * ESCALA
			var b := p[(i + 1) % p.size()] * ESCALA
			var n := Vector3(b.y - a.y, a.x - b.x, 0).normalized()
			_triangulo(st, Vector3(a.x, a.y, 0), Vector3(b.x, b.y, 0), Vector3(b.x, b.y, f), n)
			_triangulo(st, Vector3(a.x, a.y, 0), Vector3(b.x, b.y, f), Vector3(a.x, a.y, f), n)
	return st.commit()


static func _area(p: PackedVector2Array) -> float:
	var s := 0.0
	for i in p.size():
		s += p[i].cross(p[(i + 1) % p.size()])
	return s * 0.5


## O Godot quer os triângulos no sentido dos ponteiros do relógio.
static func _triangulo(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, n: Vector3) -> void:
	var ordem := [a, c, b] if (b - a).cross(c - a).dot(n) > 0.0 else [a, b, c]
	for v: Vector3 in ordem:
		st.set_normal(n)
		st.add_vertex(v)
