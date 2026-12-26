class_name NetConfig
## Shared network constants. Raise PROTOCOL whenever a message or packet changes.

const PROTOCOL: int = 7
## Different from Nearfire's 24570 and 24571, so that both games can run at once.
const GAME_PORT: int = 24670
const DISCOVERY_PORT: int = 24671
const DISCOVERY_MAGIC: String = "wifighter"
const MAX_NAME_LENGTH: int = 14

const JOIN_TIMEOUT: float = 5.0
const HELLO_TIMEOUT: float = 5.0
## Seconds without any packet until the friend counts as lost: a call, another app, a gap in the Wi-Fi.
const LOST_AFTER: float = 60.0
## After this much silence the guest connects anew, and tries again this often.
const RECONNECT_AFTER: float = 2.0
const RECONNECT_EVERY: float = 3.0


## Names come from other devices: strip control characters and cap the length.
static func clean_name(raw: String) -> String:
	var text: String = raw.strip_escapes().strip_edges().left(MAX_NAME_LENGTH)
	return text if text else "Player"


## Compares values from other devices. Plain == is an error when the types differ.
static func same(value: Variant, wanted: Variant) -> bool:
	return typeof(value) == typeof(wanted) and value == wanted
