extends Label

func _ready() -> void:
	text = get_death_quote(ScoreManager.last_run_score)

func get_death_quote(score: int) -> String:
	if score <= 100:
		return "Wait, that’s it? I didn’t even have time to finish braiding my hair before you got flattened!"
	elif score <= 500:
		return "Points for enthusiasm, zero points for survival. At least the monsters got a nice warm-up before the real hero arrives!"
	elif score <= 1000:
		return "You took down half the army and tripped at the finish line? Great, now I’m stuck in this tower and embarrassed for you."
	elif score <= 2500:
		return "You got so busy farming points that you forgot to actually dodge! Maybe focus less on the scoreboard and more on staying alive?"
	else:
		return "How do you destroy an entire army and still die?! I’m not even mad, I’m just confused. Hit restart right now!"
