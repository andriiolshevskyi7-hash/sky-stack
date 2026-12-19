extends Node3D
## The painted mountains (assets/painted_mountains: the light pack's meshes
## and atlases as they are): m02 and m03 in the north (their places
## provisional), the chain along the south edge (SPECS); each model shown
## in several places, turned and sized apart.
## Their shape is never touched:
## - three LODs each, the pack's own (24k / 8k / 2.5k triangles), both UVs
##   and the vertex colour kept (tools/mountain_test/build_painted_mountains.gd);
## - the pack's material (src/mountain_light.gdshader: the picture chosen in
##   the atlas by the camera's direction in the model's own frame) with the
##   painted grass at the foot and the game's aerial haze and valley mist
##   (shaders/painted_mountain.gdshader);
## - the ground round them: the map's height, detail and groves patched by
##   the offline bake (levelled under each mountain, its skirt sunk into the
##   ground, an uneven ring of foothills 100-350 m, the forest on them
##   thinning upwards, no farmland next to the rock);
## - the collision: each mountain's top over a ~16 m grid, maxed into
##   MountainWorld.height() (the planes crash on them).
const DIR := "res://assets/painted_mountains/"
const ENABLED := true
const SCALE := 455.0 # model units -> metres (the default; m02 ~1150 m)
const SINK := 10.0 # metres a model's base (y 0) stands below the levelled ground
## every mountain's width times this (debug, --pmwide=: the ground under
## them is baked for the widths in SPECS only)
static var WIDE_ALL := 1.0
const PAD := 1800.0 # metres over which the foothills blend back into the map
const LOD_ENDS := [4000.0, 8000.0] # LOD0 to LOD1, LOD1 to LOD2 (from the centre)
const CONTRAST := 1.18 # the painting's contrast round its middle grey (1 = as painted)
const SATURATION := 1.08
## each mountain: its own id, the pack model it shows ("mesh", default its
## id), the world x, z of the model's origin, the yaw (radians: the front,
## +z, turned towards where the player mostly sees it from) and its scale
## (default SCALE); a model stands in several places, turned and sized apart;
## "mirror": the model mirrored left to right (its painted light then on the
## other side: each faces the river with its light on the sun's side).
## Written by tools/mountain_test/layout_mountains.py.
const SPECS := [
	# LAYOUT BEGIN (written by tools/mountain_test/layout_mountains.py)
	# the south (83)
	{"id": "s1", "mesh": "m02", "scale": 423.0, "wide": 1.39, "site": Vector2(-14144.6, 25002.1), "yaw": 4.88, "snow": 0.16}, # ~1074 m S
	{"id": "s2", "mesh": "m08", "scale": 571.0, "wide": 1.39, "site": Vector2(-13126.0, 29521.8), "yaw": 1.75, "mirror": true, "snow": 0.18}, # ~1124 m S
	{"id": "s3", "mesh": "m04", "scale": 444.0, "wide": 1.58, "site": Vector2(-11914.0, 19236.7), "yaw": 2.87, "mirror": true}, # ~861 m R
	{"id": "s4", "mesh": "m07", "scale": 504.0, "wide": 1.42, "site": Vector2(-12936.6, 15536.8), "yaw": 6.13, "mirror": true}, # ~908 m R
	{"id": "s5", "mesh": "m08", "scale": 564.0, "wide": 1.33, "site": Vector2(-11454.7, 23064.9), "yaw": 4.88, "mirror": true, "snow": 0.18}, # ~1111 m S
	{"id": "s6", "mesh": "m05", "scale": 317.0, "wide": 1.56, "site": Vector2(-11535.1, 9370.1), "yaw": 0.27, "mirror": true}, # ~570 m G
	{"id": "s7", "mesh": "m12", "scale": 304.0, "wide": 1.49, "site": Vector2(-10815.2, 12162.8), "yaw": 0.13, "mirror": true}, # ~493 m G
	{"id": "s8", "mesh": "m03", "scale": 390.0, "wide": 1.31, "site": Vector2(-11017.2, 27551.6), "yaw": 0.16, "mirror": true, "snow": 0.17}, # ~1085 m S
	{"id": "s9", "mesh": "m02", "scale": 536.0, "wide": 1.33, "site": Vector2(-9612.5, 30166.0), "yaw": 4.71, "snow": 0.27}, # ~1362 m S+
	{"id": "s10", "mesh": "m10", "scale": 376.0, "wide": 1.53, "site": Vector2(-9190.0, 20006.5), "yaw": 0.02, "mirror": true}, # ~486 m G
	{"id": "s11", "mesh": "m05", "scale": 359.0, "wide": 1.53, "site": Vector2(-9041.2, 12524.3), "yaw": 1.72, "mirror": true}, # ~645 m G
	{"id": "s12", "mesh": "m07", "scale": 540.0, "wide": 1.47, "site": Vector2(-9869.6, 16522.9), "yaw": 5.99, "mirror": true}, # ~973 m R
	{"id": "s13", "mesh": "m08", "scale": 548.0, "wide": 1.41, "site": Vector2(-8335.2, 24048.4), "yaw": 1.29, "mirror": true, "snow": 0.15}, # ~1079 m S
	{"id": "s14", "mesh": "m06", "scale": 308.0, "wide": 1.54, "site": Vector2(-8017.3, 9645.7), "yaw": 4.62}, # ~597 m G
	{"id": "s15", "mesh": "m03", "scale": 383.0, "wide": 1.30, "site": Vector2(-7661.2, 27734.6), "yaw": 3.16, "mirror": true, "snow": 0.18}, # ~1065 m S
	{"id": "s16", "mesh": "m10", "scale": 425.0, "wide": 1.59, "site": Vector2(-7035.0, 14182.0), "yaw": 3.34}, # ~550 m G
	{"id": "s17", "mesh": "m05", "scale": 300.0, "wide": 1.46, "site": Vector2(-6474.5, 20258.6), "yaw": 4.96, "mirror": true}, # ~540 m G
	{"id": "s18", "mesh": "m10", "scale": 401.0, "wide": 1.51, "site": Vector2(-6484.9, 7680.0), "yaw": 6.19, "mirror": true}, # ~518 m G
	{"id": "s19", "mesh": "m08", "scale": 553.0, "wide": 1.34, "site": Vector2(-6266.9, 30042.7), "yaw": 5.05, "mirror": true, "snow": 0.16}, # ~1090 m S
	{"id": "s20", "mesh": "m12", "scale": 358.0, "wide": 1.51, "site": Vector2(-5739.2, 10592.6), "yaw": 0.30, "mirror": true}, # ~580 m G
	{"id": "s21", "mesh": "m09", "scale": 590.0, "wide": 1.37, "site": Vector2(-4250.5, 26676.0), "yaw": 6.00, "mirror": true, "snow": 0.18}, # ~1032 m S
	{"id": "s22", "mesh": "m04", "scale": 518.0, "wide": 1.41, "site": Vector2(-4421.7, 16032.1), "yaw": 0.14, "mirror": true}, # ~1004 m R
	{"id": "s23", "mesh": "m12", "scale": 302.0, "wide": 1.58, "site": Vector2(-4408.2, 9071.3), "yaw": 1.73}, # ~489 m G
	{"id": "s24", "mesh": "m06", "scale": 319.0, "wide": 1.59, "site": Vector2(-3723.1, 11752.5), "yaw": 4.59, "mirror": true}, # ~618 m G
	{"id": "s25", "mesh": "m04", "scale": 488.0, "wide": 1.54, "site": Vector2(-3762.2, 19468.6), "yaw": 6.12, "mirror": true}, # ~945 m R
	{"id": "s26", "mesh": "m03", "scale": 367.0, "wide": 1.38, "site": Vector2(-3538.8, 29397.8), "yaw": 4.43, "mirror": true, "snow": 0.18}, # ~1021 m S
	{"id": "s27", "mesh": "m05", "scale": 303.0, "wide": 1.47, "site": Vector2(-1317.3, 17759.4), "yaw": 3.11, "mirror": true}, # ~546 m G
	{"id": "s28", "mesh": "m12", "scale": 375.0, "wide": 1.49, "site": Vector2(-808.3, 12587.6), "yaw": 5.95, "mirror": true}, # ~607 m G
	{"id": "s29", "mesh": "m05", "scale": 300.0, "wide": 1.54, "site": Vector2(-504.7, 8423.5), "yaw": 4.67, "mirror": true}, # ~540 m G
	{"id": "s30", "mesh": "m03", "scale": 377.0, "wide": 1.39, "site": Vector2(815.0, 26897.5), "yaw": 3.34, "mirror": true, "snow": 0.18}, # ~1048 m S
	{"id": "s31", "mesh": "m04", "scale": 514.0, "wide": 1.49, "site": Vector2(665.2, 15055.4), "yaw": 6.08, "mirror": true}, # ~996 m R
	{"id": "s32", "mesh": "m06", "scale": 329.0, "wide": 1.46, "site": Vector2(931.2, 19666.8), "yaw": 4.54, "mirror": true}, # ~636 m G
	{"id": "s33", "mesh": "m02", "scale": 531.0, "wide": 1.31, "site": Vector2(2187.9, 29579.4), "yaw": 4.55, "snow": 0.24}, # ~1351 m S+
	{"id": "s34", "mesh": "m09", "scale": 582.0, "wide": 1.43, "site": Vector2(5122.5, 25365.7), "yaw": 6.27, "mirror": true, "snow": 0.18}, # ~1018 m S
	{"id": "s35", "mesh": "m08", "scale": 530.0, "wide": 1.40, "site": Vector2(5183.2, 28673.4), "yaw": 4.96, "mirror": true, "snow": 0.20}, # ~1045 m S
	{"id": "s36", "mesh": "m02", "scale": 341.0, "wide": 1.46, "site": Vector2(5571.1, 18952.5), "yaw": 2.99}, # ~868 m R
	{"id": "s37", "mesh": "m12", "scale": 302.0, "wide": 1.57, "site": Vector2(6320.5, 8833.7), "yaw": 2.80}, # ~489 m G
	{"id": "s38", "mesh": "m06", "scale": 300.0, "wide": 1.55, "site": Vector2(6438.1, 14216.5), "yaw": 4.69, "mirror": true}, # ~581 m G
	{"id": "s39", "mesh": "m05", "scale": 300.0, "wide": 1.47, "site": Vector2(6356.8, 17312.2), "yaw": 1.59, "mirror": true}, # ~540 m G
	{"id": "s40", "mesh": "m05", "scale": 341.0, "wide": 1.54, "site": Vector2(7874.3, 10439.0), "yaw": 2.91, "mirror": true}, # ~613 m G
	{"id": "s41", "mesh": "m05", "scale": 300.0, "wide": 1.54, "site": Vector2(7972.1, 12784.3), "yaw": 5.89, "mirror": true}, # ~540 m G
	{"id": "s42", "mesh": "m06", "scale": 311.0, "wide": 1.57, "site": Vector2(8389.0, 15743.5), "yaw": 4.54, "mirror": true}, # ~602 m G
	{"id": "s43", "mesh": "m05", "scale": 337.0, "wide": 1.58, "site": Vector2(9578.0, 19086.6), "yaw": 2.81, "mirror": true}, # ~607 m G
	{"id": "s44", "mesh": "m06", "scale": 300.0, "wide": 1.50, "site": Vector2(9472.3, 11975.5), "yaw": 4.42}, # ~581 m G
	{"id": "s45", "mesh": "m10", "scale": 483.0, "wide": 1.50, "site": Vector2(9575.5, 8067.9), "yaw": 5.90, "mirror": true}, # ~624 m G
	{"id": "s46", "mesh": "m11", "scale": 428.0, "wide": 1.41, "site": Vector2(10447.7, 26129.1), "yaw": 3.50, "mirror": true, "snow": 0.15}, # ~1138 m S
	{"id": "s47", "mesh": "m04", "scale": 536.0, "wide": 1.48, "site": Vector2(10900.6, 14928.8), "yaw": 0.30, "mirror": true}, # ~1040 m R
	{"id": "s48", "mesh": "m06", "scale": 300.0, "wide": 1.58, "site": Vector2(11397.9, 10410.1), "yaw": 4.96, "mirror": true}, # ~581 m G
	{"id": "s49", "mesh": "m10", "scale": 400.0, "wide": 1.53, "site": Vector2(11429.5, 18113.7), "yaw": 0.35, "mirror": true}, # ~517 m G
	{"id": "s50", "mesh": "m05", "scale": 300.0, "wide": 1.45, "site": Vector2(12458.6, 12855.3), "yaw": 1.52, "mirror": true}, # ~540 m G
	{"id": "s51", "mesh": "m02", "scale": 551.0, "wide": 1.37, "site": Vector2(12815.2, 29921.7), "yaw": 3.43, "snow": 0.29}, # ~1401 m S+
	{"id": "s52", "mesh": "m02", "scale": 444.0, "wide": 1.31, "site": Vector2(12937.7, 24570.2), "yaw": 4.87, "snow": 0.16}, # ~1129 m S
	{"id": "s53", "mesh": "m06", "scale": 300.0, "wide": 1.49, "site": Vector2(13135.2, 8337.5), "yaw": 4.40, "mirror": true}, # ~581 m G
	{"id": "s54", "mesh": "m06", "scale": 312.0, "wide": 1.46, "site": Vector2(13632.0, 10575.0), "yaw": 3.50}, # ~605 m G
	{"id": "s55", "mesh": "m05", "scale": 303.0, "wide": 1.51, "site": Vector2(14752.9, 15843.1), "yaw": 3.22, "mirror": true}, # ~545 m G
	{"id": "s56", "mesh": "m12", "scale": 353.0, "wide": 1.52, "site": Vector2(14785.8, 19569.0), "yaw": 2.90}, # ~572 m G
	{"id": "s57", "mesh": "m05", "scale": 300.0, "wide": 1.52, "site": Vector2(15071.7, 13327.1), "yaw": 4.66, "mirror": true}, # ~540 m G
	{"id": "s58", "mesh": "m12", "scale": 300.0, "wide": 1.52, "site": Vector2(15625.7, 8236.1), "yaw": 4.60}, # ~486 m G
	{"id": "s59", "mesh": "m03", "scale": 517.0, "wide": 1.36, "site": Vector2(16455.2, 30380.7), "yaw": 4.74, "mirror": true, "snow": 0.23}, # ~1437 m S+
	{"id": "s60", "mesh": "m10", "scale": 446.0, "wide": 1.55, "site": Vector2(16267.2, 10582.2), "yaw": 0.06, "mirror": true}, # ~576 m G
	{"id": "s61", "mesh": "m03", "scale": 401.0, "wide": 1.43, "site": Vector2(16549.2, 26562.7), "yaw": 4.43, "snow": 0.16}, # ~1115 m S
	{"id": "s62", "mesh": "m11", "scale": 402.0, "wide": 1.37, "site": Vector2(16817.0, 23771.4), "yaw": 6.10, "mirror": true, "snow": 0.19}, # ~1068 m S
	{"id": "s63", "mesh": "m03", "scale": 366.0, "wide": 1.57, "site": Vector2(17090.9, 15024.1), "yaw": 3.52, "mirror": true}, # ~1019 m R
	{"id": "s64", "mesh": "m06", "scale": 300.0, "wide": 1.50, "site": Vector2(16755.2, 17576.8), "yaw": 3.02}, # ~581 m G
	{"id": "s65", "mesh": "m07", "scale": 570.0, "wide": 1.50, "site": Vector2(16229.7, 20649.4), "yaw": 0.01, "mirror": true}, # ~1028 m R
	{"id": "s66", "mesh": "m10", "scale": 419.0, "wide": 1.52, "site": Vector2(19000.6, 12084.7), "yaw": 3.23}, # ~541 m G
	{"id": "s67", "mesh": "m06", "scale": 300.0, "wide": 1.50, "site": Vector2(19782.6, 8093.5), "yaw": 4.96}, # ~581 m G
	{"id": "s68", "mesh": "m12", "scale": 353.0, "wide": 1.54, "site": Vector2(20000.1, 16905.7), "yaw": 4.66}, # ~571 m G
	{"id": "s69", "mesh": "m05", "scale": 300.0, "wide": 1.60, "site": Vector2(20267.1, 15529.6), "yaw": 1.55, "mirror": true}, # ~540 m G
	{"id": "s70", "mesh": "m06", "scale": 304.0, "wide": 1.51, "site": Vector2(20602.2, 19858.0), "yaw": 4.45}, # ~589 m G
	{"id": "s71", "mesh": "m05", "scale": 300.0, "wide": 1.52, "site": Vector2(21307.9, 10206.6), "yaw": 3.13, "mirror": true}, # ~540 m G
	{"id": "s72", "mesh": "m06", "scale": 300.0, "wide": 1.50, "site": Vector2(20842.1, 21773.7), "yaw": 0.04, "mirror": true}, # ~581 m G
	{"id": "s73", "mesh": "m11", "scale": 517.0, "wide": 1.31, "site": Vector2(22315.2, 27750.2), "yaw": 0.08, "mirror": true, "snow": 0.22}, # ~1374 m S+
	{"id": "s74", "mesh": "m06", "scale": 300.0, "wide": 1.55, "site": Vector2(24667.0, 22165.3), "yaw": 6.18, "mirror": true}, # ~581 m G
	{"id": "s75", "mesh": "m02", "scale": 556.0, "wide": 1.37, "site": Vector2(25602.1, 30050.6), "yaw": 1.74, "snow": 0.25}, # ~1412 m S+
	{"id": "s76", "mesh": "m02", "scale": 400.0, "wide": 1.41, "site": Vector2(26237.2, 25438.7), "yaw": 4.67, "snow": 0.19}, # ~1017 m S
	{"id": "s77", "mesh": "m02", "scale": 374.0, "wide": 1.58, "site": Vector2(26605.5, 19618.5), "yaw": 1.55}, # ~951 m R
	{"id": "s78", "mesh": "m12", "scale": 314.0, "wide": 1.48, "site": Vector2(26575.8, 23283.5), "yaw": 1.42}, # ~508 m G
	{"id": "s79", "mesh": "m05", "scale": 300.0, "wide": 1.48, "site": Vector2(27315.8, 16900.6), "yaw": 3.18, "mirror": true}, # ~540 m G
	{"id": "s80", "mesh": "m11", "scale": 388.0, "wide": 1.32, "site": Vector2(28338.4, 28183.9), "yaw": 1.24, "mirror": true, "snow": 0.19}, # ~1031 m S
	{"id": "s81", "mesh": "m09", "scale": 641.0, "wide": 1.34, "site": Vector2(30059.9, 23751.9), "yaw": 0.36, "mirror": true, "snow": 0.21}, # ~1121 m S
	{"id": "s82", "mesh": "m04", "scale": 490.0, "wide": 1.42, "site": Vector2(30110.6, 19618.4), "yaw": 0.38, "mirror": true}, # ~949 m R
	{"id": "s83", "mesh": "m08", "scale": 556.0, "wide": 1.37, "site": Vector2(30936.4, 28748.6), "yaw": 1.42, "mirror": true, "snow": 0.20}, # ~1096 m S
	# the north (97)
	{"id": "n1", "mesh": "m06", "scale": 300.0, "wide": 1.48, "site": Vector2(-13182.4, -5757.4), "yaw": 4.77, "mirror": true}, # ~581 m G
	{"id": "n2", "mesh": "m07", "scale": 494.0, "wide": 1.58, "site": Vector2(-14029.8, -17221.8), "yaw": 3.52}, # ~891 m R
	{"id": "n3", "mesh": "m12", "scale": 314.0, "wide": 1.60, "site": Vector2(-11714.2, -14143.0), "yaw": 3.38}, # ~509 m G
	{"id": "n4", "mesh": "m02", "scale": 581.0, "wide": 1.31, "site": Vector2(-11725.2, -29342.2), "yaw": 4.37, "mirror": true, "snow": 0.27}, # ~1477 m S+
	{"id": "n5", "mesh": "m05", "scale": 301.0, "wide": 1.58, "site": Vector2(-11198.8, -11751.0), "yaw": 4.93}, # ~542 m G
	{"id": "n6", "mesh": "m12", "scale": 385.0, "wide": 1.47, "site": Vector2(-11715.1, -7004.0), "yaw": 1.96, "mirror": true}, # ~624 m G
	{"id": "n7", "mesh": "m11", "scale": 392.0, "wide": 1.30, "site": Vector2(-11192.0, -20845.1), "yaw": 3.05, "snow": 0.16}, # ~1041 m S
	{"id": "n8", "mesh": "m06", "scale": 300.0, "wide": 1.48, "site": Vector2(-9913.2, -15938.0), "yaw": 5.04}, # ~581 m G
	{"id": "n9", "mesh": "m10", "scale": 444.0, "wide": 1.48, "site": Vector2(-9581.8, -9560.1), "yaw": 6.18, "mirror": true}, # ~574 m G
	{"id": "n10", "mesh": "m04", "scale": 455.0, "wide": 1.40, "site": Vector2(-8839.7, -13950.2), "yaw": 6.16}, # ~882 m R
	{"id": "n11", "mesh": "m05", "scale": 300.0, "wide": 1.47, "site": Vector2(-8502.1, -5388.6), "yaw": 6.11}, # ~540 m G
	{"id": "n12", "mesh": "m12", "scale": 302.0, "wide": 1.50, "site": Vector2(-8514.4, -19983.8), "yaw": 4.36, "mirror": true}, # ~489 m G
	{"id": "n13", "mesh": "m11", "scale": 403.0, "wide": 1.43, "site": Vector2(-8133.4, -30459.0), "yaw": 6.22, "snow": 0.18}, # ~1071 m S
	{"id": "n14", "mesh": "m05", "scale": 344.0, "wide": 1.49, "site": Vector2(-8313.7, -17531.5), "yaw": 1.90}, # ~619 m G
	{"id": "n15", "mesh": "m06", "scale": 300.0, "wide": 1.57, "site": Vector2(-7320.0, -6403.1), "yaw": 4.82}, # ~581 m G
	{"id": "n16", "mesh": "m05", "scale": 300.0, "wide": 1.55, "site": Vector2(-6825.5, -11987.6), "yaw": 6.11}, # ~540 m G
	{"id": "n17", "mesh": "m02", "scale": 353.0, "wide": 1.51, "site": Vector2(-6347.8, -15236.7), "yaw": 4.33, "mirror": true}, # ~897 m R
	{"id": "n18", "mesh": "m02", "scale": 411.0, "wide": 1.34, "site": Vector2(-5833.5, -20399.1), "yaw": 4.91, "mirror": true, "snow": 0.19}, # ~1043 m S
	{"id": "n19", "mesh": "m08", "scale": 725.0, "wide": 1.32, "site": Vector2(-5739.1, -28275.1), "yaw": 4.50, "snow": 0.30}, # ~1428 m S+
	{"id": "n20", "mesh": "m10", "scale": 410.0, "wide": 1.58, "site": Vector2(-5756.6, -9682.4), "yaw": 3.05}, # ~530 m G
	{"id": "n21", "mesh": "m06", "scale": 300.0, "wide": 1.49, "site": Vector2(-4904.0, -7325.9), "yaw": 4.35, "mirror": true}, # ~581 m G
	{"id": "n22", "mesh": "m12", "scale": 300.0, "wide": 1.48, "site": Vector2(-4638.8, -17774.6), "yaw": 3.16}, # ~486 m G
	{"id": "n23", "mesh": "m10", "scale": 399.0, "wide": 1.56, "site": Vector2(-5150.4, -12852.1), "yaw": 0.05, "mirror": true}, # ~515 m G
	{"id": "n24", "mesh": "m03", "scale": 381.0, "wide": 1.31, "site": Vector2(-3829.8, -30896.9), "yaw": 6.01, "snow": 0.20}, # ~1059 m S
	{"id": "n25", "mesh": "m07", "scale": 508.0, "wide": 1.43, "site": Vector2(-4533.8, -16100.2), "yaw": 2.89}, # ~917 m R
	{"id": "n26", "mesh": "m10", "scale": 435.0, "wide": 1.58, "site": Vector2(-2935.8, -9079.4), "yaw": 6.05, "mirror": true}, # ~561 m G
	{"id": "n27", "mesh": "m09", "scale": 632.0, "wide": 1.45, "site": Vector2(-2059.8, -25908.9), "yaw": 3.36, "snow": 0.16}, # ~1105 m S
	{"id": "n28", "mesh": "m06", "scale": 305.0, "wide": 1.47, "site": Vector2(-2219.8, -19405.3), "yaw": 3.17}, # ~591 m G
	{"id": "n29", "mesh": "m10", "scale": 447.0, "wide": 1.54, "site": Vector2(-1694.4, -5887.4), "yaw": 3.48}, # ~578 m G
	{"id": "n30", "mesh": "m02", "scale": 421.0, "wide": 1.32, "site": Vector2(-1279.4, -29409.3), "yaw": 0.25, "mirror": true, "snow": 0.18}, # ~1069 m S
	{"id": "n31", "mesh": "m06", "scale": 308.0, "wide": 1.49, "site": Vector2(-1194.5, -11215.1), "yaw": 4.97}, # ~596 m G
	{"id": "n32", "mesh": "m09", "scale": 607.0, "wide": 1.33, "site": Vector2(-944.5, -22602.2), "yaw": 6.01, "snow": 0.16}, # ~1060 m S
	{"id": "n33", "mesh": "m06", "scale": 300.0, "wide": 1.50, "site": Vector2(389.5, -18698.2), "yaw": 4.64}, # ~581 m G
	{"id": "n34", "mesh": "m08", "scale": 449.0, "wide": 1.50, "site": Vector2(505.3, -13282.2), "yaw": 5.09}, # ~884 m R
	{"id": "n35", "mesh": "m05", "scale": 300.0, "wide": 1.48, "site": Vector2(1729.6, -5686.0), "yaw": 0.39}, # ~540 m G
	{"id": "n36", "mesh": "m02", "scale": 368.0, "wide": 1.50, "site": Vector2(1499.7, -16684.8), "yaw": 5.08, "mirror": true}, # ~935 m R
	{"id": "n37", "mesh": "m09", "scale": 786.0, "wide": 1.33, "site": Vector2(1435.5, -27938.6), "yaw": 6.04, "snow": 0.26}, # ~1375 m S+
	{"id": "n38", "mesh": "m02", "scale": 399.0, "wide": 1.41, "site": Vector2(3110.7, -20727.0), "yaw": 3.10, "snow": 0.18}, # ~1013 m S
	{"id": "n39", "mesh": "m02", "scale": 439.0, "wide": 1.33, "site": Vector2(4038.3, -23249.5), "yaw": 1.71, "mirror": true, "snow": 0.18}, # ~1116 m S
	{"id": "n40", "mesh": "m12", "scale": 347.0, "wide": 1.49, "site": Vector2(3945.5, -17640.8), "yaw": 1.43, "mirror": true}, # ~562 m G
	{"id": "n41", "mesh": "m06", "scale": 323.0, "wide": 1.47, "site": Vector2(4275.9, -13260.8), "yaw": 4.40, "mirror": true}, # ~626 m G
	{"id": "n42", "mesh": "m03", "scale": 369.0, "wide": 1.41, "site": Vector2(4285.4, -30931.0), "yaw": 4.95, "mirror": true, "snow": 0.17}, # ~1024 m S
	{"id": "n43", "mesh": "m06", "scale": 300.0, "wide": 1.59, "site": Vector2(4341.0, -15244.7), "yaw": 2.99}, # ~581 m G
	{"id": "n44", "mesh": "m03", "scale": 366.0, "wide": 1.32, "site": Vector2(5536.3, -20648.0), "yaw": 4.58, "snow": 0.16}, # ~1018 m S
	{"id": "n45", "mesh": "m03", "scale": 392.0, "wide": 1.38, "site": Vector2(5574.7, -27744.5), "yaw": 5.06, "mirror": true, "snow": 0.17}, # ~1091 m S
	{"id": "n46", "mesh": "m12", "scale": 300.0, "wide": 1.52, "site": Vector2(6128.3, -18236.0), "yaw": 3.03}, # ~486 m G
	{"id": "n47", "mesh": "m10", "scale": 371.0, "wide": 1.47, "site": Vector2(5674.1, -9977.0), "yaw": 0.05, "mirror": true}, # ~480 m G
	{"id": "n48", "mesh": "m06", "scale": 324.0, "wide": 1.50, "site": Vector2(7538.5, -8624.0), "yaw": 0.20, "mirror": true}, # ~627 m G
	{"id": "n49", "mesh": "m10", "scale": 372.0, "wide": 1.54, "site": Vector2(9274.0, -11093.3), "yaw": 2.85}, # ~481 m G
	{"id": "n50", "mesh": "m11", "scale": 400.0, "wide": 1.39, "site": Vector2(9600.3, -30016.7), "yaw": 1.95, "snow": 0.20}, # ~1063 m S
	{"id": "n51", "mesh": "m03", "scale": 407.0, "wide": 1.35, "site": Vector2(9835.5, -22159.1), "yaw": 3.23, "snow": 0.18}, # ~1131 m S
	{"id": "n52", "mesh": "m06", "scale": 300.0, "wide": 1.56, "site": Vector2(10005.7, -8575.9), "yaw": 2.91}, # ~581 m G
	{"id": "n53", "mesh": "m04", "scale": 516.0, "wide": 1.53, "site": Vector2(10739.7, -16748.0), "yaw": 0.23}, # ~1000 m R
	{"id": "n54", "mesh": "m12", "scale": 308.0, "wide": 1.56, "site": Vector2(11052.0, -20326.2), "yaw": 1.19, "mirror": true}, # ~498 m G
	{"id": "n55", "mesh": "m12", "scale": 303.0, "wide": 1.56, "site": Vector2(11664.0, -13222.4), "yaw": 3.43}, # ~491 m G
	{"id": "n56", "mesh": "m05", "scale": 315.0, "wide": 1.48, "site": Vector2(11601.6, -5517.4), "yaw": 4.92}, # ~566 m G
	{"id": "n57", "mesh": "m11", "scale": 403.0, "wide": 1.32, "site": Vector2(11356.2, -27322.3), "yaw": 3.36, "snow": 0.15}, # ~1072 m S
	{"id": "n58", "mesh": "m03", "scale": 397.0, "wide": 1.33, "site": Vector2(12485.9, -23431.0), "yaw": 5.03, "snow": 0.18}, # ~1103 m S
	{"id": "n59", "mesh": "m12", "scale": 391.0, "wide": 1.53, "site": Vector2(13668.1, -18330.7), "yaw": 2.82}, # ~632 m G
	{"id": "n60", "mesh": "m05", "scale": 300.0, "wide": 1.50, "site": Vector2(13860.7, -13181.0), "yaw": 0.36}, # ~540 m G
	{"id": "n61", "mesh": "m10", "scale": 378.0, "wide": 1.57, "site": Vector2(13709.4, -5523.6), "yaw": 6.24, "mirror": true}, # ~489 m G
	{"id": "n62", "mesh": "m08", "scale": 687.0, "wide": 1.32, "site": Vector2(14303.7, -28243.8), "yaw": 4.88, "snow": 0.25}, # ~1353 m S+
	{"id": "n63", "mesh": "m04", "scale": 471.0, "wide": 1.57, "site": Vector2(14279.5, -15767.8), "yaw": 3.03}, # ~914 m R
	{"id": "n64", "mesh": "m09", "scale": 618.0, "wide": 1.32, "site": Vector2(14603.5, -21318.0), "yaw": 0.15, "snow": 0.16}, # ~1081 m S
	{"id": "n65", "mesh": "m09", "scale": 590.0, "wide": 1.31, "site": Vector2(14686.1, -24953.6), "yaw": 0.24, "snow": 0.16}, # ~1032 m S
	{"id": "n66", "mesh": "m12", "scale": 352.0, "wide": 1.47, "site": Vector2(15928.2, -12193.8), "yaw": 0.27, "mirror": true}, # ~569 m G
	{"id": "n67", "mesh": "m10", "scale": 408.0, "wide": 1.49, "site": Vector2(15994.7, -18351.3), "yaw": 0.39, "mirror": true}, # ~527 m G
	{"id": "n68", "mesh": "m05", "scale": 300.0, "wide": 1.51, "site": Vector2(16102.6, -6042.4), "yaw": 1.96}, # ~540 m G
	{"id": "n69", "mesh": "m12", "scale": 326.0, "wide": 1.51, "site": Vector2(17101.0, -13687.7), "yaw": 3.36}, # ~527 m G
	{"id": "n70", "mesh": "m05", "scale": 300.0, "wide": 1.54, "site": Vector2(17320.5, -8965.7), "yaw": 4.78}, # ~540 m G
	{"id": "n71", "mesh": "m02", "scale": 438.0, "wide": 1.43, "site": Vector2(17440.5, -30003.7), "yaw": 1.86, "mirror": true, "snow": 0.19}, # ~1113 m S
	{"id": "n72", "mesh": "m08", "scale": 552.0, "wide": 1.45, "site": Vector2(18488.8, -24249.8), "yaw": 4.83, "snow": 0.20}, # ~1088 m S
	{"id": "n73", "mesh": "m06", "scale": 309.0, "wide": 1.50, "site": Vector2(18618.5, -16268.5), "yaw": 4.51, "mirror": true}, # ~598 m G
	{"id": "n74", "mesh": "m09", "scale": 600.0, "wide": 1.33, "site": Vector2(18943.8, -20452.1), "yaw": 2.77, "snow": 0.20}, # ~1049 m S
	{"id": "n75", "mesh": "m05", "scale": 300.0, "wide": 1.52, "site": Vector2(18408.0, -18321.9), "yaw": 1.59}, # ~540 m G
	{"id": "n76", "mesh": "m05", "scale": 319.0, "wide": 1.49, "site": Vector2(19111.9, -5520.6), "yaw": 4.36}, # ~575 m G
	{"id": "n77", "mesh": "m10", "scale": 422.0, "wide": 1.53, "site": Vector2(18811.7, -13302.9), "yaw": 6.09, "mirror": true}, # ~545 m G
	{"id": "n78", "mesh": "m10", "scale": 386.0, "wide": 1.48, "site": Vector2(18879.4, -8391.8), "yaw": 6.11, "mirror": true}, # ~498 m G
	{"id": "n79", "mesh": "m06", "scale": 313.0, "wide": 1.58, "site": Vector2(20815.7, -10128.1), "yaw": 4.71}, # ~607 m G
	{"id": "n80", "mesh": "m04", "scale": 476.0, "wide": 1.48, "site": Vector2(21354.9, -16484.5), "yaw": 0.31}, # ~922 m R
	{"id": "n81", "mesh": "m11", "scale": 546.0, "wide": 1.38, "site": Vector2(21440.0, -28821.3), "yaw": 2.90, "snow": 0.23}, # ~1452 m S+
	{"id": "n82", "mesh": "m10", "scale": 437.0, "wide": 1.57, "site": Vector2(21674.1, -13070.8), "yaw": 6.21, "mirror": true}, # ~564 m G
	{"id": "n83", "mesh": "m05", "scale": 315.0, "wide": 1.49, "site": Vector2(22028.5, -19165.6), "yaw": 1.63}, # ~567 m G
	{"id": "n84", "mesh": "m09", "scale": 636.0, "wide": 1.38, "site": Vector2(23000.1, -22574.0), "yaw": 2.82, "snow": 0.19}, # ~1112 m S
	{"id": "n85", "mesh": "m06", "scale": 300.0, "wide": 1.56, "site": Vector2(23091.7, -8762.6), "yaw": 4.69, "mirror": true}, # ~581 m G
	{"id": "n86", "mesh": "m08", "scale": 537.0, "wide": 1.42, "site": Vector2(23433.4, -26398.4), "yaw": 1.75, "snow": 0.19}, # ~1058 m S
	{"id": "n87", "mesh": "m03", "scale": 369.0, "wide": 1.32, "site": Vector2(23859.6, -30813.8), "yaw": 5.11, "mirror": true, "snow": 0.18}, # ~1025 m S
	{"id": "n88", "mesh": "m12", "scale": 322.0, "wide": 1.60, "site": Vector2(24213.9, -10465.1), "yaw": 4.90, "mirror": true}, # ~521 m G
	{"id": "n89", "mesh": "m08", "scale": 438.0, "wide": 1.58, "site": Vector2(24742.3, -16231.1), "yaw": 5.09}, # ~863 m R
	{"id": "n90", "mesh": "m03", "scale": 398.0, "wide": 1.43, "site": Vector2(26044.5, -22790.4), "yaw": 4.83, "mirror": true, "snow": 0.20}, # ~1108 m S
	{"id": "n91", "mesh": "m08", "scale": 494.0, "wide": 1.57, "site": Vector2(26271.7, -19523.3), "yaw": 1.40}, # ~974 m R
	{"id": "n92", "mesh": "m08", "scale": 721.0, "wide": 1.33, "site": Vector2(26710.4, -26892.1), "yaw": 4.42, "snow": 0.24}, # ~1421 m S+
	{"id": "n93", "mesh": "m02", "scale": 417.0, "wide": 1.31, "site": Vector2(27730.3, -30861.7), "yaw": 4.74, "mirror": true, "snow": 0.20}, # ~1060 m S
	{"id": "n94", "mesh": "m11", "scale": 415.0, "wide": 1.30, "site": Vector2(28942.2, -21718.6), "yaw": 1.38, "snow": 0.17}, # ~1104 m S
	{"id": "n95", "mesh": "m03", "scale": 511.0, "wide": 1.37, "site": Vector2(30716.2, -28983.5), "yaw": 0.27, "snow": 0.28}, # ~1420 m S+
	{"id": "n96", "mesh": "m02", "scale": 426.0, "wide": 1.41, "site": Vector2(30984.7, -23775.1), "yaw": 2.90, "snow": 0.16}, # ~1083 m S
	{"id": "n97", "mesh": "m10", "scale": 422.0, "wide": 1.53, "site": Vector2(30682.0, -19814.2), "yaw": 5.94, "mirror": true}, # ~545 m G
	# the east ridge (15)
	{"id": "e1", "mesh": "m06", "scale": 300.0, "wide": 1.56, "site": Vector2(25183.9, 4753.4), "yaw": 1.46}, # ~581 m G
	{"id": "e2", "mesh": "m08", "scale": 484.0, "wide": 1.45, "site": Vector2(25428.0, 13232.2), "yaw": 2.88}, # ~954 m R
	{"id": "e3", "mesh": "m07", "scale": 544.0, "wide": 1.44, "site": Vector2(25759.1, -9216.6), "yaw": 1.74}, # ~981 m R
	{"id": "e4", "mesh": "m07", "scale": 579.0, "wide": 1.53, "site": Vector2(26522.4, 6420.2), "yaw": 1.31}, # ~1044 m R
	{"id": "e5", "mesh": "m05", "scale": 300.0, "wide": 1.47, "site": Vector2(25980.0, -4714.4), "yaw": 3.51}, # ~540 m G
	{"id": "e6", "mesh": "m06", "scale": 311.0, "wide": 1.55, "site": Vector2(26815.5, -10603.0), "yaw": 3.36}, # ~603 m G
	{"id": "e7", "mesh": "m11", "scale": 403.0, "wide": 1.37, "site": Vector2(28515.4, 11079.3), "yaw": 1.18, "snow": 0.19}, # ~1073 m S
	{"id": "e8", "mesh": "m03", "scale": 535.0, "wide": 1.39, "site": Vector2(28754.5, 5563.5), "yaw": 3.41, "snow": 0.23}, # ~1487 m S+
	{"id": "e9", "mesh": "m09", "scale": 637.0, "wide": 1.35, "site": Vector2(29135.1, -14971.5), "yaw": 1.38, "snow": 0.17}, # ~1114 m S
	{"id": "e10", "mesh": "m03", "scale": 536.0, "wide": 1.33, "site": Vector2(29466.8, -4973.4), "yaw": 4.81, "snow": 0.26}, # ~1489 m S+
	{"id": "e11", "mesh": "m03", "scale": 520.0, "wide": 1.36, "site": Vector2(29838.7, -8529.1), "yaw": 1.70, "snow": 0.25}, # ~1445 m S+
	{"id": "e12", "mesh": "m08", "scale": 728.0, "wide": 1.37, "site": Vector2(29868.8, 14779.8), "yaw": 3.34, "snow": 0.25}, # ~1435 m S+
	{"id": "e13", "mesh": "m11", "scale": 515.0, "wide": 1.38, "site": Vector2(30569.3, 8298.3), "yaw": 4.51, "snow": 0.25}, # ~1370 m S+
	{"id": "e14", "mesh": "m02", "scale": 407.0, "wide": 1.32, "site": Vector2(30785.9, -11915.9), "yaw": 1.24, "snow": 0.16}, # ~1034 m S
	{"id": "e15", "mesh": "m03", "scale": 388.0, "wide": 1.34, "site": Vector2(30985.6, 11600.7), "yaw": 3.13, "mirror": true, "snow": 0.18}, # ~1078 m S
	# LAYOUT END
]
## the places kept clear (written with the layout): the ground's lift
## under the mountains (the bake) fades out round them; circles (x, z, r),
## boxes, metres
const KEEP_CIRCLES := [
	Vector3(7680.0, 21760.0, 1920.0), # airfield
	Vector3(23040.0, 16640.0, 1600.0), # transport airfield
	Vector3(3200.0, 10240.0, 2240.0), # capital
	Vector3(-10240.0, 5120.0, 2560.0), # harbour
	Vector3(26240.0, -13440.0, 1600.0), # Stone Tooth
	Vector3(-6400.0, -24320.0, 1600.0), # Citadel
	Vector3(21760.0, -5120.0, 1600.0), # Wolf Ravine
	Vector3(7680.0, -13440.0, 1600.0), # factory
	Vector3(1280.0, -8960.0, 1920.0), # Krota
	Vector3(14080.0, -8960.0, 1920.0), # Vels
	Vector3(7040.0, -4480.0, 1600.0), # Pelmen's village
	Vector3(-1280.0, 23040.0, 1280.0), # S2 mountain post
]
const KEEP_BOXES := [
	Rect2(0.0, 21376.0, 15360.0, 768.0), # runway approaches
	Rect2(22656.0, 8960.0, 768.0, 15360.0), # transport approaches
	Rect2(-44800.0, -2880.0, 89600.0, 6080.0), # river
	Rect2(7296.0, -39680.0, 768.0, 24320.0), # serpentine pass
	Rect2(-19200.0, -25920.0, 14080.0, 3200.0), # fjord
	Rect2(-1984.0, 23040.0, 768.0, 11520.0), # west pass
	Rect2(7296.0, 23040.0, 768.0, 11520.0), # airfield's pass
	Rect2(19456.0, 23040.0, 768.0, 11520.0), # east pass
	Rect2(3200.0, 6400.0, 768.0, 14976.0), # capital to airfield
]
## a model's side pictures ending in a grey cut: that much of its height
## in grass there too
const SIDE_FOOT := {"m04": 0.24}


static func spec_mesh(spec: Dictionary) -> String:
	return spec.get("mesh", spec["id"])


static func spec_scale(spec: Dictionary) -> float:
	return spec.get("scale", SCALE)


## One mountain: its place and its collision grid, its model's (model
## units, aligned with the model: the top of the surface above the model's
## base, -1000 = none; shared by every mountain showing that model), read
## in metres through its scale (across: times its width); `dists` (out from the outline, model units)
## only for the offline bake.
class Peak:
	var id := ""
	var mesh := ""
	var scale := 1.0
	var wide := 1.0 # the width (x, z) over the height: >1 broader, gentler slopes
	var site := Vector2.ZERO
	var yaw := 0.0
	var mirror := false # the model mirrored left to right (its painted light on the other side)
	var snow := 0.0 # the share of its height that keeps the painted snow (only the high ones)
	var fw := 0
	var fh := 0
	var f_origin := Vector2.ZERO # metres
	var f_cell := 1.0 # metres
	var tops := PackedFloat32Array() # model units
	var dists := PackedFloat32Array() # model units
	var foot := 0.0 # world y of the levelled ground at the foot
	var base_y := 0.0 # world y of the model's base
	var reach := 0.0
	var lods: Array[MeshInstance3D] = []
	var mat: ShaderMaterial

	func set_grid(img: Image, origin_u: Vector2, cell_u: float) -> void:
		fw = img.get_width()
		fh = img.get_height()
		tops = img.get_data().to_float32_array()
		f_origin = origin_u * scale * wide
		f_cell = cell_u * scale * wide
		reach = (Vector2(fw, fh) * f_cell * 0.5 + (f_origin + Vector2(fw, fh) * f_cell * 0.5).abs()).length()

	func to_local2(x: float, z: float) -> Vector2:
		var d := Vector2(x, z) - site
		var c := cos(yaw)
		var s := sin(yaw)
		var l := Vector2(d.x * c - d.y * s, d.x * s + d.y * c)
		return Vector2(-l.x, l.y) if mirror else l

	func to_world2(l: Vector2) -> Vector2:
		if mirror:
			l = Vector2(-l.x, l.y)
		var c := cos(yaw)
		var s := sin(yaw)
		return site + Vector2(l.x * c + l.y * s, -l.x * s + l.y * c)

	## (top above the base in metres or -1000, distance out from the outline
	## in metres) at a world point; the top the highest of the four cells
	## round it, eased towards the bilinear one (conservative, for the
	## collision)
	func sample(x: float, z: float) -> Vector2:
		var l := to_local2(x, z)
		var u := (l.x - f_origin.x) / f_cell
		var v := (l.y - f_origin.y) / f_cell
		if u < 0.0 or v < 0.0 or u > fw - 1.001 or v > fh - 1.001:
			return Vector2(-1000.0, 1e9)
		var x0 := int(u)
		var y0 := int(v)
		var fx := u - x0
		var fy := v - y0
		var i := y0 * fw + x0
		var t := maxf(maxf(tops[i], tops[i + 1]), maxf(tops[i + fw], tops[i + fw + 1]))
		var dd := 1e9
		if not dists.is_empty():
			dd = lerpf(lerpf(dists[i], dists[i + 1], fx), lerpf(dists[i + fw], dists[i + fw + 1], fx), fy) * scale * wide
		if t <= -999.0:
			return Vector2(-1000.0, dd)
		t *= scale
		if tops[i] > -999.0 and tops[i + 1] > -999.0 and tops[i + fw] > -999.0 and tops[i + fw + 1] > -999.0:
			var b := lerpf(lerpf(tops[i], tops[i + 1], fx), lerpf(tops[i + fw], tops[i + fw + 1], fx), fy) * scale
			t = minf(t, b + 0.5 * (t - b) + 4.0)
		return Vector2(t, dd)

	## The surface's world height at a point (-INF off the mountain).
	func top(x: float, z: float) -> float:
		if absf(x - site.x) > reach or absf(z - site.y) > reach:
			return -INF
		var s := sample(x, z)
		return -INF if s.x <= -999.0 else base_y + s.x


var peaks: Array[Peak] = []
var meta := {}


static func read_meta() -> Dictionary:
	var path := DIR + "painted_mountains.json"
	if not FileAccess.file_exists(path):
		return {}
	return JSON.parse_string(FileAccess.get_file_as_string(path))


## The mountains' places and collision grids (false: not baked yet).
func load_fields() -> bool:
	meta = read_meta()
	if meta.is_empty() or not meta.has("mesh"):
		return false
	peaks.clear()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--pmwide="):
			WIDE_ALL = float(a.substr(9))
	var grids := {}
	for spec: Dictionary in SPECS:
		var id: String = spec["id"]
		var mid := spec_mesh(spec)
		if not meta["mesh"].has(mid) or not meta["foot"].has(id) or not ResourceLoader.exists(DIR + mid + "_top.res"):
			return false
		if not grids.has(mid):
			grids[mid] = load(DIR + mid + "_top.res")
		var m: Dictionary = meta["mesh"][mid]
		var p := Peak.new()
		p.id = id
		p.mesh = mid
		p.scale = spec_scale(spec)
		p.wide = spec.get("wide", 1.0) * WIDE_ALL
		p.site = spec["site"]
		p.yaw = spec["yaw"]
		p.mirror = spec.get("mirror", false)
		p.snow = spec.get("snow", 0.0)
		p.set_grid(grids[mid], Vector2(m["origin"][0], m["origin"][1]), m["cell"])
		p.foot = meta["foot"][id]
		p.base_y = p.foot - SINK
		peaks.append(p)
	return true


## The highest mountain surface at a world point (-INF off them all).
func top(x: float, z: float) -> float:
	var h := -INF
	for p in peaks:
		h = maxf(h, p.top(x, z))
	return h


## Is a world point within `r` metres of a mountain's site?
static func near_site(p: Vector2, r: float) -> bool:
	if not ENABLED:
		return false
	for spec: Dictionary in SPECS:
		if p.distance_to(spec["site"]) < r:
			return true
	return false


## The no-farmland rings round the rock for the terrain shader (x, z, r0, r1).
func no_fields() -> Array:
	var out := []
	for v in meta.get("no_fields", []):
		out.append(Vector4(v[0], v[1], v[2], v[3]))
	return out


## Blits the offline patches over one of the map's images ("height",
## "detail", "groves"), before it is uploaded and read back for the CPU
## (one patch for each group of mountains standing together).
static func patch_map(img: Image, kind: String) -> void:
	if not ENABLED or img == null:
		return
	var pads: Array = read_meta().get("pads", [])
	for i in pads.size():
		var path := DIR + "pad_%s_%d.res" % [kind, i]
		if not ResourceLoader.exists(path):
			continue
		var at: Array = pads[i][kind]
		var patch: Image = load(path)
		if patch.get_format() != img.get_format():
			patch = patch.duplicate()
			patch.convert(img.get_format())
		img.blit_rect(patch, Rect2i(Vector2i.ZERO, patch.get_size()), Vector2i(int(at[0]), int(at[1])))


func build(mw: Node3D) -> void:
	var shader := preload("res://shaders/painted_mountain.gdshader")
	for p in peaks:
		var k_s := p.scale * p.wide / SCALE
		var ranges := [0.0, LOD_ENDS[0] * k_s, LOD_ENDS[1] * k_s, 0.0]
		var m := ShaderMaterial.new()
		m.shader = shader
		# (as imported: VRAM-compressed with mipmaps, ASTC 4x4 on the phone;
		# never decompressed, 4096 raw would take ~90 MB a mountain)
		m.set_shader_parameter("atlas", load(DIR + p.mesh + "_atlas.jpg"))
		# (the foot in the ground's own painted meadows, the same textures
		# at the same world scale as the terrain, so the two meet unseen)
		m.set_shader_parameter("tex_meadow_sun", mw.tmat.get_shader_parameter("tex_meadow_sun"))
		m.set_shader_parameter("tex_meadow_shade", mw.tmat.get_shader_parameter("tex_meadow_shade"))
		m.set_shader_parameter("contrast", CONTRAST)
		m.set_shader_parameter("saturation", SATURATION)
		# (the bottom of the model in the ground's sunny meadow; "side_foot":
		# that much of its height in the side picture too)
		var lod0: Mesh = load(DIR + "%s_lod0.res" % p.mesh)
		m.set_shader_parameter("model_h", lod0.get_aabb().end.y)
		m.set_shader_parameter("side_foot", SIDE_FOOT.get(p.mesh, 0.0))
		m.set_shader_parameter("snow_cap", p.snow)
		mw.set_detail_params(m)
		p.mat = m
		for k in 3:
			var mi := MeshInstance3D.new()
			mi.name = "%s_LOD%d" % [p.id, k]
			mi.mesh = load(DIR + "%s_lod%d.res" % [p.mesh, k])
			mi.material_override = m
			mi.position = Vector3(p.site.x, p.base_y, p.site.y)
			mi.rotation.y = p.yaw
			var sw := p.scale * p.wide
			mi.scale = Vector3(-sw if p.mirror else sw, p.scale, sw)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.visibility_range_begin = ranges[k]
			mi.visibility_range_end = ranges[k + 1]
			# (no margins: with them, a camera starting inside the margin of a
			# switch found both LODs hidden, the mountain gone)
			add_child(mi)
			p.lods.append(mi)


## The camera in each model's frame for the picture choice, once a frame
## (the pack inverted MODEL_MATRIX in every vertex).
func _process(_delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	for p in peaks:
		if not p.lods.is_empty():
			p.mat.set_shader_parameter("cam_model", p.lods[0].global_transform.affine_inverse() * cam.global_position)


func triangles() -> Dictionary:
	var out := {}
	for p in peaks:
		var t := []
		for mi in p.lods:
			var n := 0
			for s in mi.mesh.get_surface_count():
				n += (mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
			t.append(n)
		out[p.id] = t
	return out
