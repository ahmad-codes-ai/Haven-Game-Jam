extends Label

func _ready() -> void:
	text = get_entry_quote(ScoreManager.score)

func get_entry_quote(score: int) -> String:
	if score <= 100:
		return "Saved me without breaking a sweat—did you fight them or ask nicely?"
	elif score <= 500:
		return "My hero! Let’s tell the king you beat a thousand dragons, deal?"
	elif score <= 1000:
		return "Okay, I’m impressed! You earned your reward—sorry, royal janitors."
	elif score <= 2500:
		return "Thrilled to be rescued,though.. are you sure you’re not the final boss?"
	else:
		return "Forget the reward—I’m marrying you before you turn on my kingdom!"
