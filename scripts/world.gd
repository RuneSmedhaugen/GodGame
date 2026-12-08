extends Node3D

@onready var sun: DirectionalLight3D = $Sun
@onready var simulation_clock: SimulationClock = $SimulationClock

func _ready() -> void:
	simulation_clock.time_changed.connect(_on_time_changed)
	_on_time_changed(simulation_clock.day, simulation_clock.hour)

func _on_time_changed(_day: int, hour: float) -> void:
	# A simple solar arc makes the day length readable before citizens are added.
	var daylight: float = sin((hour - 6.0) * TAU / 24.0)
	sun.rotation.x = deg_to_rad(-18.0 - daylight * 48.0)
	sun.rotation.y = deg_to_rad((hour / 24.0) * 360.0 - 45.0)
	sun.light_energy = lerpf(0.08, 1.15, clampf(daylight * 0.5 + 0.5, 0.0, 1.0))
	sun.light_color = Color(0.48, 0.59, 0.82).lerp(Color(1.0, 0.88, 0.68), clampf(daylight * 0.5 + 0.5, 0.0, 1.0))
