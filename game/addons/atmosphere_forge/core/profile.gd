class_name ForgeClimateProfile
extends Resource
## Initial conditions for a freely evolving regional atmosphere.
@export var label := "Scattered fair-weather cumulus"
@export_range(-35,45,.1) var temperature_c := 26.0
@export_range(0,1,.01) var humidity := .68
@export_range(0,1,.01) var instability := .25
@export_range(0,1,.01) var cloud_cover := .48
@export_range(0,1,.01) var rain := 0.0
@export_range(0,1,.01) var fog := .04
@export_range(0,1,.01) var maritime := .85
@export_range(0,1,.01) var front := .2
@export var wind_ms := Vector2(-6.0,1.0)
@export_enum("Cumulus","Stratocumulus","Stratus","Altocumulus","Altostratus","Cirrus","Cirrostratus","Cirrocumulus","Nimbostratus","Cumulonimbus") var genus := 0
@export var year := 1691
@export_range(1,12) var month := 7
@export_range(1,31) var day := 17
@export_range(0,24,.01) var solar_hour := 15.0
@export_range(-89,89,.1) var latitude := 17.94
@export_range(-180,180,.1) var longitude := -76.84
@export var isolated_thunderhead := false
## Use the broken maritime shelf as the isolated cloud volume.
@export var broken_shelf := false
@export var storm_offset_km := Vector2.ZERO
