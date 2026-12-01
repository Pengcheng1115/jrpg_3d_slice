extends R37RPGState
class_name R38RPGState

## Round 38 Phase 3 South Bay Archipelago RPG State.
## Loads `res://data/round38/r38_rpg_database.json` (complete R35/R37 superset +
## 4 South Bay sea monsters, 4 epic coastal equipment items, 2 sea Windbell crystals,
## and 8 South Bay chest rewards `r38_south_chest_01..08`).

const R38_DB_PATH: String = "res://data/round38/r38_rpg_database.json"


func setup(db_path: String = R38_DB_PATH) -> bool:
	var target_path: String = db_path
	if target_path.is_empty() or target_path == DEFAULT_DB_PATH or target_path == R37_DB_PATH:
		if FileAccess.file_exists(R38_DB_PATH) or FileAccess.file_exists(ProjectSettings.globalize_path(R38_DB_PATH)):
			target_path = R38_DB_PATH
	return super.setup(target_path)
