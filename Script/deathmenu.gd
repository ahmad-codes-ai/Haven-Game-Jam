extends Control

@onready var total_score_label: Label = $Totalscore

func _ready() -> void:
	total_score_label.text = "Total Score: %d" % ScoreManager.score
