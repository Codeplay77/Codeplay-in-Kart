class_name Story
extends RefCounted
## A história do modo carreira (docs/LORE.md): os capítulos, tocados pela cena scenes/ui/story.tscn,
## e o rival de cada copa.
## Cada quadro tem "img" (assets/story/<img>.jpg) e "lines" ([quem fala, texto]; "" = narração).
## Opcional: "zoom" [início, fim] e "focus" [início, fim] (ponto da imagem, de 0 a 1) para o
## movimento lento de câmera; sem eles, vale o rodízio MOVES de scripts/ui/story_player.gd.

const DIR := "res://assets/story/"
const ORDER := ["prologo", "brisa", "brisa_fim", "trovao", "trovao_fim", "vulcao", "vulcao_fim", "lendaria", "final"]
const OUTRO := {"brisa": "brisa_fim", "trovao": "trovao_fim", "vulcao": "vulcao_fim", "lendaria": "final"}
const SPEAKERS := {
	"Dona Lúcia": Color("#ff9a5c"),
	"Nina Turbo": Color("#3fdde0"),
	"Rex Pistão": Color("#ffd21f"),
	"Zoe Ignição": Color("#ff7a2e"),
	"Lia Nitro": Color("#c58bff"),
}

## Rival de cada copa: larga na pole com kart e cores fixos (os mesmos das ilustrações).
const RIVALS := {
	"brisa": {"name": "Nina Turbo", "kart": {"body": "falcon", "wheels": "turbine", "spoiler": "fin",
		"color_primary": Color("#00c2c7"), "color_secondary": Color("#f4f4f4"), "color_accent": Color("#ff3fa4"),
		"color_rim": Color("#f4f4f4"), "color_suit": Color("#00c2c7"), "color_helmet": Color("#f4f4f4")}},
	"trovao": {"name": "Rex Pistão", "kart": {"body": "brutus", "wheels": "offroad", "spoiler": "twin",
		"color_primary": Color("#121316"), "color_secondary": Color("#ffc400"), "color_accent": Color("#ffc400"),
		"color_rim": Color("#3a3f47"), "color_suit": Color("#121316"), "color_helmet": Color("#ffc400")}},
	"vulcao": {"name": "Zoe Ignição", "kart": {"body": "mantis", "wheels": "classic", "spoiler": "duck",
		"color_primary": Color("#ff6a00"), "color_secondary": Color("#3a3f47"), "color_accent": Color("#e8202a"),
		"color_rim": Color("#121316"), "color_suit": Color("#e8202a"), "color_helmet": Color("#ff6a00")}},
	"lendaria": {"name": "Lia Nitro", "kart": {"body": "titan", "wheels": "neon", "spoiler": "halo",
		"color_primary": Color("#8a2be2"), "color_secondary": Color("#d4af37"), "color_accent": Color("#f4f4f4"),
		"color_rim": Color("#d4af37"), "color_suit": Color("#8a2be2"), "color_helmet": Color("#d4af37")}},
}

const CHAPTERS := {
	"prologo": {"name": "Prólogo: o convite", "title": "PRÓLOGO", "subtitle": "O convite",
		"music": "v2/empty_stretch.ogg", "shots": [
		{"img": "prologo_1", "lines": [["", "Uma oficina de kart no interior. Domingo à noite."]]},
		{"img": "prologo_2", "lines": [
			["Dona Lúcia", "Esse Vortex foi meu. Parei de correr porque nunca tive patrocínio."],
			["Dona Lúcia", "Ficou vinte anos debaixo dessa lona. Hoje ele volta para a pista."],
		]},
		{"img": "prologo_3", "lines": [["Dona Lúcia", "Chegou um convite do Circuito Codeplay. Um piloto se machucou e sobrou uma vaga."]]},
		{"img": "prologo_4", "lines": [["Dona Lúcia", "Quatro copas pelo mundo, contra as melhores equipes. E a vaga é sua."]]},
		{"img": "prologo_5", "lines": [
			["Dona Lúcia", "Eu cuido do kart. Você cuida da pista."],
			["Dona Lúcia", "Regra da casa: terminou no pódio, a gente segue para a próxima copa."],
		]},
		{"img": "prologo_6", "lines": [["", "Primeira parada: Copa Brisa."]]},
	]},
	"brisa": {"name": "Copa Brisa: primeira etapa", "title": "COPA BRISA", "subtitle": "Primeira etapa",
		"music": "v2/happy_ukulele_island_surfing.ogg", "shots": [
		{"img": "brisa_1", "lines": [["", "Vale do Pôr do Sol, Dunas Douradas, Praia Coqueiral e Bosque Outonal."]]},
		{"img": "brisa_2", "lines": [["Nina Turbo", "Você é da oficina da Lúcia? Que fofo. Eu sou a Nina Turbo."]]},
		{"img": "brisa_3", "lines": [["Nina Turbo", "Essa copa é minha desde o kart mirim. Vai se acostumando com a minha traseira."]]},
	]},
	"brisa_fim": {"name": "Copa Brisa: o pódio", "shots": [
		{"img": "brisa_fim_1", "lines": [["Nina Turbo", "Tá bom, você anda. Admito."]]},
		{"img": "brisa_fim_2", "lines": [["Dona Lúcia", "Duas marcas ligaram querendo patrocinar. Tem peça nova esperando na garagem."]]},
		{"img": "brisa_fim_3", "lines": [["Nina Turbo", "Na Copa Trovão é outra conversa. Cuidado com o Rex Pistão."]]},
	]},
	"trovao": {"name": "Copa Trovão: segunda etapa", "title": "COPA TROVÃO", "subtitle": "Segunda etapa",
		"music": "v2/black_diamond.ogg", "shots": [
		{"img": "trovao_1", "lines": [["", "Pico Nevado, Cânion Vermelho, Avenida Neon e Charneca da Névoa."]]},
		{"img": "trovao_2", "lines": [["Rex Pistão", "Vinte anos de Circuito. Já vi muito estreante chegar empolgado e ir embora na primeira chuva."]]},
		{"img": "trovao_3", "lines": [["Rex Pistão", "Aqui ninguém me passa por fora. Ninguém."]]},
		{"img": "trovao_4", "lines": [["Dona Lúcia", "Neve, terra, asfalto molhado e neblina. Freia antes e acelera cedo."]]},
	]},
	"trovao_fim": {"name": "Copa Trovão: respeito", "shots": [
		{"img": "trovao_fim_1", "lines": [["Rex Pistão", "Você me passou por dentro na última volta. Limpo. Respeito."]]},
		{"img": "trovao_fim_2", "lines": [["Rex Pistão", "Na Copa Vulcão o problema não é piloto: é o calor, a areia e o gelo. O kart sofre."]]},
	]},
	"vulcao": {"name": "Copa Vulcão: noite na oficina", "title": "COPA VULCÃO", "subtitle": "Terceira etapa",
		"music": "v2/synesthesia.ogg", "shots": [
		{"img": "vulcao_1", "lines": [["", "Cratera Ardente, Oásis Escondido, Ilha dos Ventos e Geleira Cristal."]]},
		{"img": "vulcao_2", "lines": [["Dona Lúcia", "O motor esquentou demais no treino. Vai ser uma noite longa."]]},
		{"img": "vulcao_3", "lines": [["Zoe Ignição", "Posso ajudar? Sou a Zoe. Vi seus dados: você freia tarde demais nas curvas de areia."]]},
		{"img": "vulcao_4", "lines": [["Zoe Ignição", "Entra mais devagar para sair mais rápido. É física, não coragem."]]},
	]},
	"vulcao_fim": {"name": "Copa Vulcão: saída de curva", "shots": [
		{"img": "vulcao_fim_1", "lines": [["Zoe Ignição", "Viu? Saída de curva é tudo."]]},
		{"img": "vulcao_fim_2", "lines": [["Dona Lúcia", "Vaga garantida na Copa Lendária. A grande final."]]},
		{"img": "vulcao_fim_3", "lines": [["Zoe Ignição", "Só tem um problema: a Lia Nitro. Tricampeã. Ela não perde final."]]},
	]},
	"lendaria": {"name": "Copa Lendária: a grande final", "title": "COPA LENDÁRIA", "subtitle": "A grande final",
		"music": "v2/raspberry_jam.ogg", "shots": [
		{"img": "lendaria_1", "lines": [["", "Metrópole Noturna, Desfiladeiro do Eco, Floresta Ancestral e Coração do Vulcão."]]},
		{"img": "lendaria_2", "lines": [
			["Lia Nitro", "Então você é o nome novo do Circuito. Muita gente chega até aqui."],
			["Lia Nitro", "Ninguém sai com o meu título."],
		]},
		{"img": "lendaria_3", "lines": [["Dona Lúcia", "Quatro corridas, e só o ouro vale o título. Corre como no kartódromo."]]},
	]},
	"final": {"name": "Fim de temporada", "title": "O TÍTULO", "subtitle": "Fim de temporada",
		"music": "v2/podium_funky_victory_loop.ogg", "shots": [
		{"img": "final_1", "lines": [["", "Coração do Vulcão. Última volta da temporada."]]},
		{"img": "final_2", "lines": [["", "Bandeira quadriculada. O título do Circuito Codeplay é seu."]]},
		{"img": "final_3", "lines": [["Lia Nitro", "Bela corrida. Ano que vem eu quero revanche."]]},
		{"img": "final_4", "lines": [["Dona Lúcia", "Vinte anos esperando ver esse Vortex num pódio. Valeu cada noite na oficina."]]},
		{"img": "final_5", "lines": [
			["Nina Turbo", "Próxima temporada, a Copa Brisa volta a ser minha!"],
			["Rex Pistão", "E na Copa Trovão eu continuo fechando a porta."],
			["Zoe Ignição", "Já anotei o acerto para o ano que vem."],
		]},
		{"img": "final_6", "lines": [["", "Fim da temporada. Obrigado por jogar Codeplay in Kart!"]]},
	]},
}


## {"name", "config"} do rival da copa, ou {} se ela não tiver rival.
static func rival(cup_id: String) -> Dictionary:
	if not RIVALS.has(cup_id):
		return {}
	var cfg := KartCatalog.default_config()
	cfg.merge(RIVALS[cup_id].kart, true)
	cfg.driver_name = RIVALS[cup_id].name
	return {"name": RIVALS[cup_id].name, "config": cfg}


## Capítulos que abrem a copa e ainda não foram vistos (o prólogo vem antes da primeira copa jogada).
static func intro(cup_id: String, seen: Array) -> Array:
	return ["prologo", cup_id].filter(func(id: String) -> bool: return CHAPTERS.has(id) and not id in seen)


## O capítulo depois do pódio, ou "" se não houver ou se já foi visto. O final pede o ouro.
static func outro(cup_id: String, trophy: int, seen: Array) -> String:
	var id: String = OUTRO.get(cup_id, "")
	if id == "" or id in seen or trophy <= 0 or (id == "final" and trophy != 1):
		return ""
	return id
