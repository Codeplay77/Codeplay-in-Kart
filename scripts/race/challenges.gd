class_name Challenges
extends RefCounted
## Desafios de uma corrida só, offline (corrida rápida, carreira e contra o relógio). Cada um libera
## uma cor ou peça; está feito quem já tem a recompensa em GameState.progress.unlocked.

const MIN_RIVALS := 3 # vitória e pódio só contam com adversários de verdade

const LIST := {
	"volante": {"name": "Só no volante", "desc": "Vença sem usar nenhum item.", "reward": "color:champanhe"},
	"intocavel": {"name": "Intocável", "desc": "Vença sem rodar com nenhum item.", "reward": "color:menta"},
	"pes_secos": {"name": "Pneus secos", "desc": "Suba ao pódio sem derrapar em nenhuma mancha.", "reward": "color:petroleo"},
	"mestre_drift": {"name": "Mestre do drift", "desc": "Chegue 5 vezes ao drift roxo na mesma corrida.", "reward": "wheels:star"},
	"mira": {"name": "Mira certa", "desc": "Acerte 5 adversários na mesma corrida.", "reward": "color:coral"},
	"vacuo": {"name": "Na cola", "desc": "Pegue o vácuo 6 vezes na mesma corrida.", "reward": "color:lavanda"},
	"espelho": {"name": "Outro lado do espelho", "desc": "Vença numa pista espelhada.", "reward": "color:vinho"},
	"fantasma": {"name": "Caça-fantasma", "desc": "No contra o relógio, bata um recorde de outra corrida.", "reward": "spoiler:rocket"},
}


## `s`: RaceManager.stats no fim da corrida.
static func done(s: Dictionary) -> Array[String]:
	var raced: bool = s.rivals >= MIN_RIVALS
	var won: bool = raced and s.place == 1
	var met := {
		"volante": won and s.items == 0,
		"intocavel": won and s.hits == 0,
		"pes_secos": raced and s.place <= 3 and s.slips == 0,
		"mestre_drift": s.purple >= 5,
		"mira": s.scored >= 5,
		"vacuo": s.drafts >= 6,
		"espelho": won and s.mirrored,
		"fantasma": s.beat_ghost,
	}
	var out: Array[String] = []
	out.assign(LIST.keys().filter(func(id: String) -> bool: return met[id]))
	return out


## Nome do desafio que libera `reward` ("wheels:star"), ou "" se não é recompensa de desafio.
static func name_for(reward: String) -> String:
	for id: String in LIST:
		if LIST[id].reward == reward:
			return LIST[id].name
	return ""
