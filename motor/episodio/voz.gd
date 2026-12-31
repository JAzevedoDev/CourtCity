class_name VozDoBoneco
extends RefCounted
## Tira de um áudio o que o boneco precisa: onde começa e acaba a voz, que boca pôr em cada
## passo de 1/12 s e quanto a abrir.
##
## O texto diz que sons vêm e por que ordem; o áudio diz quando. As vogais ouvem-se alto, um
## "s" é quase só agudos, e um "p" fecha a boca e cala-se por um instante. Procura-se a maneira
## de encaixar os sons do texto no áudio que melhor respeita isto.

const PASSOS := 12.0
## Pedaços de áudio por cada passo da animação.
const FINO := 4
## Nível médio de uma voz: -18 dB, somados os dois canais.
const NIVEL := 0.178
## Quanto dura cada som, em pedaços: [o mais curto, o normal, o mais comprido].
const DEMORA := {"a": [2, 5, 14], "ei": [2, 4, 12], "o": [2, 5, 13], "u": [2, 4, 11],
	"mbp": [2, 3, 6], "fv": [2, 4, 7], "l": [1, 2, 6], "st": [1, 3, 8], "fechada": [0, 3, 60]}
## Entre os sons de um passo, ganha o que mais se nota na boca.
const NOTA_SE := {"mbp": 6.0, "fv": 3.0, "a": 1.5, "o": 1.5, "u": 1.3, "ei": 1.0, "l": 0.8, "st": 0.7, "fechada": 0.6}

static var _etiqueta: RegEx

var inicio := 0.0
var duracao := 0.0
## Quantos decibéis faltam para a voz ficar ao nível de todas as outras.
var ganho_db := 0.0
var bocas := PackedStringArray()
## Quanto abrir a boca em cada passo: 1 é o normal.
var aberturas := PackedFloat32Array()


## Tira as indicações de tom entre parênteses rectos, como "[whispers]". São para o ElevenLabs
## (modelos v3 e v4) e não se lêem nem se escrevem nas legendas.
static func sem_etiquetas(texto: String) -> String:
	if not "[" in texto:
		return texto
	if _etiqueta == null:
		_etiqueta = RegEx.create_from_string("(?:\\s*\\[[^\\]]*\\])+\\s*")
	return _etiqueta.sub(texto, " ", true).strip_edges()


static func de_audio(som: AudioStream, texto: String) -> VozDoBoneco:
	texto = sem_etiquetas(texto)
	var v := VozDoBoneco.new()
	var medida := _medir(som)
	var niveis: PackedFloat32Array = medida[0]
	var agudos: PackedFloat32Array = medida[1]
	var pico := 0.0
	for n in niveis:
		pico = maxf(pico, n)
	if pico <= 0.0001:
		push_warning("Áudio sem voz: %s" % som.resource_path)
		return de_texto(texto)
	var primeiro := -1
	var ultimo := 0
	var com_voz := 0
	var energia := 0.0
	for i in niveis.size():
		if niveis[i] > pico * 0.08:
			if primeiro < 0:
				primeiro = i
			ultimo = i
			com_voz += 1
			energia += niveis[i] * niveis[i]
	# Começa num passo certo, para a boca e o som ficarem a par.
	primeiro -= primeiro % FINO
	var n := ultimo + 1 - primeiro
	n += (FINO - n % FINO) % FINO
	var alto := PackedFloat32Array()
	var agudo := PackedFloat32Array()
	for i in n:
		var k := mini(primeiro + i, niveis.size() - 1)
		alto.append(clampf(niveis[k] / (pico * 0.7), 0.0, 1.0))
		agudo.append(agudos[k])
	v._juntar(_encaixar(sons_do_texto(texto), alto, agudo), alto)
	v.ganho_db = clampf(linear_to_db(NIVEL / sqrt(energia / com_voz)), -18.0, 18.0)
	v.inicio = primeiro / (PASSOS * FINO)
	v.duracao = n / (PASSOS * FINO)
	return v


## Sem áudio, para ensaiar um guião antes de haver vozes.
static func de_texto(texto: String) -> VozDoBoneco:
	texto = sem_etiquetas(texto)
	var v := VozDoBoneco.new()
	v.bocas = Personagem.bocas_do_texto(texto)
	v.aberturas.resize(v.bocas.size())
	v.aberturas.fill(1.0)
	v.duracao = v.bocas.size() / PASSOS
	return v


## Os sons de uma frase, pela ordem. Junta as letras que fazem um som só e salta as mudas.
static func sons_do_texto(texto: String) -> PackedStringArray:
	var t := texto.to_lower()
	for troca: Array in [["qu", "k"], ["gue", "ge"], ["gui", "gi"], ["lh", "l"], ["nh", "n"], ["ch", "x"], ["ph", "f"],
			["th", "s"], ["sh", "x"], ["rr", "r"], ["ss", "s"], ["ão", "au"], ["õe", "oi"], ["ou", "o"], ["ck", "k"], ["ee", "i"], ["oo", "u"], ["h", ""]]:
		t = t.replace(troca[0], troca[1])
	var saida := PackedStringArray(["fechada"])
	for i in t.length():
		var c := t[i]
		var fim := i + 1 >= t.length() or not _letra(t[i + 1])
		var b := ""
		if c in "aáàâã": b = "a"
		elif c == "o" and fim: b = "u"  # "caso" acaba em u
		elif c in "eéêiíy": b = "ei"
		elif c in "oóôõ": b = "o"
		elif c in "uúüw": b = "u"
		elif c in "mbp": b = "" if c == "m" and fim else "mbp"  # em "bem", o m só dá o nariz
		elif c in "fv": b = "fv"
		elif c in "lr": b = "l"
		elif c in "stxzcçjgkqdn": b = "st"
		elif not _letra(c) and c != "'": b = "fechada"
		if b != "" and saida[-1] != b:
			saida.append(b)
	if saida[-1] != "fechada":
		saida.append("fechada")
	return saida


static func _letra(c: String) -> bool:
	return c.to_upper() != c


## O caminho mais barato por todos os sons, sem voltar atrás. Devolve o som de cada pedaço.
static func _encaixar(sons: PackedStringArray, alto: PackedFloat32Array, agudo: PackedFloat32Array) -> PackedStringArray:
	var n := alto.size()
	var m := sons.size()
	var normal := 0.0
	for s in sons:
		normal += float(DEMORA[s][1]) if s != "fechada" else 0.0
	# Quem fala depressa encurta tudo por igual.
	var ritmo := clampf(n / maxf(normal, 1.0), 0.4, 2.2)
	# Custo somado de estar em cada som até cada pedaço.
	var soma: Array[PackedFloat32Array] = []
	for s in sons:
		var linha := PackedFloat32Array([0.0])
		for i in n:
			linha.append(linha[i] + _custo(s, alto[i], agudo[i]))
		soma.append(linha)
	const CARO := 1.0e9
	var melhor := PackedFloat32Array()
	melhor.resize(n + 1)
	melhor.fill(CARO)
	melhor[0] = 0.0
	var veio: Array[PackedInt32Array] = []
	for j in m:
		var d: Array = DEMORA[sons[j]]
		var curto := int(floorf(d[0] * minf(ritmo, 1.0)))
		var certo := maxf(d[1] * ritmo, 1.0)
		var longo := int(ceilf(d[2] * maxf(ritmo, 1.0)))
		var agora := PackedFloat32Array()
		agora.resize(n + 1)
		agora.fill(CARO)
		var de := PackedInt32Array()
		de.resize(n + 1)
		for i in n + 1:
			for q in range(curto, mini(longo, i) + 1):
				var antes := melhor[i - q]
				if antes >= CARO:
					continue
				var fora := 0.0 if sons[j] == "fechada" else absf(q - certo) / certo * 0.5
				var c := antes + soma[j][i] - soma[j][i - q] + fora
				if c < agora[i]:
					agora[i] = c
					de[i] = i - q
		melhor = agora
		veio.append(de)
	var saida := PackedStringArray()
	saida.resize(n)
	if melhor[n] >= CARO:
		# O áudio não tem nada a ver com o texto: reparte por igual.
		for i in n:
			saida[i] = sons[mini(i * m / n, m - 1)] if alto[i] > 0.12 else "fechada"
		return saida
	var i := n
	for j in range(m - 1, -1, -1):
		for k in range(veio[j][i], i):
			saida[k] = sons[j]
		i = veio[j][i]
	return saida


static func _custo(som: String, alto: float, agudo: float) -> float:
	match som:
		"fechada":
			return alto * 2.4
		"mbp":
			return alto * 1.3 + agudo * 0.4
		"st":
			return (1.0 - agudo) * 0.7
		"fv":
			return absf(alto - 0.3) * 0.7 + (1.0 - agudo) * 0.4
		"l":
			return absf(alto - 0.55) * 0.6 + agudo * 0.4
		"a":
			return (1.0 - alto) * 1.1 + agudo * 0.9
		_:
			return (1.0 - alto) * 0.9 + agudo * 0.8


## De pedaços finos para os 12 passos por segundo.
func _juntar(sons: PackedStringArray, alto: PackedFloat32Array) -> void:
	for p in sons.size() / FINO:
		var pesos := {}
		var forca := 0.0
		for i in range(p * FINO, (p + 1) * FINO):
			var s := sons[i] if alto[i] > 0.05 or sons[i] == "mbp" else "fechada"
			pesos[s] = float(pesos.get(s, 0.0)) + float(NOTA_SE[s]) * (0.4 + (alto[i] if s != "mbp" else 0.6))
			forca = maxf(forca, alto[i])
		var ganha := "fechada"
		for s: String in pesos:
			if pesos[s] > float(pesos.get(ganha, 0.0)):
				ganha = s
		bocas.append(ganha)
		aberturas.append(lerpf(0.62, 1.25, smoothstep(0.1, 0.95, forca)))


## Em cada pedaço, quanto se ouve e que parte disso são agudos (de 0 a 1).
static func _medir(som: AudioStream) -> Array:
	var niveis := PackedFloat32Array()
	var agudos := PackedFloat32Array()
	var leitor := som.instantiate_playback()
	leitor.start(0.0)
	var ritmo := AudioServer.get_mix_rate()
	var n := int(ritmo / (PASSOS * FINO))
	var antes := 0.0
	var sobra := 0.0
	for i in int(ceilf(som.get_length() * PASSOS * FINO)):
		# Sem isto, os pedaços arredondados iam-se adiantando ao som.
		sobra += ritmo / (PASSOS * FINO) - n
		var quantos := n + int(sobra)
		sobra -= int(sobra)
		var soma := 0.0
		var muda := 0.0
		for q in leitor.mix_audio(1.0, quantos):
			soma += q.length_squared()
			muda += (q.x - antes) * (q.x - antes)
			antes = q.x
		niveis.append(sqrt(soma / quantos))
		# Um som grave muda pouco de uma amostra para a outra; um "s" muda quase tudo.
		agudos.append(smoothstep(0.12, 0.6, sqrt(2.0 * muda / maxf(soma, 1e-9)) * ritmo / 44100.0))
	leitor.stop()
	return [niveis, agudos]
