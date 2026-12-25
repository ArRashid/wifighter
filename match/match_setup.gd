class_name MatchSetup
extends RefCounted
## What the menu chose; read by the fight scene.

enum Mode { PRACTICE, TWO_PLAYERS, COMPUTER, FRIEND }

static var mode: Mode = Mode.PRACTICE
static var level: Computer.Level = Computer.Level.EASY
static var fighters: Array[StringName] = [Fighters.MODI, Fighters.GANDHI]
