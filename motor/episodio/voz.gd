class_name VozDoBoneco
extends RefCounted
## Tira de um áudio o que o boneco precisa: onde começa e acaba a voz e que boca pôr em
## cada passo de 1/12 s. O volume diz quando a boca mexe; o texto diz que forma tem.

const PASSOS := 12.0
## Nível médio de uma voz: -18 dB, somados os dois canais.
const NIVEL := 0.178

var inicio := 0.0
var duracao := 0.0
## Quantos decibéis faltam para a voz ficar ao nível de todas as outras.
var ganho_db := 0.0
var bocas := PackedStringArray()


static func de_audio(som: AudioStream, texto: String) -> VozDoBoneco:
	var v := VozDoBoneco.new()
	var niveis := _niveis(som)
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
		if niveis[i] > pico * 0.1:
			if primeiro < 0:
				primeiro = i
			ultimo = i
			com_voz += 1
			energia += niveis[i] * niveis[i]
	var formas := _formas(texto)
	var k := 0
	for i in range(primeiro, ultimo + 1):
		if niveis[i] > pico * 0.1:
			v.bocas.append(formas[mini(k * formas.size() / com_voz, formas.size() - 1)])
			k += 1
		else:
			v.bocas.append("fechada")
	v.ganho_db = clampf(linear_to_db(NIVEL / sqrt(energia / com_voz)), -18.0, 18.0)
	v.inicio = primeiro / PASSOS
	v.duracao = (ultimo + 1 - primeiro) / PASSOS
	return v


## Sem áudio, para ensaiar um guião antes de haver vozes.
static func de_texto(texto: String) -> VozDoBoneco:
	var v := VozDoBoneco.new()
	v.bocas = Personagem.bocas_do_texto(texto)
	v.duracao = v.bocas.size() / PASSOS
	return v


static func _formas(texto: String) -> PackedStringArray:
	var f := PackedStringArray()
	for b in Personagem.bocas_do_texto(texto):
		if b != "fechada":
			f.append(b)
	if f.is_empty():
		f.append("a")
	return f


static func _niveis(som: AudioStream) -> PackedFloat32Array:
	var saida := PackedFloat32Array()
	var leitor := som.instantiate_playback()
	leitor.start(0.0)
	var n := int(AudioServer.get_mix_rate() / PASSOS)
	for i in int(ceilf(som.get_length() * PASSOS)):
		var soma := 0.0
		for q in leitor.mix_audio(1.0, n):
			soma += q.length_squared()
		saida.append(sqrt(soma / n))
	leitor.stop()
	return saida
