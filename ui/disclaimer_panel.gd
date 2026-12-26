class_name DisclaimerPanel
extends Dialog
## Says that the game is a parody. Comes by itself until the player agrees, later from the settings.

const PARODY: String = "WiFighter is a parody, made only for fun. It is not connected to, or approved by, any person, party, film or TV channel."
const CARTOONS: String = "The characters are cartoons. Nothing they do or say here is a statement of fact, and no insult is meant to anyone."
## Only where the recordings are in the app.
const RECORDINGS: String = "The voices are short clips from public speeches, television and a film. They belong to their owners. This version is for private use: please do not publish it."


func _init() -> void:
	super("Disclaimer", 860.0, UiTheme.YELLOW)
	_add(PARODY)
	_add(CARTOONS)
	if has_recordings():
		_add(RECORDINGS)
	content.add_child(UiTheme.button("I understand", _agree, true))


static func has_recordings() -> bool:
	return ResourceLoader.exists(Voices.FOLDER + Menu.GREETINGS[Fighters.MODI][0] + ".ogg")


func _add(words: String) -> void:
	var text: Label = UiTheme.text(words, 28, Color.WHITE)
	text.custom_minimum_size.x = 780.0
	content.add_child(text)


func _agree() -> void:
	PlaySettings.disclaimer_read = true
	PlaySettings.save()
	close()
