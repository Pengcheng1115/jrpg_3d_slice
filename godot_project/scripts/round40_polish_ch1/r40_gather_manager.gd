extends R39GatherManager
class_name R40GatherManager

## Round 40 Chapter 1 Gather Manager Extension.
## Integrates R40Ch1WorldBuilder's 6 extra East Road & West Old Windmill
## gather nodes cleanly into R39GatherManager's 44 nodes (44 -> 50 total)
## without modifying any R39 files.


func add_extra_gather_specs(specs: Array[Dictionary]) -> int:
	if _root == null or _mats == null or specs.is_empty():
		return 0
	if _gather_root == null or not is_instance_valid(_gather_root):
		_gather_root = Node3D.new()
		_gather_root.name = "R39GatherNodes"
		_root.add_child(_gather_root)

	var added: int = 0
	for spec: Dictionary in specs:
		var nid: String = str(spec.get("id", "")).strip_edges()
		if nid.is_empty() or _node_by_id.has(nid):
			continue
		_spawn_gather_node(spec, _nodes.size())
		added += 1
	return added
