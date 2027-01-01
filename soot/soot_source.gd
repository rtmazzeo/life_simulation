class_name SootSource
extends RefCounted
## Fonte de Fuligem Mística. A emissão vai para o ar, espalhada numa gaussiana de raio inicial
## `radius_cells` em torno da célula (x, y).

enum Kind { PONTUAL, RECORRENTE, INDUSTRIAL }
const KIND_NAMES := ["Pontual", "Recorrente", "Industrial"]

var source_name := "Fonte"
var kind: int = Kind.INDUSTRIAL
var x := 0
var y := 0
var radius_cells := 1.5
## Intensidade em g/h enquanto emite. Pontual: emite `total_g` ao longo de `duration_hours`.
var rate_g_hour := 1000.0
## Pureza do éter (0–1): fração da emissão que vira Fuligem Mística; o resto é inerte e não entra no balanço.
var purity := 1.0
## Composição por elemento (mesma ordem de `soot_elements`); normalizada.
var mix := PackedFloat32Array([1.0, 0.0, 0.0, 0.0])
var active := true
## Horas simuladas absolutas de início e fim (fim < 0: sem fim).
var start_hour := 0
var end_hour := -1
## Recorrente: emite nas primeiras `duration_hours` de cada `period_hours`. Pontual: total e duração.
var period_hours := 24 * 30
var duration_hours := 24
var total_g := 0.0
## Limite total de emissão (g); <= 0 sem limite.
var limit_g := 0.0
var emitted_g := 0.0

func _init(px := 0, py := 0, element_mix := PackedFloat32Array([1.0, 0.0, 0.0, 0.0])) -> void:
	x = px
	y = py
	mix = element_mix

static func pontual(px: int, py: int, total: float, hours: int, element_mix: PackedFloat32Array, at_hour := 0) -> SootSource:
	var s := SootSource.new(px, py, element_mix)
	s.kind = Kind.PONTUAL
	s.total_g = total
	s.duration_hours = maxi(hours, 1)
	s.rate_g_hour = total / s.duration_hours
	s.start_hour = at_hour
	return s

static func industrial(px: int, py: int, rate: float, element_mix: PackedFloat32Array) -> SootSource:
	var s := SootSource.new(px, py, element_mix)
	s.kind = Kind.INDUSTRIAL
	s.rate_g_hour = rate
	return s

static func recorrente(px: int, py: int, rate: float, period: int, duration: int, element_mix: PackedFloat32Array) -> SootSource:
	var s := SootSource.new(px, py, element_mix)
	s.kind = Kind.RECORRENTE
	s.rate_g_hour = rate
	s.period_hours = maxi(period, 1)
	s.duration_hours = maxi(duration, 1)
	return s

## Massa (g) emitida na hora absoluta `hour` (já com pureza e limite).
func emission_at(hour: int) -> float:
	if not active or hour < start_hour or (end_hour >= 0 and hour >= end_hour):
		return 0.0
	var local := hour - start_hour
	var amount := 0.0
	match kind:
		Kind.PONTUAL:
			if local < duration_hours:
				amount = rate_g_hour
		Kind.RECORRENTE:
			if local % period_hours < duration_hours:
				amount = rate_g_hour
		_:
			amount = rate_g_hour
	amount *= purity
	if limit_g > 0.0:
		amount = minf(amount, maxf(limit_g - emitted_g, 0.0))
	return maxf(amount, 0.0)
