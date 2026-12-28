class_name SimClock
extends RefCounted
## Relógio interno, independente do relógio real. Um passo = 1 hora simulada.

var hours_per_day := 24
var days_per_month := 30
var months_per_year := 12
var total_hours := 0

func advance() -> void:
	total_hours += 1

func reset() -> void:
	total_hours = 0

func days_per_year() -> int:
	return days_per_month * months_per_year

func total_days() -> int:
	return total_hours / hours_per_day

func hour() -> int:
	return total_hours % hours_per_day

func day_of_month() -> int:
	return total_days() % days_per_month + 1

func month() -> int:
	return (total_days() / days_per_month) % months_per_year + 1

func year() -> int:
	return total_days() / days_per_year() + 1

## Posição no dia, de 0 (meia-noite) a 1.
func day_fraction() -> float:
	return float(hour()) / hours_per_day

## Posição no ano, de 0 a 1.
func year_fraction() -> float:
	return float(total_hours % (hours_per_day * days_per_year())) / (hours_per_day * days_per_year())

## Onda sazonal: +1 no auge do verão, -1 no auge do inverno.
func season_wave() -> float:
	return sin(TAU * year_fraction())
