extends Resource

@export_range(0.0, 1.0, 0.01) var density := 0.4
@export var doubles := false
@export_range(0.5, 2.5, 0.05) var speed := 1.0
@export_range(1, 20) var player_hp := 6
@export_range(1, 10) var rival_hp := 3
## Probabilities per new arrow. The remaining probability is a tap.
@export_range(0.0, 1.0, 0.01) var forbidden := 0.0
@export_range(0.0, 1.0, 0.01) var hold := 0.0
@export_range(0.0, 1.0, 0.01) var release := 0.0
