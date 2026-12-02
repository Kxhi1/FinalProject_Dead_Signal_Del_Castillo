extends Node2D
## One room (section) of an area. The area manager loads one section at a time.
##
## A section scene is laid out like this:
##   Props     decoration (drawn behind the player)
##   Gameplay  solid blocks and platforms
##   Exits     SectionExit doorways to neighbouring sections
##   Entries   Marker2D spawn points, named so exits can target them ("start", "from_left", ...)
##   Markers   enemy spawns, power node, merchant, etc.
##   Actors    anything placed in the room (e.g. the memory console)
## Sections keep their WORLD coordinates, so neighbouring sections line up at their edges.

## Unique id used by exits to target this section (for example "section_2").
@export var section_id := ""
@export var display_name := ""
## Camera limits for this room, in world coordinates.
@export var camera_limits := Rect2i(0, -150, 1152, 910)


## Returns the spawn marker called `entry_name`, or null if this section has no such entry.
func get_entry(entry_name: String) -> Marker2D:
	return get_node_or_null("Entries/" + entry_name) as Marker2D


## Fallback spawn: the first marker under Entries.
func get_default_entry() -> Marker2D:
	var entries := get_node_or_null("Entries")
	if entries and entries.get_child_count() > 0:
		return entries.get_child(0) as Marker2D
	return null
