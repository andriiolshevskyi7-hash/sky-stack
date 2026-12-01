extends SceneTree
## Bake step 2 (after winter_terrain.py): packs the raw float heightmap into
## Godot resources the game loads instantly:
##   height.res  - Image FORMAT_RH (half floats, metres), N x N
##   nodes.res   - Image FORMAT_RGF, min / max height of every leaf node of
##                 the terrain quadtree (TerrainLOD), for LOD selection
## Usage: godot --headless --script res://tools/bake/pack_height.gd -- <map>

const N := 2048
const LEAF := 16 # heightmap texels per leaf node (TerrainLOD.GRID)


func _init() -> void:
	var map := "winter"
	for a in OS.get_cmdline_user_args():
		map = a
	var raw := FileAccess.get_file_as_bytes("res://build/bake/%s/height.f32" % map)
	if raw.size() != N * N * 4:
		push_error("pack_height: build/bake/%s/height.f32 missing or wrong size (%d)" % [map, raw.size()])
		quit(1)
		return
	var img := Image.create_from_data(N, N, false, Image.FORMAT_RF, raw)
	var h := raw.to_float32_array()
	var nn := N / LEAF
	var mm := PackedFloat32Array()
	mm.resize(nn * nn * 2)
	for by in nn:
		for bx in nn:
			var lo := 1e9
			var hi := -1e9
			# the leaf's vertices reach one texel into the next block
			for y in range(by * LEAF, mini(by * LEAF + LEAF + 1, N)):
				var row := y * N
				for x in range(bx * LEAF, mini(bx * LEAF + LEAF + 1, N)):
					var v := h[row + x]
					lo = minf(lo, v)
					hi = maxf(hi, v)
			mm[(by * nn + bx) * 2] = lo
			mm[(by * nn + bx) * 2 + 1] = hi
	var nodes := Image.create_from_data(nn, nn, false, Image.FORMAT_RGF, mm.to_byte_array())
	img.convert(Image.FORMAT_RH)
	var dir := "res://assets/maps/%s" % map
	DirAccess.make_dir_recursive_absolute(dir)
	var e1 := ResourceSaver.save(img, dir + "/height.res", ResourceSaver.FLAG_COMPRESS)
	var e2 := ResourceSaver.save(nodes, dir + "/nodes.res", ResourceSaver.FLAG_COMPRESS)
	print("pack_height: %s height.res (%d) nodes.res (%d)" % [map, e1, e2])
	quit(0 if e1 == OK and e2 == OK else 1)
