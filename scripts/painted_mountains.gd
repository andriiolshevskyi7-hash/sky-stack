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
	# the south (56)
	{"id": "s1", "mesh": "m02", "scale": 569.0, "site": Vector2(-12131.4, 29169.5), "yaw": 3.40, "snow": 0.23}, # ~1447 m S+
	{"id": "s2", "mesh": "m09", "scale": 588.0, "site": Vector2(-12464.6, 24709.3), "yaw": 3.40, "mirror": true, "snow": 0.18}, # ~1028 m S
	{"id": "s3", "mesh": "m02", "scale": 556.0, "site": Vector2(-9094.3, 28807.0), "yaw": 1.24, "snow": 0.25}, # ~1412 m S+
	{"id": "s4", "mesh": "m08", "scale": 539.0, "site": Vector2(-9024.2, 26299.6), "yaw": 4.35, "mirror": true, "snow": 0.20}, # ~1061 m S
	{"id": "s5", "mesh": "m03", "scale": 365.0, "site": Vector2(-8925.6, 24487.5), "yaw": 4.82, "mirror": true, "snow": 0.20}, # ~1014 m S
	{"id": "s6", "mesh": "m06", "scale": 300.0, "site": Vector2(-8293.5, 11719.3), "yaw": 4.91}, # ~581 m G
	{"id": "s7", "mesh": "m06", "scale": 300.0, "site": Vector2(-7375.8, 10476.1), "yaw": 2.95}, # ~581 m G
	{"id": "s8", "mesh": "m04", "scale": 475.0, "site": Vector2(-6926.8, 17133.0), "yaw": 3.15, "mirror": true}, # ~922 m R
	{"id": "s9", "mesh": "m02", "scale": 445.0, "site": Vector2(-6985.7, 24301.5), "yaw": 3.27, "snow": 0.16}, # ~1131 m S
	{"id": "s10", "mesh": "m12", "scale": 313.0, "site": Vector2(-6833.3, 14791.0), "yaw": 5.02}, # ~507 m G
	{"id": "s11", "mesh": "m10", "scale": 493.0, "site": Vector2(-6823.1, 8905.4), "yaw": 0.17, "mirror": true}, # ~637 m G
	{"id": "s12", "mesh": "m03", "scale": 492.0, "site": Vector2(-5906.6, 28845.1), "yaw": 0.05, "mirror": true, "snow": 0.27}, # ~1367 m S+
	{"id": "s13", "mesh": "m06", "scale": 317.0, "site": Vector2(-5063.8, 7793.6), "yaw": 6.12, "mirror": true}, # ~614 m G
	{"id": "s14", "mesh": "m08", "scale": 538.0, "site": Vector2(-4584.2, 25312.4), "yaw": 1.90, "mirror": true, "snow": 0.17}, # ~1059 m S
	{"id": "s15", "mesh": "m07", "scale": 480.0, "site": Vector2(-5531.7, 17753.4), "yaw": 6.22, "mirror": true}, # ~866 m R
	{"id": "s16", "mesh": "m05", "scale": 314.0, "site": Vector2(-3053.3, 8555.7), "yaw": 4.52, "mirror": true}, # ~566 m G
	{"id": "s17", "mesh": "m04", "scale": 486.0, "site": Vector2(-1627.9, 17065.8), "yaw": 3.34, "mirror": true}, # ~942 m R
	{"id": "s18", "mesh": "m08", "scale": 461.0, "site": Vector2(1073.4, 17465.2), "yaw": 1.47, "mirror": true}, # ~908 m R
	{"id": "s19", "mesh": "m08", "scale": 758.0, "site": Vector2(1391.8, 29445.2), "yaw": 4.92, "mirror": true, "snow": 0.27}, # ~1494 m S+
	{"id": "s20", "mesh": "m09", "scale": 640.0, "site": Vector2(1854.2, 26459.4), "yaw": 6.26, "mirror": true, "snow": 0.19}, # ~1119 m S
	{"id": "s21", "mesh": "m03", "scale": 368.0, "site": Vector2(3385.0, 25787.3), "yaw": 6.07, "mirror": true, "snow": 0.20}, # ~1024 m S
	{"id": "s22", "mesh": "m03", "scale": 402.0, "site": Vector2(5431.9, 25988.4), "yaw": 3.00, "mirror": true, "snow": 0.17}, # ~1119 m S
	{"id": "s23", "mesh": "m10", "scale": 446.0, "site": Vector2(9342.7, 10379.8), "yaw": 0.23, "mirror": true}, # ~576 m G
	{"id": "s24", "mesh": "m03", "scale": 353.0, "site": Vector2(10047.7, 17710.3), "yaw": 2.82, "mirror": true}, # ~980 m R
	{"id": "s25", "mesh": "m11", "scale": 512.0, "site": Vector2(10369.9, 28810.7), "yaw": 6.20, "mirror": true, "snow": 0.24}, # ~1362 m S+
	{"id": "s26", "mesh": "m08", "scale": 538.0, "site": Vector2(10546.3, 26623.3), "yaw": 4.43, "mirror": true, "snow": 0.16}, # ~1059 m S
	{"id": "s27", "mesh": "m12", "scale": 314.0, "site": Vector2(11360.4, 9388.2), "yaw": 2.76}, # ~509 m G
	{"id": "s28", "mesh": "m08", "scale": 533.0, "site": Vector2(11796.3, 25506.1), "yaw": 1.80, "mirror": true, "snow": 0.18}, # ~1051 m S
	{"id": "s29", "mesh": "m02", "scale": 338.0, "site": Vector2(11825.0, 18638.3), "yaw": 6.07, "mirror": true}, # ~858 m R
	{"id": "s30", "mesh": "m03", "scale": 512.0, "site": Vector2(12618.4, 28910.2), "yaw": 4.52, "mirror": true, "snow": 0.22}, # ~1422 m S+
	{"id": "s31", "mesh": "m08", "scale": 553.0, "site": Vector2(12953.1, 26529.8), "yaw": 4.68, "mirror": true, "snow": 0.20}, # ~1090 m S
	{"id": "s32", "mesh": "m04", "scale": 446.0, "site": Vector2(13426.1, 18823.7), "yaw": 3.10, "mirror": true}, # ~865 m R
	{"id": "s33", "mesh": "m11", "scale": 400.0, "site": Vector2(14312.0, 24843.8), "yaw": 1.77, "mirror": true, "snow": 0.19}, # ~1063 m S
	{"id": "s34", "mesh": "m03", "scale": 366.0, "site": Vector2(15107.3, 26744.5), "yaw": 3.20, "mirror": true, "snow": 0.18}, # ~1016 m S
	{"id": "s35", "mesh": "m09", "scale": 820.0, "site": Vector2(15767.5, 29651.8), "yaw": 6.20, "mirror": true, "snow": 0.23}, # ~1433 m S+
	{"id": "s36", "mesh": "m06", "scale": 300.0, "site": Vector2(15352.9, 11194.1), "yaw": 2.77}, # ~581 m G
	{"id": "s37", "mesh": "m07", "scale": 487.0, "site": Vector2(15091.2, 19187.8), "yaw": 0.40, "mirror": true}, # ~878 m R
	{"id": "s38", "mesh": "m08", "scale": 538.0, "site": Vector2(16263.5, 25808.7), "yaw": 4.83, "mirror": true, "snow": 0.16}, # ~1061 m S
	{"id": "s39", "mesh": "m05", "scale": 300.0, "site": Vector2(16793.4, 10583.0), "yaw": 2.79, "mirror": true}, # ~540 m G
	{"id": "s40", "mesh": "m08", "scale": 514.0, "site": Vector2(17818.6, 20127.9), "yaw": 1.71, "mirror": true}, # ~1013 m R
	{"id": "s41", "mesh": "m10", "scale": 479.0, "site": Vector2(17651.8, 9557.3), "yaw": 3.45}, # ~619 m G
	{"id": "s42", "mesh": "m05", "scale": 300.0, "site": Vector2(17931.2, 18512.5), "yaw": 1.70, "mirror": true}, # ~540 m G
	{"id": "s43", "mesh": "m06", "scale": 300.0, "site": Vector2(20317.4, 8763.3), "yaw": 4.40, "mirror": true}, # ~581 m G
	{"id": "s44", "mesh": "m03", "scale": 380.0, "site": Vector2(22495.8, 25381.2), "yaw": 5.02, "mirror": true, "snow": 0.19}, # ~1057 m S
	{"id": "s45", "mesh": "m02", "scale": 560.0, "site": Vector2(22452.6, 28793.4), "yaw": 4.70, "snow": 0.25}, # ~1423 m S+
	{"id": "s46", "mesh": "m08", "scale": 738.0, "site": Vector2(25131.5, 29376.3), "yaw": 4.48, "mirror": true, "snow": 0.30}, # ~1453 m S+
	{"id": "s47", "mesh": "m02", "scale": 399.0, "site": Vector2(25520.0, 24696.2), "yaw": 5.09, "snow": 0.18}, # ~1014 m S
	{"id": "s48", "mesh": "m06", "scale": 332.0, "site": Vector2(25928.2, 19118.4), "yaw": 4.99}, # ~643 m G
	{"id": "s49", "mesh": "m12", "scale": 342.0, "site": Vector2(27375.3, 17884.9), "yaw": 3.02}, # ~554 m G
	{"id": "s50", "mesh": "m08", "scale": 543.0, "site": Vector2(27308.9, 24019.2), "yaw": 1.37, "mirror": true, "snow": 0.16}, # ~1070 m S
	{"id": "s51", "mesh": "m07", "scale": 556.0, "site": Vector2(26594.0, 21401.6), "yaw": 5.95, "mirror": true}, # ~1002 m R
	{"id": "s52", "mesh": "m09", "scale": 797.0, "site": Vector2(27911.7, 29622.0), "yaw": 3.30, "mirror": true, "snow": 0.24}, # ~1394 m S+
	{"id": "s53", "mesh": "m03", "scale": 374.0, "site": Vector2(28359.2, 25783.3), "yaw": 4.96, "mirror": true, "snow": 0.20}, # ~1038 m S
	{"id": "s54", "mesh": "m06", "scale": 323.0, "site": Vector2(28658.6, 17385.5), "yaw": 3.20}, # ~626 m G
	{"id": "s55", "mesh": "m02", "scale": 404.0, "site": Vector2(29232.4, 22785.2), "yaw": 3.26, "snow": 0.17}, # ~1026 m S
	{"id": "s56", "mesh": "m12", "scale": 327.0, "site": Vector2(30441.6, 18195.8), "yaw": 2.75}, # ~529 m G
	# the north (64)
	{"id": "n1", "mesh": "m07", "scale": 481.0, "site": Vector2(-13163.5, -29202.3), "yaw": 3.15}, # ~868 m R
	{"id": "n2", "mesh": "m12", "scale": 305.0, "site": Vector2(-11741.5, -27110.8), "yaw": 4.83, "mirror": true}, # ~493 m G
	{"id": "n3", "mesh": "m03", "scale": 323.0, "site": Vector2(-11790.1, -19833.8), "yaw": 2.77}, # ~897 m R
	{"id": "n4", "mesh": "m05", "scale": 341.0, "site": Vector2(-11433.9, -18409.8), "yaw": 0.21}, # ~613 m G
	{"id": "n5", "mesh": "m10", "scale": 395.0, "site": Vector2(-11042.2, -5745.3), "yaw": 3.22}, # ~511 m G
	{"id": "n6", "mesh": "m02", "scale": 410.0, "site": Vector2(-10390.6, -20618.7), "yaw": 4.76, "mirror": true}, # ~1043 m R
	{"id": "n7", "mesh": "m04", "scale": 445.0, "site": Vector2(-9467.7, -29021.7), "yaw": 6.04}, # ~863 m R
	{"id": "n8", "mesh": "m12", "scale": 313.0, "site": Vector2(-9280.4, -7078.5), "yaw": 1.92, "mirror": true}, # ~507 m G
	{"id": "n9", "mesh": "m05", "scale": 300.0, "site": Vector2(-8032.8, -18563.8), "yaw": 6.12}, # ~540 m G
	{"id": "n10", "mesh": "m10", "scale": 472.0, "site": Vector2(-8315.0, -7947.1), "yaw": 3.37}, # ~610 m G
	{"id": "n11", "mesh": "m09", "scale": 558.0, "site": Vector2(-7663.0, -20696.1), "yaw": 3.33}, # ~975 m R
	{"id": "n12", "mesh": "m07", "scale": 555.0, "site": Vector2(-7980.4, -29292.8), "yaw": 3.00}, # ~1001 m R
	{"id": "n13", "mesh": "m12", "scale": 334.0, "site": Vector2(-5648.7, -7484.5), "yaw": 5.06, "mirror": true}, # ~540 m G
	{"id": "n14", "mesh": "m06", "scale": 304.0, "site": Vector2(-4404.6, -7155.2), "yaw": 2.91}, # ~589 m G
	{"id": "n15", "mesh": "m07", "scale": 544.0, "site": Vector2(-4993.6, -16848.5), "yaw": 3.30}, # ~980 m R
	{"id": "n16", "mesh": "m02", "scale": 562.0, "site": Vector2(-3745.5, -29283.4), "yaw": 3.33, "snow": 0.30}, # ~1427 m S+
	{"id": "n17", "mesh": "m12", "scale": 334.0, "site": Vector2(-3543.6, -14449.1), "yaw": 4.33, "mirror": true}, # ~540 m G
	{"id": "n18", "mesh": "m11", "scale": 414.0, "site": Vector2(-2746.5, -24776.2), "yaw": 2.79, "snow": 0.16}, # ~1101 m S
	{"id": "n19", "mesh": "m06", "scale": 325.0, "site": Vector2(-1296.9, -15452.1), "yaw": 4.93, "mirror": true}, # ~630 m G
	{"id": "n20", "mesh": "m08", "scale": 497.0, "site": Vector2(-1197.9, -17297.0), "yaw": 1.75}, # ~978 m R
	{"id": "n21", "mesh": "m07", "scale": 527.0, "site": Vector2(-1782.7, -23546.2), "yaw": 3.14}, # ~950 m R
	{"id": "n22", "mesh": "m11", "scale": 512.0, "site": Vector2(-655.5, -30036.4), "yaw": 6.06, "snow": 0.24}, # ~1362 m S+
	{"id": "n23", "mesh": "m03", "scale": 383.0, "site": Vector2(-568.3, -25313.5), "yaw": 2.92, "snow": 0.15}, # ~1065 m S
	{"id": "n24", "mesh": "m10", "scale": 493.0, "site": Vector2(248.2, -16217.9), "yaw": 6.19, "mirror": true}, # ~637 m G
	{"id": "n25", "mesh": "m04", "scale": 453.0, "site": Vector2(601.9, -18208.2), "yaw": 2.81}, # ~878 m R
	{"id": "n26", "mesh": "m09", "scale": 813.0, "site": Vector2(1955.7, -29432.3), "yaw": 3.38, "snow": 0.23}, # ~1421 m S+
	{"id": "n27", "mesh": "m09", "scale": 592.0, "site": Vector2(1822.0, -24708.7), "yaw": 2.92, "snow": 0.19}, # ~1035 m S
	{"id": "n28", "mesh": "m08", "scale": 513.0, "site": Vector2(3108.8, -17276.8), "yaw": 1.27}, # ~1010 m R
	{"id": "n29", "mesh": "m02", "scale": 409.0, "site": Vector2(4021.1, -23737.2), "yaw": 5.04, "mirror": true, "snow": 0.16}, # ~1039 m S
	{"id": "n30", "mesh": "m12", "scale": 336.0, "site": Vector2(5100.4, -4903.8), "yaw": 1.93, "mirror": true}, # ~544 m G
	{"id": "n31", "mesh": "m12", "scale": 360.0, "site": Vector2(6620.7, -5915.3), "yaw": 6.16, "mirror": true}, # ~582 m G
	{"id": "n32", "mesh": "m10", "scale": 458.0, "site": Vector2(7348.1, -7013.3), "yaw": 2.88}, # ~592 m G
	{"id": "n33", "mesh": "m12", "scale": 310.0, "site": Vector2(9789.7, -6141.4), "yaw": 4.83, "mirror": true}, # ~501 m G
	{"id": "n34", "mesh": "m03", "scale": 394.0, "site": Vector2(10327.0, -25908.4), "yaw": 4.84, "mirror": true, "snow": 0.17}, # ~1095 m S
	{"id": "n35", "mesh": "m03", "scale": 384.0, "site": Vector2(10618.4, -24156.7), "yaw": 3.33, "snow": 0.21}, # ~1068 m S
	{"id": "n36", "mesh": "m03", "scale": 529.0, "site": Vector2(10684.1, -28650.6), "yaw": 4.68, "mirror": true, "snow": 0.28}, # ~1470 m S+
	{"id": "n37", "mesh": "m04", "scale": 534.0, "site": Vector2(10746.5, -17306.4), "yaw": 2.81}, # ~1035 m R
	{"id": "n38", "mesh": "m08", "scale": 534.0, "site": Vector2(12885.9, -24765.3), "yaw": 4.40, "snow": 0.16}, # ~1053 m S
	{"id": "n39", "mesh": "m04", "scale": 517.0, "site": Vector2(12847.6, -22550.9), "yaw": 3.40}, # ~1003 m R
	{"id": "n40", "mesh": "m02", "scale": 532.0, "site": Vector2(13103.8, -29377.8), "yaw": 0.02, "mirror": true, "snow": 0.29}, # ~1352 m S+
	{"id": "n41", "mesh": "m05", "scale": 300.0, "site": Vector2(13641.9, -14634.6), "yaw": 4.51}, # ~541 m G
	{"id": "n42", "mesh": "m07", "scale": 566.0, "site": Vector2(12823.4, -17246.9), "yaw": 3.23}, # ~1021 m R
	{"id": "n43", "mesh": "m02", "scale": 422.0, "site": Vector2(15050.9, -25010.4), "yaw": 3.17, "snow": 0.18}, # ~1071 m S
	{"id": "n44", "mesh": "m11", "scale": 412.0, "site": Vector2(15340.7, -26997.8), "yaw": 1.51, "snow": 0.20}, # ~1096 m S
	{"id": "n45", "mesh": "m02", "scale": 546.0, "site": Vector2(15737.1, -29777.5), "yaw": 3.14, "snow": 0.28}, # ~1387 m S+
	{"id": "n46", "mesh": "m09", "scale": 491.0, "site": Vector2(16096.5, -17445.3), "yaw": 0.13}, # ~858 m R
	{"id": "n47", "mesh": "m12", "scale": 329.0, "site": Vector2(16486.3, -15564.7), "yaw": 1.51, "mirror": true}, # ~532 m G
	{"id": "n48", "mesh": "m09", "scale": 596.0, "site": Vector2(17308.0, -24147.0), "yaw": 2.77, "snow": 0.15}, # ~1042 m S
	{"id": "n49", "mesh": "m05", "scale": 338.0, "site": Vector2(17458.3, -5554.8), "yaw": 4.89}, # ~608 m G
	{"id": "n50", "mesh": "m08", "scale": 725.0, "site": Vector2(18443.8, -29606.6), "yaw": 5.01, "snow": 0.28}, # ~1428 m S+
	{"id": "n51", "mesh": "m12", "scale": 333.0, "site": Vector2(18431.7, -7325.4), "yaw": 1.43, "mirror": true}, # ~539 m G
	{"id": "n52", "mesh": "m07", "scale": 520.0, "site": Vector2(17703.6, -17358.9), "yaw": 2.74}, # ~937 m R
	{"id": "n53", "mesh": "m10", "scale": 478.0, "site": Vector2(18517.2, -14708.1), "yaw": 2.83}, # ~617 m G
	{"id": "n54", "mesh": "m09", "scale": 644.0, "site": Vector2(19784.4, -23852.2), "yaw": 3.03, "snow": 0.17}, # ~1126 m S
	{"id": "n55", "mesh": "m04", "scale": 513.0, "site": Vector2(19698.8, -21114.4), "yaw": 5.90}, # ~994 m R
	{"id": "n56", "mesh": "m02", "scale": 568.0, "site": Vector2(21766.7, -29880.9), "yaw": 0.05, "mirror": true, "snow": 0.25}, # ~1442 m S+
	{"id": "n57", "mesh": "m04", "scale": 509.0, "site": Vector2(22742.5, -22415.1), "yaw": 0.09}, # ~988 m R
	{"id": "n58", "mesh": "m08", "scale": 576.0, "site": Vector2(22987.3, -24569.2), "yaw": 1.80, "snow": 0.20}, # ~1134 m S
	{"id": "n59", "mesh": "m02", "scale": 564.0, "site": Vector2(24859.2, -29737.3), "yaw": 1.32, "mirror": true, "snow": 0.22}, # ~1434 m S+
	{"id": "n60", "mesh": "m03", "scale": 409.0, "site": Vector2(25073.0, -27413.2), "yaw": 4.87, "snow": 0.18}, # ~1136 m S
	{"id": "n61", "mesh": "m09", "scale": 609.0, "site": Vector2(26868.9, -26928.4), "yaw": 0.14, "snow": 0.20}, # ~1065 m S
	{"id": "n62", "mesh": "m08", "scale": 757.0, "site": Vector2(27276.6, -29758.8), "yaw": 1.91, "snow": 0.29}, # ~1491 m S+
	{"id": "n63", "mesh": "m11", "scale": 420.0, "site": Vector2(30142.3, -25720.6), "yaw": 0.17, "snow": 0.21}, # ~1118 m S
	{"id": "n64", "mesh": "m02", "scale": 573.0, "site": Vector2(30307.1, -28689.6), "yaw": 2.86, "snow": 0.29}, # ~1457 m S+
	# the east ridge (16)
	{"id": "e1", "mesh": "m05", "scale": 319.0, "site": Vector2(23975.9, 6675.0), "yaw": 2.86}, # ~573 m G
	{"id": "e2", "mesh": "m09", "scale": 492.0, "site": Vector2(26041.3, -6581.5), "yaw": 1.65}, # ~861 m R
	{"id": "e3", "mesh": "m07", "scale": 489.0, "site": Vector2(26589.9, 5531.7), "yaw": 1.21}, # ~883 m R
	{"id": "e4", "mesh": "m04", "scale": 470.0, "site": Vector2(26241.1, 9217.5), "yaw": 1.67}, # ~911 m R
	{"id": "e5", "mesh": "m09", "scale": 636.0, "site": Vector2(27085.1, 11577.3), "yaw": 1.78, "snow": 0.19}, # ~1111 m S
	{"id": "e6", "mesh": "m08", "scale": 558.0, "site": Vector2(27304.5, -5706.2), "yaw": 3.02, "snow": 0.20}, # ~1099 m S
	{"id": "e7", "mesh": "m03", "scale": 394.0, "site": Vector2(27757.8, 8167.3), "yaw": 3.15, "snow": 0.15}, # ~1095 m S
	{"id": "e8", "mesh": "m03", "scale": 401.0, "site": Vector2(28023.8, -8437.1), "yaw": 1.20, "snow": 0.15}, # ~1114 m S
	{"id": "e9", "mesh": "m09", "scale": 581.0, "site": Vector2(28182.4, 5333.8), "yaw": 4.44, "snow": 0.18}, # ~1015 m S
	{"id": "e10", "mesh": "m11", "scale": 536.0, "site": Vector2(29619.9, -5600.6), "yaw": 5.06, "snow": 0.23}, # ~1427 m S+
	{"id": "e11", "mesh": "m02", "scale": 555.0, "site": Vector2(29780.8, 11539.6), "yaw": 4.63, "mirror": true, "snow": 0.24}, # ~1409 m S+
	{"id": "e12", "mesh": "m11", "scale": 562.0, "site": Vector2(29907.2, 8500.4), "yaw": 6.14, "snow": 0.22}, # ~1495 m S+
	{"id": "e13", "mesh": "m03", "scale": 519.0, "site": Vector2(30018.3, 14511.4), "yaw": 2.78, "snow": 0.29}, # ~1442 m S+
	{"id": "e14", "mesh": "m02", "scale": 541.0, "site": Vector2(30144.2, -8485.8), "yaw": 4.46, "mirror": true, "snow": 0.29}, # ~1374 m S+
	{"id": "e15", "mesh": "m03", "scale": 518.0, "site": Vector2(30246.1, -11359.3), "yaw": 2.79, "snow": 0.29}, # ~1441 m S+
	{"id": "e16", "mesh": "m02", "scale": 535.0, "site": Vector2(30551.8, 5632.6), "yaw": 1.52, "snow": 0.23}, # ~1360 m S+
	# LAYOUT END
]
## the places kept clear (written with the layout): the ground's lift
## under the mountains (the bake) fades out round them; circles (x, z, r),
## boxes, metres
const KEEP_CIRCLES := [
	Vector3(7680.0, 21760.0, 3520.0), # airfield
	Vector3(23040.0, 16640.0, 2560.0), # transport airfield
	Vector3(3200.0, 10240.0, 5120.0), # capital
	Vector3(-10240.0, 5120.0, 3840.0), # harbour
	Vector3(26240.0, -13440.0, 2880.0), # Stone Tooth
	Vector3(-6400.0, -24320.0, 2240.0), # Citadel
	Vector3(21760.0, -5120.0, 2560.0), # Wolf Ravine
	Vector3(7680.0, -13440.0, 2560.0), # factory
	Vector3(1280.0, -8960.0, 3200.0), # Krota
	Vector3(14080.0, -8960.0, 3200.0), # Vels
]
const KEEP_BOXES := [
	Rect2(-640.0, 20160.0, 16640.0, 3200.0), # runway approaches
	Rect2(21888.0, 8960.0, 2304.0, 15360.0), # transport approaches
	Rect2(-44800.0, -2880.0, 89600.0, 6080.0), # river
	Rect2(6400.0, -39680.0, 2560.0, 24320.0), # serpentine pass
	Rect2(-19200.0, -25920.0, 14080.0, 3200.0), # fjord
	Rect2(-2560.0, 23040.0, 1920.0, 11520.0), # west pass
	Rect2(6720.0, 23040.0, 1920.0, 11520.0), # airfield's pass
	Rect2(18880.0, 23040.0, 1920.0, 11520.0), # east pass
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
## in metres through its scale; `dists` (out from the outline, model units)
## only for the offline bake.
class Peak:
	var id := ""
	var mesh := ""
	var scale := 1.0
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
		f_origin = origin_u * scale
		f_cell = cell_u * scale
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
			dd = lerpf(lerpf(dists[i], dists[i + 1], fx), lerpf(dists[i + fw], dists[i + fw + 1], fx), fy) * scale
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
		var k_s := p.scale / SCALE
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
			mi.scale = Vector3(-p.scale if p.mirror else p.scale, p.scale, p.scale)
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
