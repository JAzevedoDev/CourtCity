class_name TextoJson
extends RefCounted
## Muda um valor num JSON sem mexer no resto do texto: os espaços, as linhas e a ordem dos
## campos ficam como quem escreveu os deixou, e no Git só aparece o que mudou.
##
## Um caminho é uma lista como ["partes", 2, "falas", 5, "expressao"].

const NAO_HA := Vector2i(-1, -1)


## Onde está um valor no texto: [princípio, fim). NAO_HA se não existir.
static func achar(t: String, caminho: Array) -> Vector2i:
	var i := _espacos(t, 0)
	for passo: Variant in caminho:
		var filhos := _filhos(t, i)
		var achado := -1
		for n in filhos.size():
			if (passo is int and passo == n and t[i] == "[") or (passo is String and filhos[n].chave == passo):
				achado = filhos[n].valor
		if achado < 0:
			return NAO_HA
		i = achado
	return Vector2i(i, _fim(t, i))


## O texto de um valor, tal como está escrito.
static func ler(t: String, caminho: Array) -> String:
	var onde := achar(t, caminho)
	return "" if onde == NAO_HA else t.substr(onde.x, onde.y - onde.x)


## Põe um valor. Se o campo não existir, acrescenta-o, logo a seguir ao primeiro.
static func por(t: String, caminho: Array, valor: Variant) -> String:
	return por_texto(t, caminho, escrever(valor))


static func por_texto(t: String, caminho: Array, novo: String) -> String:
	var onde := achar(t, caminho)
	if onde != NAO_HA:
		return t.left(onde.x) + novo + t.substr(onde.y)
	var pai := caminho.slice(0, -1)
	onde = achar(t, pai)
	if onde == NAO_HA:
		return por_texto(t, pai, "{%s: %s}" % [JSON.stringify(caminho[-1]), novo])
	var filhos := _filhos(t, onde.x)
	var par: String = novo if caminho[-1] is int else "%s: %s" % [JSON.stringify(caminho[-1]), novo]
	if filhos.is_empty():
		return t.left(onde.x + 1) + par + t.substr(onde.y - 1)
	var depois: int = filhos[-1 if caminho[-1] is int else 0].fim
	return t.left(depois) + ", " + par + t.substr(depois)


## Tira um campo ou um elemento de uma lista, com a sua vírgula.
static func tirar(t: String, caminho: Array) -> String:
	var pai := achar(t, caminho.slice(0, -1))
	if pai == NAO_HA:
		return t
	var filhos := _filhos(t, pai.x)
	for n in filhos.size():
		if (caminho[-1] is int and caminho[-1] == n) or (caminho[-1] is String and filhos[n].chave == caminho[-1]):
			if n > 0:
				return t.left(filhos[n - 1].fim) + t.substr(filhos[n].fim)
			return t.left(filhos[n].de) + t.substr(filhos[1].de if filhos.size() > 1 else filhos[n].fim)
	return t


## Acrescenta um elemento a uma lista, depois do que está no caminho e alinhado com ele.
static func juntar_depois(t: String, caminho: Array, novo: String) -> String:
	var onde := achar(t, caminho)
	var linha := t.rfind("\n", onde.x) + 1
	var margem := t.substr(linha, onde.x - linha)
	if margem.strip_edges() != "":
		return t.left(onde.y) + ", " + novo + t.substr(onde.y)
	var muda := "\r\n" if linha > 1 and t[linha - 2] == "\r" else "\n"
	return t.left(onde.y) + "," + muda + margem + novo.replace("\n", muda + margem) + t.substr(onde.y)


## Troca dois elementos seguidos de uma lista: o do caminho e o que vem depois.
static func trocar_com_seguinte(t: String, caminho: Array) -> String:
	var a := achar(t, caminho)
	var b := achar(t, caminho.slice(0, -1) + [caminho[-1] + 1])
	if a == NAO_HA or b == NAO_HA:
		return t
	return t.left(a.x) + t.substr(b.x, b.y - b.x) + t.substr(a.y, b.x - a.y) + t.substr(a.x, a.y - a.x) + t.substr(b.y)


## Um valor numa linha só, com espaços depois dos dois pontos e das vírgulas.
static func escrever(v: Variant) -> String:
	if v is Dictionary:
		return "{" + ", ".join(PackedStringArray(v.keys().map(func(k: Variant) -> String: return JSON.stringify(str(k)) + ": " + escrever(v[k])))) + "}"
	if v is Array:
		return "[" + ", ".join(PackedStringArray(v.map(func(x: Variant) -> String: return escrever(x)))) + "]"
	if v is float:
		return str(int(v)) if v == floorf(v) and absf(v) < 1e15 else str(snappedf(v, 0.0001))
	return JSON.stringify(v)


## Os elementos de um objecto ou de uma lista: {"chave", "de", "valor", "fim"}.
static func _filhos(t: String, i: int) -> Array[Dictionary]:
	var saida: Array[Dictionary] = []
	var objecto := t[i] == "{"
	if not objecto and t[i] != "[":
		return saida
	i = _espacos(t, i + 1)
	while i < t.length() and t[i] != "}" and t[i] != "]":
		var d := {"chave": "", "de": i, "valor": i, "fim": i}
		if objecto:
			var f := _fim(t, i)
			d.chave = str(JSON.parse_string(t.substr(i, f - i)))
			d.valor = _espacos(t, _espacos(t, f) + 1)
		d.fim = _fim(t, d.valor)
		saida.append(d)
		i = _espacos(t, d.fim)
		if i < t.length() and t[i] == ",":
			i = _espacos(t, i + 1)
	return saida


static func _espacos(t: String, i: int) -> int:
	while i < t.length() and t.unicode_at(i) <= 32:
		i += 1
	return i


## Onde acaba o valor que começa em i.
static func _fim(t: String, i: int) -> int:
	var fundo := 0
	while i < t.length():
		var c := t.unicode_at(i)
		if c == 34:
			i += 1
			while i < t.length() and t.unicode_at(i) != 34:
				i += 2 if t.unicode_at(i) == 92 else 1
			i += 1
			if fundo == 0:
				return i
			continue
		if c == 123 or c == 91:
			fundo += 1
		elif c == 125 or c == 93:
			fundo -= 1
			if fundo <= 0:
				return i + 1 if fundo == 0 else i
		elif fundo == 0 and (c == 44 or c <= 32):
			return i
		i += 1
	return i
