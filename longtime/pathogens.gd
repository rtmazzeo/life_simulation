class_name PathogenModel
extends RefCounted
## Três patógenos FICTÍCIOS, transmitidos inicialmente por mosquitos.
## Não representam nenhum agente real: todos os números são parâmetros de jogo.
##
## Por patógeno: 1 linhagem global com características que mutam (virulência,
## eficiência pelo vetor, transmissão direta, afinidade por cada espécie).
## Por região e espécie: fração infectada, imune e resistência herdada do hospedeiro.

enum { RESPIRATORY, LOCOMOTOR, NERVOUS, COUNT }
const NAMES := ["Sufoco Cinzento", "Rigor Vítreo", "Febre Muda"]
const SYSTEMS := ["respiratório", "locomotor", "nervoso"]
## Letalidade relativa em um humano hipotético (ajuste do autor).
const LETHALITY := [1.0, 0.6, 1.2]

const GAMMA_H := 1.0      # recuperação dos hospedeiros, por ano
const GAMMA_M := 6.0      # o mosquito deixa de ser infectante, por ano
const OMEGA := 0.3        # perda da imunidade, por ano
const BITES := 8.0        # picadas por ano (escala)
const DIRECT := 4.0       # contatos diretos por ano (escala)
const SUBSTEPS := 3
const SEED_YEAR := 500
const SPILLOVER := 1.0 / 5000.0
const AFFINITY_BUDGET := 3.2   # quem infecta muitas espécies perde eficiência em cada uma

# Índice = espécie (TREE, NEPENTHES, MOSQUITO, DRAGONFLY, FISH, BEETLE, ROACH, RODENT, CENTIPEDE, NEUTRAL)
const BITE_PREF := [0.0, 0.0, 0.0, 0.05, 0.1, 0.05, 0.05, 1.0, 0.6, 1.0]
const EFFECT := [0.0, 0.0, 0.1, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0]   # o mosquito tolera o patógeno
const BITE_HOSTS := [Species.DRAGONFLY, Species.FISH, Species.BEETLE, Species.ROACH,
	Species.RODENT, Species.CENTIPEDE, Species.NEUTRAL]

var sim: LongSim
var rng: RandomNumberGenerator
var inf := PackedFloat64Array()
var imm := PackedFloat64Array()
var res := PackedFloat64Array()
var burden := PackedFloat64Array()   # [p * REGIONS + r]: soma da infecção na região
var vir: Array[float] = [0.12, 0.10, 0.18]
var eff: Array[float] = [0.8, 0.8, 0.8]
var direct: Array[float] = [0.05, 0.0, 0.0]
var aff: Array = []
var jumped: Array = []

func _init(owner: LongSim) -> void:
	sim = owner
	rng = owner.rng
	inf.resize(COUNT * Species.COUNT * LongSim.REGIONS)
	imm.resize(inf.size())
	res.resize(inf.size())
	burden.resize(COUNT * LongSim.REGIONS)
	for p in COUNT:
		var a := PackedFloat64Array()
		a.resize(Species.COUNT)
		for s in range(2, Species.COUNT):
			a[s] = 0.02
		a[Species.MOSQUITO] = 0.9
		a[Species.RODENT] = 0.8
		a[Species.CENTIPEDE] = 0.6
		a[Species.NEUTRAL] = 0.05
		aff.append(a)
		var seen := {}
		for s in range(2, Species.COUNT):
			if a[s] >= 0.3:
				seen[s] = true
		jumped.append(seen)

func _k(p: int, s: int, r: int) -> int:
	return (p * Species.COUNT + s) * LongSim.REGIONS + r

func step(year: int) -> void:
	if year == SEED_YEAR:
		for p in COUNT:
			_introduce(p, 4, 0.05, year, "Introdução inicial")
	elif year > SEED_YEAR:
		for p in COUNT:
			if _total_burden(p) < 1e-9 and rng.randf() < SPILLOVER:
				_introduce(p, 1, 0.03, year, "Reemergência")
	if year < SEED_YEAR:
		return
	for p in COUNT:
		if _total_burden(p) >= 1e-9:
			_epidemic(p)
	_mix()
	_evolve_strains(year)
	_resistance()
	for p in COUNT:
		if _total_burden(p) < 1e-9 and sim.extinct_flags[p] == false:
			sim.extinct_flags[p] = true
			sim.events.append([year, "Patógeno erradicado: %s" % NAMES[p]])
		elif _total_burden(p) >= 1e-9:
			sim.extinct_flags[p] = false

func _total_burden(p: int) -> float:
	var total := 0.0
	for r in LongSim.REGIONS:
		total += burden[p * LongSim.REGIONS + r]
	return total

func _introduce(p: int, count: int, amount: float, year: int, label: String) -> void:
	var R := LongSim.REGIONS
	var order: Array = []
	for r in R:
		order.append(r)
	if count == 1:
		var r: int = order[rng.randi() % R]
		_infect_region(p, r, amount)
	else:
		order.sort_custom(func(x, y): return sim.pop[Species.MOSQUITO * R + x] > sim.pop[Species.MOSQUITO * R + y])
		for i in count:
			_infect_region(p, order[i], amount)
	sim.events.append([year, "%s: %s" % [label, NAMES[p]]])

func _infect_region(p: int, r: int, amount: float) -> void:
	inf[_k(p, Species.MOSQUITO, r)] = amount
	inf[_k(p, Species.RODENT, r)] = amount * 0.4
	_update_burden(p)

func _update_burden(p: int) -> void:
	var R := LongSim.REGIONS
	for r in R:
		var total := 0.0
		for s in range(2, Species.COUNT):
			total += inf[_k(p, s, r)]
		burden[p * R + r] = total

func _epidemic(p: int) -> void:
	var v: float = vir[p]
	var e: float = eff[p]
	var d: float = direct[p]
	var a: PackedFloat64Array = aff[p]
	var dt := 1.0 / SUBSTEPS
	var R := LongSim.REGIONS
	var C := Species.COUNT
	var base := p * C * R
	for r in R:
		if burden[p * R + r] < 1e-9:
			continue
		var pm: float = sim.pop[Species.MOSQUITO * R + r]
		var dm := pm / (pm + 1.0)
		var soot_boost := 1.0 + sim.soot[r]
		for sub in SUBSTEPS:
			var hw := 0.0
			var hi := 0.0
			for s in BITE_HOSTS:
				var w: float = BITE_PREF[s] * sim.pop[s * R + r]
				hw += w
				hi += w * inf[base + s * R + r]
			var hbar := hi / maxf(hw, 1e-9)
			var mk := base + Species.MOSQUITO * R + r
			var im := inf[mk]
			im += (BITES * e * a[Species.MOSQUITO] * hbar * (1.0 - im) - GAMMA_M * im) * dt
			im = clampf(im, 0.0, 1.0)
			inf[mk] = im if im > 1e-6 else 0.0
			for s in range(3, C):
				var k := base + s * R + r
				var pop_s: float = sim.pop[s * R + r]
				if pop_s <= 0.0:
					inf[k] = 0.0
					imm[k] = 0.0
					continue
				var i := inf[k]
				var rec := imm[k]
				var dens := pop_s / (pop_s + 1.0)
				var lam: float = a[s] * (1.0 - res[k]) * soot_boost \
					* (BITES * e * BITE_PREF[s] * dm * im + DIRECT * d * dens * i)
				var sus := maxf(1.0 - i - rec, 0.0)
				var m: float = EFFECT[s]
				var new_i := clampf(i + (lam * sus - (GAMMA_H + v * m) * i) * dt, 0.0, 1.0)
				var new_r := clampf(rec + (GAMMA_H * i - OMEGA * rec) * dt, 0.0, 1.0 - new_i)
				inf[k] = new_i if new_i > 1e-6 else 0.0
				imm[k] = new_r

## Infectados se espalham junto com a migração da espécie.
func _mix() -> void:
	var R := LongSim.REGIONS
	for p in COUNT:
		for s in range(2, Species.COUNT):
			var m: float = Species.MIGRATION[s]
			var off := (p * Species.COUNT + s) * R
			var snap := inf.slice(off, off + R)
			for r in R:
				var list: Array = sim.neighbors[r]
				var avg := 0.0
				for n: int in list:
					avg += snap[n]
				avg /= list.size()
				var val := snap[r] + m * (avg - snap[r])
				inf[off + r] = val if val > 1e-6 else 0.0
		_update_burden(p)

func region_effects(r: int, growth: Array, pred: Array, extra: Array) -> void:
	var R := LongSim.REGIONS
	for p in COUNT:
		if burden[p * R + r] < 1e-9:
			continue
		var sev: float = vir[p] / (vir[p] + 0.3)
		for s in range(2, Species.COUNT):
			var x: float = inf[_k(p, s, r)] * EFFECT[s]
			if x <= 0.0:
				continue
			match p:
				RESPIRATORY:
					growth[s] = growth[s] * maxf(1.0 - 0.6 * sev * x, 0.05)
					extra[s] = extra[s] + vir[p] * x
				LOCOMOTOR:
					pred[s] = pred[s] * (1.0 + 2.0 * sev * x)
					growth[s] = growth[s] * maxf(1.0 - 0.3 * sev * x, 0.05)
					extra[s] = extra[s] + 0.5 * vir[p] * x
				NERVOUS:
					growth[s] = growth[s] * maxf(1.0 - 0.5 * sev * x, 0.05)
					extra[s] = extra[s] + 1.5 * vir[p] * x

## Estimativa de quanto o patógeno consegue se manter no ambiente atual.
func fitness(v: float, e: float, d: float, a: PackedFloat64Array) -> float:
	var R := LongSim.REGIONS
	var boost := sqrt(v / 0.15)
	var dur := 1.0 / (GAMMA_H + v)
	var total := 0.0
	for r in R:
		var pm: float = sim.pop[Species.MOSQUITO * R + r]
		var dm := pm / (pm + 1.0)
		var hw := 0.0
		var ha := 0.0
		for s in BITE_HOSTS:
			var w: float = BITE_PREF[s] * sim.pop[s * R + r]
			hw += w
			ha += w * a[s]
		var best := 0.0
		for s in range(3, Species.COUNT):
			var pop_s: float = sim.pop[s * R + r]
			best = maxf(best, a[s] * pop_s / (pop_s + 1.0))
		var r_vec := pow(BITES * e * boost, 2.0) * a[Species.MOSQUITO] * (ha / maxf(hw, 1e-9)) * dm * dur / GAMMA_M
		var r_dir := DIRECT * d * boost * best * dur
		total += r_vec + r_dir
	return total / R

## Mutação: mais frequente com mais infecção e com mais fuligem nas regiões infectadas.
func _evolve_strains(year: int) -> void:
	var R := LongSim.REGIONS
	for p in COUNT:
		var total := 0.0
		var soot_sum := 0.0
		for r in R:
			var b := burden[p * R + r]
			total += b
			soot_sum += b * sim.soot[r]
		if total < 1e-6:
			continue
		var prob := minf(0.5, 0.2 * (total / R) * (1.0 + 3.0 * soot_sum / total))
		if rng.randf() >= prob:
			continue
		var nv: float = vir[p]
		var ne: float = eff[p]
		var nd: float = direct[p]
		var na: PackedFloat64Array = (aff[p] as PackedFloat64Array).duplicate()
		var roll := rng.randf()
		if roll < 0.25:
			nv = clampf(nv * exp(rng.randfn(0.0, 0.15)), 0.02, 3.0)
		elif roll < 0.5:
			ne = clampf(ne * exp(rng.randfn(0.0, 0.15)), 0.05, 4.0)
		elif roll < 0.65:
			nd = clampf(nd + rng.randfn(0.0, 0.05), 0.0, 3.0)
		else:
			var s := 2 + rng.randi() % (Species.COUNT - 2)
			na[s] = clampf(na[s] + rng.randfn(0.0, 0.08), 0.0, 1.0)
			var sum := 0.0
			for t in range(2, Species.COUNT):
				sum += na[t]
			if sum > AFFINITY_BUDGET:
				for t in range(2, Species.COUNT):
					na[t] *= AFFINITY_BUDGET / sum
		if fitness(nv, ne, nd, na) >= fitness(vir[p], eff[p], direct[p], aff[p]) * 0.98:
			vir[p] = nv
			eff[p] = ne
			direct[p] = nd
			aff[p] = na
			for s in range(2, Species.COUNT):
				if na[s] >= 0.3 and not jumped[p].has(s):
					jumped[p][s] = true
					sim.events.append([year, "Salto de hospedeiro: %s passa a infectar %s" % [NAMES[p], Species.NAMES[s]]])

## Hospedeiros ficam mais resistentes onde o patógeno os pressiona; custa e decai.
func _resistance() -> void:
	var R := LongSim.REGIONS
	for p in COUNT:
		var v: float = vir[p]
		for s in range(3, Species.COUNT):
			var gens: float = minf(Species.GENERATIONS[s], 2.0)
			var off := (p * Species.COUNT + s) * R
			for r in R:
				var k := off + r
				if inf[k] <= 0.0 and res[k] <= 0.0:
					continue
				var pressure: float = inf[k] * (v * EFFECT[s] + 0.2)
				res[k] = clampf(res[k] + 0.002 * gens * pressure * (1.0 - res[k]) - 0.0003 * res[k], 0.0, 0.95)

## Índice de ameaça a um HUMANO hipotético (não há humanos na simulação).
## Proxy de suscetibilidade humana: média da afinidade por roedor e pela criatura de 4 patas.
func human_threat(p: int) -> Dictionary:
	var v: float = vir[p]
	var a: PackedFloat64Array = aff[p]
	var a_h := 0.5 * (a[Species.RODENT] + a[Species.NEUTRAL])
	var cfr := minf(v / (v + GAMMA_H) * LETHALITY[p], 1.0)
	var boost := sqrt(v / 0.15)
	var dur := 1.0 / (GAMMA_H + v)
	var r_vec := pow(BITES * eff[p] * boost, 2.0) * a[Species.MOSQUITO] * a_h * 0.6 * dur / GAMMA_M
	var r_dir := DIRECT * direct[p] * boost * a_h * 0.8 * dur
	var r0 := r_vec + r_dir
	var breadth := 0
	for s in range(2, Species.COUNT):
		if a[s] >= 0.3:
			breadth += 1
	var score := 40.0 * minf(r0 / 4.0, 1.0) + 40.0 * minf(cfr / 0.5, 1.0) + 20.0 * minf(breadth / 8.0, 1.0)
	var level := "Baixo"
	if score >= 75.0:
		level = "Crítico"
	elif score >= 50.0:
		level = "Alto"
	elif score >= 25.0:
		level = "Moderado"
	return {"score": score, "level": level, "r0": r0, "r0_vector": r_vec, "r0_direct": r_dir,
		"cfr": cfr, "breadth": breadth, "human_affinity": a_h, "save_dc": 10 + roundi(score / 12.5)}

func summary(p: int) -> Dictionary:
	var R := LongSim.REGIONS
	var prevalence: Array = []
	for s in Species.COUNT:
		var num := 0.0
		var den := 0.0
		for r in R:
			var w: float = sim.pop[s * R + r]
			den += w
			num += w * inf[_k(p, s, r)]
		prevalence.append(num / maxf(den, 1e-9))
	var regions := 0
	for r in R:
		if burden[p * R + r] > 1e-6:
			regions += 1
	return {"virulence": vir[p], "vector_eff": eff[p], "direct": direct[p], "affinity": Array(aff[p]),
		"prevalence": prevalence, "regions": regions, "human": human_threat(p)}
