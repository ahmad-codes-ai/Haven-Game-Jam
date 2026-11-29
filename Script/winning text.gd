extends Label

func _ready() -> void:
	text = get_entry_quote(ScoreManager.score)

func get_entry_quote(score: int) -> String:
	if score <= 100:
		return "You saved me without breaking a sweat—or a single enemy! Did you actually fight them, or did you just ask them nicely to move?"
	elif score <= 500:
		return "My hero! You didn’t exactly set any world records out there, so let’s just tell the king you fought off a thousand dragons, deal?"
	elif score <= 1000:
		return "Okay, I’m impressed! You actually earned your reward today, though you did leave quite a mess for the royal janitors."
	elif score <= 2500:
		return "I’m thrilled to be rescued, honestly, but looking at that score... are you sure you’re not the final boss?"
	else:
		return "Forget the reward—I’m marrying you just so you don’t turn that sword on my kingdom next!"
