extends Control
## Tela principal: mapa, painel e controles. A simulação roda em passos fixos;
## a velocidade só muda quantos passos cabem em cada quadro.

const SPEEDS := [1, 6, 24, 96, 480]   # horas simuladas por segundo
const REDRAW_INTERVAL := 0.05
const MAX_STEP_MSEC := 25             # limite por quadro, para a tela não travar

var sim: Simulation
var running := false
var speed_index := 1
var _pending := 0.0
var _since_redraw := 0.0
var _daily_temps: Array[float] = []

var _map: MapRenderer
var _info: Label
var _play: Button

func _ready() -> void:
	sim = Simulation.new(load("res://biome/varzea_do_sol_manchado.tres"))
	_build_ui()
	_refresh()

func _build_ui() -> void:
	var root := HBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 12)
	root.add_theme_constant_override("separation", 16)
	add_child(root)

	_map = MapRenderer.new()
	_map.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.add_child(_map)

	var panel := VBoxContainer.new()
	panel.custom_minimum_size.x = 300
	panel.add_theme_constant_override("separation", 8)
	root.add_child(panel)

	var title := Label.new()
	title.text = sim.biome.biome_name
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel.add_child(title)

	_info = Label.new()
	panel.add_child(_info)

	_play = _button(panel, "Iniciar", _toggle)
	_button(panel, "Avançar 1 hora", func():
		_set_running(false)
		_advance(1)
		_refresh())
	_button(panel, "Reiniciar", func():
		_set_running(false)
		sim.reset()
		_daily_temps.clear()
		_refresh())

	_button(panel, "Fonte de fuligem (teste)", _add_test_source)

	var speed := OptionButton.new()
	for s in SPEEDS:
		speed.add_item("Velocidade: %d h/s" % s)
	speed.select(speed_index)
	speed.item_selected.connect(func(i): speed_index = i)
	panel.add_child(speed)

	var layers := OptionButton.new()
	for layer_name in MapRenderer.LAYER_NAMES:
		layers.add_item("Camada: " + layer_name)
	layers.item_selected.connect(func(i):
		_map.layer = i
		_refresh())
	panel.add_child(layers)

## Liga uma fonte industrial de fogo + putrefação num ponto de terra firme (para inspecionar as camadas).
func _add_test_source() -> void:
	var w := sim.world
	var soot: Soot
	for system in sim.systems:
		if system is Soot:
			soot = system
	for r in 30:
		var x := w.width / 3
		var y := w.height / 3 + r
		if w.landform[w.index(x, y)] == WorldState.Landform.UPLAND:
			soot.add_source(SootSource.industrial(x, y, 3000.0, PackedFloat32Array([0.6, 0.0, 0.1, 0.3])))
			break
	_refresh()

func _button(parent: Node, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.pressed.connect(action)
	parent.add_child(button)
	return button

func _toggle() -> void:
	_set_running(not running)

func _set_running(value: bool) -> void:
	running = value
	_pending = 0.0
	_play.text = "Pausar" if running else "Iniciar"

func _process(delta: float) -> void:
	if not running:
		return
	_pending += delta * SPEEDS[speed_index]
	var start := Time.get_ticks_msec()
	while _pending >= 1.0 and Time.get_ticks_msec() - start < MAX_STEP_MSEC:
		_advance(1)
		_pending -= 1.0
	_pending = minf(_pending, SPEEDS[speed_index])  # descarta atraso acumulado
	_since_redraw += delta
	if _since_redraw >= REDRAW_INTERVAL:
		_since_redraw = 0.0
		_refresh()

func _advance(hours: int) -> void:
	for i in hours:
		sim.step()
		_daily_temps.append(WorldState.average(sim.world.temperature))
		if _daily_temps.size() > sim.clock.hours_per_day:
			_daily_temps.pop_front()

func _refresh() -> void:
	_map.draw_world(sim.world, sim.biome)
	var c := sim.clock
	var now := WorldState.average(sim.world.temperature)
	var mean := now
	if not _daily_temps.is_empty():
		mean = 0.0
		for t in _daily_temps:
			mean += t / _daily_temps.size()
	var sun := "noite" if sim.world.sun_intensity <= 0.0 else "%d%%" % roundi(sim.world.sun_intensity * 100)
	_info.text = "Ano %d · mês %d · dia %d\nHorário: %02d:00\n\nTemperatura atual: %.1f °C\nMédia (24 h): %.1f °C\nLuz solar: %s\n\nTempo: %s\nVento: %.1f m/s (de %s)\nNuvens: %d%%  ·  Umidade relativa: %d%%\nChuva agora: %.1f mm/h\n\nVazão do rio: %.1f m³/s\nÁgua superficial: %.1f mm\nUmidade do solo: %.1f mm\nLençol subterrâneo: %.1f mm\nChuva acumulada: %.1f mm\nEvaporação acumulada: %.1f mm%s" % [
		c.year(), c.month(), c.day_of_month(), c.hour(), now, mean, sun, sim.world.weather_text, _wind_speed(), _wind_from(), roundi(sim.world.cloud_cover * 100.0), roundi(100.0 * sim.world.vapor_pressure_kpa / Climate.saturation_kpa(now)), sim.world.regional_rain_mm_hour, sim.world.river_discharge_m3s, WorldState.average(sim.world.surface_water_mm), WorldState.average(sim.world.soil_water_mm), WorldState.average(sim.world.groundwater_mm), sim.world.total_rainfall_mm, sim.world.total_evaporation_mm, _soot_text()]

func _soot_text() -> String:
	var w := sim.world
	if not w.soot_active:
		return ""
	var text := "\n\nFuligem (g): emitida %.0f · ar %.0f · solo %.0f · água %.0f\nsedimento %.0f · vitrificado %.0f · removida %.0f" % [
		Soot.emitted_g(w), Soot.stored_g(w, Soot.Reservoir.AIR), Soot.stored_g(w, Soot.Reservoir.SOIL), Soot.stored_g(w, Soot.Reservoir.WATER),
		Soot.stored_g(w, Soot.Reservoir.SEDIMENT), Soot.stored_g(w, Soot.Reservoir.VITRIFIED), Soot.removed_g(w)]
	var burn := 0
	for v in w.soot_burn_zone:
		burn += v
	return text + "\nZona de Queima: %d células" % burn

func _wind_speed() -> float:
	return Vector2(sim.world.wind_x, sim.world.wind_y).length()

## Direção de onde o vento sopra, em pontos cardeais.
func _wind_from() -> String:
	var wind := Vector2(sim.world.wind_x, sim.world.wind_y)
	if wind.length() < 0.05:
		return "calmaria"
	var bearing := fposmod(rad_to_deg(atan2(-wind.x, wind.y)), 360.0)
	var names := ["N", "NE", "L", "SE", "S", "SO", "O", "NO"]
	return names[int(roundf(bearing / 45.0)) % 8]
