extends Node
## Tiny global signal hub so world/ui/content stay decoupled.

signal discovered(id: String)
signal sighted(id: String)
signal toast(text: String)
signal locale_changed   # M3: SaveService emits after the active locale actually changed