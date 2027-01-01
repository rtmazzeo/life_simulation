class_name MapRenderer
extends TextureRect
## Desenha o mapa como uma imagem (1 pixel por célula). Só lê o estado.

enum Layer { TERRAIN, TEMPERATURE, ALTITUDE, LIGHT, SURFACE_WATER, SOIL_MOISTURE, LANDFORM, RAIN, HUMIDITY, SOOT_AIR, SOOT_SOIL, SOOT_WATER, SOOT_TOTAL, SOOT_EXPOSURE, SOOT_VITRIFIED }
const LAYER_NAMES := ["Terreno", "Temperatura", "Altitude", "Iluminação", "Água superficial", "Umidade do solo", "Formas do relevo", "Chuva (mm/h)", "Umidade relativa", "Fuligem: ar", "Fuligem: solo", "Fuligem: água", "Fuligem: total", "Fuligem: exposição acumulada", "Fuligem: vitrificado"]
const LANDFORM_COLORS := [Color("9a8f6a"), Color("b5c77a"), Color("1769aa"), Color("4f9fd1"), Color("2d4f9e"), Color("2f6b3a")]
const SOIL_COLORS := [Color("d8c58a"), Color("8a6a45"), Color("a2583f"), Color("8b8b8f")]

var layer: int = Layer.TERRAIN
var _image: Image
var _texture: ImageTexture

func _ready() -> void:
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

func draw_world(world: WorldState, biome: BiomeConfig) -> void:
	if _image == null or _image.get_width() != world.width:
		_image = Image.create(world.width, world.height, false, Image.FORMAT_RGB8)
		_texture = null
	for y in world.height:
		for x in world.width:
			_image.set_pixel(x, y, _color(world, biome, world.index(x, y)))
	if _texture == null:
		_texture = ImageTexture.create_from_image(_image)
		texture = _texture
	else:
		_texture.update(_image)

func _color(world: WorldState, biome: BiomeConfig, i: int) -> Color:
	var height := inverse_lerp(biome.min_altitude_m, biome.max_altitude_m, world.altitude[i])
	match layer:
		Layer.TEMPERATURE:
			var t := inverse_lerp(biome.temperature_min, biome.temperature_max, world.temperature[i])
			return Color.from_hsv((1.0 - clampf(t, 0.0, 1.0)) * 0.66, 0.85, 0.95)
		Layer.ALTITUDE:
			return Color("1d3557").lerp(Color("f1faee"), height)
		Layer.LIGHT:
			return Color("0b0c1a").lerp(Color("ffe68a"), world.light[i])
		Layer.SURFACE_WATER:
			return Color("d8c58a").lerp(Color("1769aa"), sqrt(clampf(world.surface_water_mm[i] / 2000.0, 0.0, 1.0)))
		Layer.SOIL_MOISTURE:
			return Color("d8c58a").lerp(Color("183f2b"), clampf(world.soil_water_mm[i] / maxf(biome.soil_storage_capacity_mm, 1.0), 0.0, 1.0))
		Layer.LANDFORM:
			return LANDFORM_COLORS[world.landform[i]]
		Layer.RAIN:
			var rain := clampf(world.rainfall_mm_hour[i] / 25.0, 0.0, 1.0)
			return Color("20242c").lerp(Color("4aa3ff"), sqrt(rain))
		Layer.HUMIDITY:
			var saturation := Climate.saturation_kpa(world.temperature[i])
			var rh := clampf(world.vapor_pressure_kpa / maxf(saturation, 0.01), 0.0, 1.0)
			return Color("c9a14a").lerp(Color("2f7fc1"), rh)
		Layer.SOOT_AIR:
			return _soot_color(world.soot_air_index[i])
		Layer.SOOT_SOIL:
			return _soot_color(world.soot_soil_index[i])
		Layer.SOOT_WATER:
			return _soot_color(world.soot_water_index[i])
		Layer.SOOT_TOTAL:
			var index := world.soot_total_index[i]
			var c := _soot_color(index)
			return c.lerp(Color("ffffff"), 0.35) if world.soot_burn_zone[i] == 1 else c
		Layer.SOOT_EXPOSURE:
			# 100 índice·hora × 720 h (um mês) de contaminação máxima = 1,0; escala raiz para ver os traços.
			return _soot_color(100.0 * sqrt(clampf(world.soot_exposure[i] / 72000.0, 0.0, 1.0)))
		Layer.SOOT_VITRIFIED:
			return _soot_color(minf(world.soot_vitrified_index[i] * 4.0, 100.0))
		_:
			var base: Color = SOIL_COLORS[world.soil[i]]
			var relief := clampf(0.8 + 0.3 * height + 0.8 * (world.grad_x[i] + world.grad_y[i]) / biome.cell_size, 0.7, 1.2)
			var daylight := 0.35 + 0.65 * world.light[i]
			var ground := Color(base.r * relief * daylight, base.g * relief * daylight,
				base.b * relief * lerpf(daylight, 1.0, 0.15))
			# Água por cima do terreno: mais funda, mais opaca.
			var depth := world.surface_water_mm[i]
			if depth > 5.0:
				var water := Color("1769aa").darkened(0.35 * clampf(depth / 3000.0, 0.0, 1.0)) * (0.5 + 0.5 * daylight)
				return ground.lerp(water, clampf(0.35 + depth / 600.0, 0.0, 0.95))
			return ground

## Escala única para as camadas de fuligem: limpo (claro) → traço → acumulado → saturado → Zona de Queima.
func _soot_color(index: float) -> Color:
	if index <= 0.0001:
		return Color("e8e6df")
	if index <= 15.0:
		return Color("e8e6df").lerp(Color("c9b87a"), index / 15.0)
	if index <= 45.0:
		return Color("c9b87a").lerp(Color("c2703a"), (index - 15.0) / 30.0)
	if index <= 80.0:
		return Color("c2703a").lerp(Color("6b1f2e"), (index - 45.0) / 35.0)
	return Color("6b1f2e").lerp(Color("14060b"), clampf((index - 80.0) / 20.0, 0.0, 1.0))
