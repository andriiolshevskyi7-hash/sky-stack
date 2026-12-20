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
	# the south (65)
	{"id": "s1", "mesh": "m12", "scale": 375.0, "wide": 1.53, "site": Vector2(-12974.9, 22609.1), "yaw": 0.38, "mirror": true}, # ~607 m G
	{"id": "s2", "mesh": "m08", "scale": 571.0, "wide": 1.39, "site": Vector2(-13126.0, 29521.8), "yaw": 1.75, "mirror": true, "snow": 0.18}, # ~1124 m S
	{"id": "s3", "mesh": "m03", "scale": 389.0, "wide": 1.39, "site": Vector2(-12523.5, 25706.0), "yaw": 2.77, "mirror": true, "snow": 0.18}, # ~1080 m S
	{"id": "s4", "mesh": "m05", "scale": 328.0, "wide": 1.57, "site": Vector2(-12801.7, 14183.3), "yaw": 0.34, "mirror": true}, # ~590 m G
	{"id": "s5", "mesh": "m05", "scale": 300.0, "wide": 1.46, "site": Vector2(-11355.1, 7681.2), "yaw": 0.16, "mirror": true}, # ~540 m G
	{"id": "s6", "mesh": "m04", "scale": 451.0, "wide": 1.46, "site": Vector2(-10525.2, 17047.8), "yaw": 3.07, "mirror": true}, # ~875 m R
	{"id": "s7", "mesh": "m02", "scale": 420.0, "wide": 1.43, "site": Vector2(-10634.7, 23411.4), "yaw": 5.10, "snow": 0.20}, # ~1066 m S
	{"id": "s8", "mesh": "m08", "scale": 492.0, "wide": 1.41, "site": Vector2(-10253.5, 20463.8), "yaw": 4.38, "mirror": true}, # ~969 m R
	{"id": "s9", "mesh": "m03", "scale": 369.0, "wide": 1.34, "site": Vector2(-10063.7, 26149.8), "yaw": 3.25, "mirror": true, "snow": 0.17}, # ~1027 m S
	{"id": "s10", "mesh": "m12", "scale": 304.0, "wide": 1.50, "site": Vector2(-9658.5, 13892.8), "yaw": 4.38}, # ~492 m G
	{"id": "s11", "mesh": "m10", "scale": 485.0, "wide": 1.50, "site": Vector2(-9868.7, 9907.9), "yaw": 6.16, "mirror": true}, # ~627 m G
	{"id": "s12", "mesh": "m02", "scale": 536.0, "wide": 1.33, "site": Vector2(-9612.5, 30166.0), "yaw": 4.71, "snow": 0.27}, # ~1362 m S+
	{"id": "s13", "mesh": "m10", "scale": 502.0, "wide": 1.56, "site": Vector2(-7761.5, 17551.5), "yaw": 0.16, "mirror": true}, # ~649 m G
	{"id": "s14", "mesh": "m03", "scale": 370.0, "wide": 1.33, "site": Vector2(-7419.6, 27951.3), "yaw": 0.15, "mirror": true, "snow": 0.15}, # ~1028 m S
	{"id": "s15", "mesh": "m09", "scale": 622.0, "wide": 1.39, "site": Vector2(-6567.3, 23552.4), "yaw": 5.96, "mirror": true, "snow": 0.18}, # ~1088 m S
	{"id": "s16", "mesh": "m07", "scale": 495.0, "wide": 1.59, "site": Vector2(-8284.7, 14274.8), "yaw": 0.07, "mirror": true}, # ~892 m R
	{"id": "s17", "mesh": "m06", "scale": 300.0, "wide": 1.48, "site": Vector2(-6289.3, 19716.8), "yaw": 4.70, "mirror": true}, # ~581 m G
	{"id": "s18", "mesh": "m10", "scale": 479.0, "wide": 1.57, "site": Vector2(-6129.6, 9814.0), "yaw": 3.41}, # ~619 m G
	{"id": "s19", "mesh": "m09", "scale": 632.0, "wide": 1.57, "site": Vector2(-4212.8, 17756.8), "yaw": 2.91, "mirror": true}, # ~1105 m R
	{"id": "s20", "mesh": "m03", "scale": 589.0, "wide": 1.33, "site": Vector2(-3615.6, 29437.7), "yaw": 6.22, "mirror": true, "snow": 0.22}, # ~1638 m S+
	{"id": "s21", "mesh": "m12", "scale": 424.0, "wide": 1.53, "site": Vector2(-2928.7, 14335.5), "yaw": 3.38}, # ~687 m G
	{"id": "s22", "mesh": "m10", "scale": 380.0, "wide": 1.46, "site": Vector2(-2933.8, 9016.2), "yaw": 5.96, "mirror": true}, # ~490 m G
	{"id": "s23", "mesh": "m10", "scale": 395.0, "wide": 1.54, "site": Vector2(-530.7, 7985.5), "yaw": 0.28, "mirror": true}, # ~510 m G
	{"id": "s24", "mesh": "m12", "scale": 472.0, "wide": 1.50, "site": Vector2(243.5, 10664.9), "yaw": 4.46}, # ~764 m G
	{"id": "s25", "mesh": "m03", "scale": 591.0, "wide": 1.39, "site": Vector2(445.5, 27513.7), "yaw": 4.60, "mirror": true, "snow": 0.25}, # ~1642 m S+
	{"id": "s26", "mesh": "m07", "scale": 693.0, "wide": 1.46, "site": Vector2(-997.1, 15467.3), "yaw": 6.17, "mirror": true}, # ~1249 m R
	{"id": "s27", "mesh": "m08", "scale": 722.0, "wide": 1.35, "site": Vector2(3186.9, 24574.9), "yaw": 4.88, "mirror": true, "snow": 0.20}, # ~1423 m S
	{"id": "s28", "mesh": "m08", "scale": 913.0, "wide": 1.34, "site": Vector2(4423.5, 29719.9), "yaw": 1.45, "mirror": true, "snow": 0.29}, # ~1798 m S+
	{"id": "s29", "mesh": "m06", "scale": 355.0, "wide": 1.54, "site": Vector2(4873.0, 17838.6), "yaw": 2.86}, # ~688 m G
	{"id": "s30", "mesh": "m06", "scale": 376.0, "wide": 1.58, "site": Vector2(4837.0, 12418.5), "yaw": 6.17, "mirror": true}, # ~729 m G
	{"id": "s31", "mesh": "m06", "scale": 300.0, "wide": 1.58, "site": Vector2(6208.4, 9457.3), "yaw": 4.89}, # ~581 m G
	{"id": "s32", "mesh": "m12", "scale": 454.0, "wide": 1.47, "site": Vector2(7295.7, 15466.5), "yaw": 6.13, "mirror": true}, # ~735 m G
	{"id": "s33", "mesh": "m10", "scale": 483.0, "wide": 1.47, "site": Vector2(7979.6, 10935.9), "yaw": 2.80}, # ~624 m G
	{"id": "s34", "mesh": "m10", "scale": 480.0, "wide": 1.47, "site": Vector2(8160.2, 8078.9), "yaw": 3.51}, # ~620 m G
	{"id": "s35", "mesh": "m10", "scale": 610.0, "wide": 1.46, "site": Vector2(8364.9, 18350.1), "yaw": 6.11, "mirror": true}, # ~788 m G
	{"id": "s36", "mesh": "m06", "scale": 348.0, "wide": 1.55, "site": Vector2(10402.8, 15638.0), "yaw": 4.32}, # ~674 m G
	{"id": "s37", "mesh": "m09", "scale": 947.0, "wide": 1.35, "site": Vector2(10633.6, 28319.5), "yaw": 3.42, "mirror": true, "snow": 0.24}, # ~1655 m S+
	{"id": "s38", "mesh": "m10", "scale": 593.0, "wide": 1.59, "site": Vector2(11554.5, 11443.5), "yaw": 6.26, "mirror": true}, # ~766 m G
	{"id": "s39", "mesh": "m12", "scale": 440.0, "wide": 1.46, "site": Vector2(12651.3, 19641.5), "yaw": 3.53}, # ~712 m G
	{"id": "s40", "mesh": "m10", "scale": 441.0, "wide": 1.55, "site": Vector2(13240.6, 8133.9), "yaw": 3.46}, # ~569 m G
	{"id": "s41", "mesh": "m07", "scale": 663.0, "wide": 1.47, "site": Vector2(12206.7, 16812.9), "yaw": 0.37, "mirror": true}, # ~1196 m R
	{"id": "s42", "mesh": "m05", "scale": 327.0, "wide": 1.56, "site": Vector2(15275.1, 11157.1), "yaw": 1.64, "mirror": true}, # ~588 m G
	{"id": "s43", "mesh": "m03", "scale": 620.0, "wide": 1.36, "site": Vector2(16454.5, 30368.9), "yaw": 4.74, "mirror": true, "snow": 0.23}, # ~1725 m S+
	{"id": "s44", "mesh": "m03", "scale": 562.0, "wide": 1.36, "site": Vector2(17075.8, 25699.7), "yaw": 5.03, "mirror": true, "snow": 0.18}, # ~1564 m S
	{"id": "s45", "mesh": "m12", "scale": 469.0, "wide": 1.57, "site": Vector2(17942.3, 21510.9), "yaw": 3.23}, # ~759 m G
	{"id": "s46", "mesh": "m06", "scale": 412.0, "wide": 1.53, "site": Vector2(17413.3, 14325.9), "yaw": 2.84}, # ~797 m G
	{"id": "s47", "mesh": "m12", "scale": 407.0, "wide": 1.49, "site": Vector2(18330.0, 11821.8), "yaw": 3.17}, # ~659 m G
	{"id": "s48", "mesh": "m06", "scale": 300.0, "wide": 1.52, "site": Vector2(17774.5, 9247.0), "yaw": 0.05, "mirror": true}, # ~581 m G
	{"id": "s49", "mesh": "m04", "scale": 584.0, "wide": 1.50, "site": Vector2(18892.4, 17656.7), "yaw": 6.20, "mirror": true}, # ~1133 m R
	{"id": "s50", "mesh": "m12", "scale": 413.0, "wide": 1.57, "site": Vector2(21063.8, 14216.0), "yaw": 4.35}, # ~669 m G
	{"id": "s51", "mesh": "m06", "scale": 332.0, "wide": 1.54, "site": Vector2(20367.2, 10692.3), "yaw": 6.22, "mirror": true}, # ~643 m G
	{"id": "s52", "mesh": "m05", "scale": 334.0, "wide": 1.57, "site": Vector2(21032.1, 7677.7), "yaw": 4.94, "mirror": true}, # ~602 m G
	{"id": "s53", "mesh": "m12", "scale": 327.0, "wide": 1.58, "site": Vector2(21394.3, 22107.4), "yaw": 2.83}, # ~528 m G
	{"id": "s54", "mesh": "m02", "scale": 409.0, "wide": 1.31, "site": Vector2(21929.8, 29399.1), "yaw": 3.19, "snow": 0.16}, # ~1039 m S
	{"id": "s55", "mesh": "m03", "scale": 382.0, "wide": 1.34, "site": Vector2(23568.7, 27633.3), "yaw": 3.07, "mirror": true, "snow": 0.20}, # ~1062 m S
	{"id": "s56", "mesh": "m12", "scale": 307.0, "wide": 1.46, "site": Vector2(25239.2, 11784.9), "yaw": 4.45}, # ~497 m G
	{"id": "s57", "mesh": "m05", "scale": 300.0, "wide": 1.55, "site": Vector2(25547.7, 21895.8), "yaw": 3.04, "mirror": true}, # ~540 m G
	{"id": "s58", "mesh": "m02", "scale": 556.0, "wide": 1.37, "site": Vector2(25602.1, 30050.6), "yaw": 1.74, "snow": 0.25}, # ~1412 m S+
	{"id": "s59", "mesh": "m09", "scale": 603.0, "wide": 1.40, "site": Vector2(25822.1, 25546.7), "yaw": 3.01, "mirror": true, "snow": 0.18}, # ~1054 m S
	{"id": "s60", "mesh": "m04", "scale": 518.0, "wide": 1.41, "site": Vector2(26596.0, 19202.8), "yaw": 0.14, "mirror": true}, # ~1004 m R
	{"id": "s61", "mesh": "m05", "scale": 300.0, "wide": 1.48, "site": Vector2(26856.6, 22413.0), "yaw": 1.18, "mirror": true}, # ~540 m G
	{"id": "s62", "mesh": "m11", "scale": 403.0, "wide": 1.41, "site": Vector2(28456.3, 31118.6), "yaw": 0.17, "mirror": true, "snow": 0.17}, # ~1072 m S
	{"id": "s63", "mesh": "m11", "scale": 415.0, "wide": 1.42, "site": Vector2(30049.0, 24892.6), "yaw": 2.91, "mirror": true, "snow": 0.16}, # ~1103 m S
	{"id": "s64", "mesh": "m07", "scale": 574.0, "wide": 1.47, "site": Vector2(28736.6, 19800.5), "yaw": 6.03, "mirror": true}, # ~1035 m R
	{"id": "s65", "mesh": "m08", "scale": 556.0, "wide": 1.37, "site": Vector2(30936.4, 28748.6), "yaw": 1.42, "mirror": true, "snow": 0.20}, # ~1096 m S
	# the north (102)
	{"id": "n1", "mesh": "m04", "scale": 444.0, "wide": 1.58, "site": Vector2(-12726.1, -17496.4), "yaw": 6.23}, # ~861 m R
	{"id": "n2", "mesh": "m12", "scale": 312.0, "wide": 1.47, "site": Vector2(-12128.3, -5773.8), "yaw": 4.88, "mirror": true}, # ~505 m G
	{"id": "n3", "mesh": "m07", "scale": 499.0, "wide": 1.56, "site": Vector2(-13367.9, -13876.2), "yaw": 3.11}, # ~899 m R
	{"id": "n4", "mesh": "m02", "scale": 581.0, "wide": 1.31, "site": Vector2(-11725.2, -29342.2), "yaw": 4.37, "mirror": true, "snow": 0.27}, # ~1477 m S+
	{"id": "n5", "mesh": "m08", "scale": 564.0, "wide": 1.35, "site": Vector2(-10501.8, -21247.0), "yaw": 1.35, "snow": 0.19}, # ~1111 m S
	{"id": "n6", "mesh": "m05", "scale": 300.0, "wide": 1.54, "site": Vector2(-10831.0, -9305.9), "yaw": 3.17}, # ~540 m G
	{"id": "n7", "mesh": "m12", "scale": 302.0, "wide": 1.58, "site": Vector2(-10156.6, -7814.2), "yaw": 1.48, "mirror": true}, # ~489 m G
	{"id": "n8", "mesh": "m05", "scale": 300.0, "wide": 1.52, "site": Vector2(-9855.5, -12080.8), "yaw": 1.50}, # ~540 m G
	{"id": "n9", "mesh": "m05", "scale": 313.0, "wide": 1.47, "site": Vector2(-9099.5, -5226.6), "yaw": 4.94}, # ~563 m G
	{"id": "n10", "mesh": "m06", "scale": 300.0, "wide": 1.49, "site": Vector2(-9408.4, -18960.0), "yaw": 3.24}, # ~581 m G
	{"id": "n11", "mesh": "m03", "scale": 319.0, "wide": 1.46, "site": Vector2(-9033.6, -13938.4), "yaw": 2.92}, # ~888 m R
	{"id": "n12", "mesh": "m12", "scale": 315.0, "wide": 1.53, "site": Vector2(-9034.7, -16526.5), "yaw": 1.48, "mirror": true}, # ~509 m G
	{"id": "n13", "mesh": "m03", "scale": 368.0, "wide": 1.33, "site": Vector2(-8633.6, -27344.4), "yaw": 4.93, "snow": 0.21}, # ~1022 m S
	{"id": "n14", "mesh": "m10", "scale": 403.0, "wide": 1.54, "site": Vector2(-8516.3, -9951.3), "yaw": 3.33}, # ~521 m G
	{"id": "n15", "mesh": "m02", "scale": 448.0, "wide": 1.40, "site": Vector2(-7876.1, -30958.4), "yaw": 1.58, "mirror": true, "snow": 0.17}, # ~1139 m S
	{"id": "n16", "mesh": "m11", "scale": 417.0, "wide": 1.41, "site": Vector2(-7468.9, -21184.0), "yaw": 1.89, "snow": 0.18}, # ~1108 m S
	{"id": "n17", "mesh": "m10", "scale": 436.0, "wide": 1.59, "site": Vector2(-7118.3, -5761.7), "yaw": 6.16, "mirror": true}, # ~564 m G
	{"id": "n18", "mesh": "m05", "scale": 316.0, "wide": 1.58, "site": Vector2(-7024.8, -18452.7), "yaw": 3.34}, # ~568 m G
	{"id": "n19", "mesh": "m06", "scale": 312.0, "wide": 1.49, "site": Vector2(-6592.5, -15299.0), "yaw": 3.07}, # ~605 m G
	{"id": "n20", "mesh": "m06", "scale": 300.0, "wide": 1.54, "site": Vector2(-5896.0, -8534.8), "yaw": 4.51, "mirror": true}, # ~581 m G
	{"id": "n21", "mesh": "m08", "scale": 725.0, "wide": 1.32, "site": Vector2(-5739.1, -28275.1), "yaw": 4.50, "snow": 0.30}, # ~1428 m S+
	{"id": "n22", "mesh": "m06", "scale": 327.0, "wide": 1.59, "site": Vector2(-5674.9, -10471.2), "yaw": 2.77}, # ~633 m G
	{"id": "n23", "mesh": "m12", "scale": 311.0, "wide": 1.48, "site": Vector2(-4613.3, -12621.1), "yaw": 4.93, "mirror": true}, # ~503 m G
	{"id": "n24", "mesh": "m08", "scale": 461.0, "wide": 1.54, "site": Vector2(-4489.6, -17333.4), "yaw": 1.32}, # ~909 m R
	{"id": "n25", "mesh": "m06", "scale": 300.0, "wide": 1.46, "site": Vector2(-4645.7, -6938.3), "yaw": 5.90, "mirror": true}, # ~581 m G
	{"id": "n26", "mesh": "m03", "scale": 381.0, "wide": 1.31, "site": Vector2(-3829.8, -30896.9), "yaw": 6.01, "snow": 0.20}, # ~1059 m S
	{"id": "n27", "mesh": "m08", "scale": 514.0, "wide": 1.36, "site": Vector2(-3162.8, -24767.1), "yaw": 4.70, "snow": 0.16}, # ~1013 m S
	{"id": "n28", "mesh": "m09", "scale": 616.0, "wide": 1.39, "site": Vector2(-3472.0, -21904.2), "yaw": 5.93, "snow": 0.16}, # ~1078 m S
	{"id": "n29", "mesh": "m05", "scale": 300.0, "wide": 1.48, "site": Vector2(-1906.3, -9338.1), "yaw": 6.12}, # ~540 m G
	{"id": "n30", "mesh": "m02", "scale": 408.0, "wide": 1.31, "site": Vector2(-2142.0, -27748.1), "yaw": 4.74, "mirror": true, "snow": 0.18}, # ~1036 m S
	{"id": "n31", "mesh": "m04", "scale": 448.0, "wide": 1.56, "site": Vector2(-2087.2, -13314.8), "yaw": 2.93}, # ~869 m R
	{"id": "n32", "mesh": "m06", "scale": 325.0, "wide": 1.52, "site": Vector2(-2259.0, -5601.0), "yaw": 6.08, "mirror": true}, # ~629 m G
	{"id": "n33", "mesh": "m04", "scale": 451.0, "wide": 1.52, "site": Vector2(-1436.8, -17194.0), "yaw": 2.90}, # ~875 m R
	{"id": "n34", "mesh": "m04", "scale": 451.0, "wide": 1.53, "site": Vector2(-114.6, -24333.3), "yaw": 2.79}, # ~874 m R
	{"id": "n35", "mesh": "m03", "scale": 381.0, "wide": 1.30, "site": Vector2(112.6, -30872.8), "yaw": 4.90, "mirror": true, "snow": 0.17}, # ~1059 m S
	{"id": "n36", "mesh": "m12", "scale": 344.0, "wide": 1.46, "site": Vector2(706.8, -5916.6), "yaw": 4.44, "mirror": true}, # ~556 m G
	{"id": "n37", "mesh": "m09", "scale": 623.0, "wide": 1.42, "site": Vector2(199.1, -20835.2), "yaw": 0.21, "snow": 0.16}, # ~1089 m S
	{"id": "n38", "mesh": "m06", "scale": 324.0, "wide": 1.57, "site": Vector2(1178.3, -11902.9), "yaw": 3.45}, # ~627 m G
	{"id": "n39", "mesh": "m08", "scale": 444.0, "wide": 1.54, "site": Vector2(1778.2, -14901.9), "yaw": 1.78}, # ~875 m R
	{"id": "n40", "mesh": "m09", "scale": 786.0, "wide": 1.33, "site": Vector2(1435.5, -27938.6), "yaw": 6.04, "snow": 0.26}, # ~1375 m S+
	{"id": "n41", "mesh": "m03", "scale": 364.0, "wide": 1.31, "site": Vector2(2808.8, -24365.0), "yaw": 3.33, "snow": 0.16}, # ~1011 m S
	{"id": "n42", "mesh": "m05", "scale": 317.0, "wide": 1.54, "site": Vector2(3121.8, -6475.3), "yaw": 0.35}, # ~570 m G
	{"id": "n43", "mesh": "m06", "scale": 300.0, "wide": 1.55, "site": Vector2(3955.5, -9079.5), "yaw": 4.87}, # ~581 m G
	{"id": "n44", "mesh": "m07", "scale": 534.0, "wide": 1.49, "site": Vector2(2627.7, -17144.9), "yaw": 3.27}, # ~963 m R
	{"id": "n45", "mesh": "m05", "scale": 304.0, "wide": 1.45, "site": Vector2(3951.2, -13901.4), "yaw": 2.97}, # ~547 m G
	{"id": "n46", "mesh": "m11", "scale": 420.0, "wide": 1.40, "site": Vector2(5338.4, -22734.1), "yaw": 5.98, "snow": 0.17}, # ~1118 m S
	{"id": "n47", "mesh": "m06", "scale": 315.0, "wide": 1.48, "site": Vector2(5142.1, -11944.2), "yaw": 3.41}, # ~609 m G
	{"id": "n48", "mesh": "m02", "scale": 410.0, "wide": 1.41, "site": Vector2(5563.1, -31081.6), "yaw": 3.48, "snow": 0.16}, # ~1041 m S
	{"id": "n49", "mesh": "m08", "scale": 522.0, "wide": 1.36, "site": Vector2(5565.3, -28123.0), "yaw": 4.39, "snow": 0.19}, # ~1028 m S
	{"id": "n50", "mesh": "m12", "scale": 325.0, "wide": 1.47, "site": Vector2(6070.5, -6918.6), "yaw": 4.73, "mirror": true}, # ~526 m G
	{"id": "n51", "mesh": "m05", "scale": 300.0, "wide": 1.46, "site": Vector2(6124.7, -10226.6), "yaw": 0.30}, # ~540 m G
	{"id": "n52", "mesh": "m06", "scale": 300.0, "wide": 1.46, "site": Vector2(6350.1, -19069.0), "yaw": 4.96}, # ~581 m G
	{"id": "n53", "mesh": "m06", "scale": 300.0, "wide": 1.54, "site": Vector2(9088.0, -8188.2), "yaw": 4.51}, # ~581 m G
	{"id": "n54", "mesh": "m05", "scale": 314.0, "wide": 1.50, "site": Vector2(9864.2, -11090.8), "yaw": 5.88}, # ~565 m G
	{"id": "n55", "mesh": "m11", "scale": 532.0, "wide": 1.36, "site": Vector2(9587.6, -30026.1), "yaw": 2.84, "snow": 0.26}, # ~1416 m S+
	{"id": "n56", "mesh": "m05", "scale": 300.0, "wide": 1.46, "site": Vector2(9916.4, -17170.0), "yaw": 4.37}, # ~540 m G
	{"id": "n57", "mesh": "m11", "scale": 428.0, "wide": 1.32, "site": Vector2(9965.8, -20753.5), "yaw": 2.83, "snow": 0.18}, # ~1138 m S
	{"id": "n58", "mesh": "m02", "scale": 403.0, "wide": 1.41, "site": Vector2(10124.4, -24790.1), "yaw": 6.07, "mirror": true, "snow": 0.16}, # ~1025 m S
	{"id": "n59", "mesh": "m07", "scale": 538.0, "wide": 1.48, "site": Vector2(9232.5, -13997.8), "yaw": 3.17}, # ~970 m R
	{"id": "n60", "mesh": "m06", "scale": 314.0, "wide": 1.59, "site": Vector2(11157.6, -6442.1), "yaw": 6.02, "mirror": true}, # ~607 m G
	{"id": "n61", "mesh": "m05", "scale": 300.0, "wide": 1.58, "site": Vector2(11870.5, -10483.5), "yaw": 0.22}, # ~540 m G
	{"id": "n62", "mesh": "m02", "scale": 428.0, "wide": 1.33, "site": Vector2(12657.7, -21453.9), "yaw": 2.88, "snow": 0.16}, # ~1088 m S
	{"id": "n63", "mesh": "m06", "scale": 300.0, "wide": 1.59, "site": Vector2(12452.9, -17902.3), "yaw": 3.20}, # ~581 m G
	{"id": "n64", "mesh": "m05", "scale": 300.0, "wide": 1.46, "site": Vector2(12610.9, -11651.7), "yaw": 2.84}, # ~540 m G
	{"id": "n65", "mesh": "m03", "scale": 400.0, "wide": 1.38, "site": Vector2(13606.8, -24490.1), "yaw": 4.36, "mirror": true, "snow": 0.17}, # ~1111 m S
	{"id": "n66", "mesh": "m05", "scale": 300.0, "wide": 1.55, "site": Vector2(13746.6, -6180.2), "yaw": 4.33}, # ~540 m G
	{"id": "n67", "mesh": "m09", "scale": 847.0, "wide": 1.37, "site": Vector2(13655.2, -28557.3), "yaw": 6.17, "snow": 0.27}, # ~1480 m S+
	{"id": "n68", "mesh": "m07", "scale": 533.0, "wide": 1.44, "site": Vector2(14109.7, -17498.0), "yaw": 3.02}, # ~961 m R
	{"id": "n69", "mesh": "m09", "scale": 487.0, "wide": 1.58, "site": Vector2(15315.4, -12886.9), "yaw": 0.12}, # ~851 m R
	{"id": "n70", "mesh": "m02", "scale": 415.0, "wide": 1.44, "site": Vector2(15773.4, -20730.7), "yaw": 5.11, "mirror": true, "snow": 0.15}, # ~1055 m S
	{"id": "n71", "mesh": "m05", "scale": 335.0, "wide": 1.48, "site": Vector2(16790.7, -9174.3), "yaw": 4.49}, # ~603 m G
	{"id": "n72", "mesh": "m12", "scale": 337.0, "wide": 1.57, "site": Vector2(16527.1, -5779.6), "yaw": 1.67, "mirror": true}, # ~546 m G
	{"id": "n73", "mesh": "m06", "scale": 325.0, "wide": 1.51, "site": Vector2(17755.7, -15966.9), "yaw": 3.22}, # ~630 m G
	{"id": "n74", "mesh": "m02", "scale": 433.0, "wide": 1.40, "site": Vector2(18230.6, -25112.5), "yaw": 4.80, "mirror": true, "snow": 0.18}, # ~1099 m S
	{"id": "n75", "mesh": "m03", "scale": 403.0, "wide": 1.42, "site": Vector2(18492.4, -29355.9), "yaw": 4.73, "snow": 0.20}, # ~1120 m S
	{"id": "n76", "mesh": "m05", "scale": 300.0, "wide": 1.47, "site": Vector2(18779.8, -18505.4), "yaw": 0.19}, # ~540 m G
	{"id": "n77", "mesh": "m08", "scale": 524.0, "wide": 1.32, "site": Vector2(18797.8, -21945.7), "yaw": 1.66, "snow": 0.19}, # ~1033 m S
	{"id": "n78", "mesh": "m02", "scale": 356.0, "wide": 1.58, "site": Vector2(19132.3, -13316.5), "yaw": 1.64, "mirror": true}, # ~903 m R
	{"id": "n79", "mesh": "m12", "scale": 366.0, "wide": 1.52, "site": Vector2(19348.3, -5539.8), "yaw": 0.22, "mirror": true}, # ~593 m G
	{"id": "n80", "mesh": "m10", "scale": 375.0, "wide": 1.60, "site": Vector2(18868.2, -8287.1), "yaw": 3.29}, # ~484 m G
	{"id": "n81", "mesh": "m12", "scale": 340.0, "wide": 1.45, "site": Vector2(20646.3, -17245.9), "yaw": 0.18, "mirror": true}, # ~550 m G
	{"id": "n82", "mesh": "m05", "scale": 300.0, "wide": 1.51, "site": Vector2(20588.9, -11044.7), "yaw": 3.48}, # ~540 m G
	{"id": "n83", "mesh": "m03", "scale": 402.0, "wide": 1.35, "site": Vector2(20873.0, -25784.1), "yaw": 3.53, "snow": 0.21}, # ~1116 m S
	{"id": "n84", "mesh": "m11", "scale": 546.0, "wide": 1.38, "site": Vector2(21440.0, -28821.3), "yaw": 2.90, "snow": 0.23}, # ~1452 m S+
	{"id": "n85", "mesh": "m02", "scale": 432.0, "wide": 1.42, "site": Vector2(21632.0, -20699.4), "yaw": 1.21, "mirror": true, "snow": 0.17}, # ~1098 m S
	{"id": "n86", "mesh": "m05", "scale": 346.0, "wide": 1.53, "site": Vector2(21565.4, -9591.8), "yaw": 1.24}, # ~623 m G
	{"id": "n87", "mesh": "m05", "scale": 300.0, "wide": 1.46, "site": Vector2(21990.2, -14276.7), "yaw": 2.77}, # ~540 m G
	{"id": "n88", "mesh": "m12", "scale": 302.0, "wide": 1.46, "site": Vector2(22837.8, -12390.2), "yaw": 6.19, "mirror": true}, # ~488 m G
	{"id": "n89", "mesh": "m12", "scale": 344.0, "wide": 1.59, "site": Vector2(23130.3, -7572.4), "yaw": 0.16, "mirror": true}, # ~556 m G
	{"id": "n90", "mesh": "m02", "scale": 429.0, "wide": 1.37, "site": Vector2(23336.6, -22867.3), "yaw": 4.97, "mirror": true, "snow": 0.18}, # ~1089 m S
	{"id": "n91", "mesh": "m11", "scale": 417.0, "wide": 1.41, "site": Vector2(23448.6, -26287.8), "yaw": 6.25, "snow": 0.21}, # ~1108 m S
	{"id": "n92", "mesh": "m07", "scale": 562.0, "wide": 1.50, "site": Vector2(21896.8, -17048.5), "yaw": 3.41}, # ~1013 m R
	{"id": "n93", "mesh": "m10", "scale": 454.0, "wide": 1.47, "site": Vector2(23950.4, -9395.6), "yaw": 3.16}, # ~587 m G
	{"id": "n94", "mesh": "m03", "scale": 393.0, "wide": 1.31, "site": Vector2(24319.6, -28960.7), "yaw": 4.99, "snow": 0.17}, # ~1091 m S
	{"id": "n95", "mesh": "m08", "scale": 525.0, "wide": 1.39, "site": Vector2(26098.4, -23811.7), "yaw": 1.18, "snow": 0.18}, # ~1034 m S
	{"id": "n96", "mesh": "m10", "scale": 398.0, "wide": 1.60, "site": Vector2(25996.4, -19476.4), "yaw": 2.89}, # ~514 m G
	{"id": "n97", "mesh": "m06", "scale": 300.0, "wide": 1.50, "site": Vector2(26632.0, -17309.5), "yaw": 4.91, "mirror": true}, # ~581 m G
	{"id": "n98", "mesh": "m08", "scale": 721.0, "wide": 1.33, "site": Vector2(26710.4, -26892.1), "yaw": 4.42, "snow": 0.24}, # ~1421 m S+
	{"id": "n99", "mesh": "m09", "scale": 630.0, "wide": 1.42, "site": Vector2(29315.5, -21477.6), "yaw": 3.40, "snow": 0.21}, # ~1101 m S
	{"id": "n100", "mesh": "m08", "scale": 494.0, "wide": 1.55, "site": Vector2(29634.8, -17660.9), "yaw": 4.94}, # ~973 m R
	{"id": "n101", "mesh": "m09", "scale": 607.0, "wide": 1.36, "site": Vector2(30951.3, -25069.4), "yaw": 3.01, "snow": 0.20}, # ~1062 m S
	{"id": "n102", "mesh": "m08", "scale": 721.0, "wide": 1.37, "site": Vector2(30681.8, -28848.5), "yaw": 4.98, "snow": 0.28}, # ~1420 m S+
	# the east ridge (18)
	{"id": "e1", "mesh": "m07", "scale": 505.0, "wide": 1.43, "site": Vector2(25189.2, -5894.1), "yaw": 1.66}, # ~911 m R
	{"id": "e2", "mesh": "m10", "scale": 449.0, "wide": 1.55, "site": Vector2(25799.3, 4184.8), "yaw": 4.72, "mirror": true}, # ~580 m G
	{"id": "e3", "mesh": "m05", "scale": 300.0, "wide": 1.52, "site": Vector2(25602.8, 16214.0), "yaw": 1.74}, # ~540 m G
	{"id": "e4", "mesh": "m06", "scale": 300.0, "wide": 1.52, "site": Vector2(26349.6, 7975.6), "yaw": 3.41, "mirror": true}, # ~581 m G
	{"id": "e5", "mesh": "m02", "scale": 341.0, "wide": 1.51, "site": Vector2(26382.5, 10321.4), "yaw": 0.35, "mirror": true}, # ~867 m R
	{"id": "e6", "mesh": "m06", "scale": 300.0, "wide": 1.53, "site": Vector2(26443.8, -7523.0), "yaw": 1.77}, # ~581 m G
	{"id": "e7", "mesh": "m08", "scale": 460.0, "wide": 1.42, "site": Vector2(26692.1, 13462.6), "yaw": 5.93}, # ~907 m R
	{"id": "e8", "mesh": "m05", "scale": 330.0, "wide": 1.53, "site": Vector2(26545.4, -10696.3), "yaw": 3.16}, # ~594 m G
	{"id": "e9", "mesh": "m05", "scale": 300.0, "wide": 1.46, "site": Vector2(27690.3, 9175.9), "yaw": 3.30}, # ~540 m G
	{"id": "e10", "mesh": "m02", "scale": 407.0, "wide": 1.32, "site": Vector2(28307.3, -5746.5), "yaw": 4.52, "mirror": true, "snow": 0.17}, # ~1034 m S
	{"id": "e11", "mesh": "m03", "scale": 393.0, "wide": 1.44, "site": Vector2(28501.7, -15033.0), "yaw": 3.30, "mirror": true, "snow": 0.19}, # ~1093 m S
	{"id": "e12", "mesh": "m11", "scale": 388.0, "wide": 1.39, "site": Vector2(28688.7, 11465.7), "yaw": 5.97, "snow": 0.17}, # ~1031 m S
	{"id": "e13", "mesh": "m11", "scale": 541.0, "wide": 1.35, "site": Vector2(28822.9, 5567.6), "yaw": 0.01, "snow": 0.24}, # ~1438 m S+
	{"id": "e14", "mesh": "m03", "scale": 520.0, "wide": 1.36, "site": Vector2(29838.7, -8529.1), "yaw": 1.70, "snow": 0.25}, # ~1445 m S+
	{"id": "e15", "mesh": "m08", "scale": 728.0, "wide": 1.37, "site": Vector2(29868.8, 14779.8), "yaw": 3.34, "snow": 0.25}, # ~1435 m S+
	{"id": "e16", "mesh": "m02", "scale": 426.0, "wide": 1.33, "site": Vector2(30548.5, -4218.3), "yaw": 1.78, "snow": 0.20}, # ~1081 m S
	{"id": "e17", "mesh": "m02", "scale": 541.0, "wide": 1.30, "site": Vector2(30638.7, 8417.0), "yaw": 1.18, "snow": 0.25}, # ~1375 m S+
	{"id": "e18", "mesh": "m02", "scale": 556.0, "wide": 1.30, "site": Vector2(30867.4, -11954.7), "yaw": 0.39, "mirror": true, "snow": 0.28}, # ~1413 m S+
	# LAYOUT END
]
## the places kept clear (written with the layout): the ground's lift
## under the mountains (the bake) fades out round them; circles (x, z, r),
## boxes, metres
const KEEP_CIRCLES := [
	Vector3(7680.0, 21760.0, 1280.0), # airfield
	Vector3(23040.0, 16640.0, 1066.7), # transport airfield
	Vector3(3200.0, 10240.0, 1493.3), # capital
	Vector3(-10240.0, 5120.0, 1706.7), # harbour
	Vector3(26240.0, -13440.0, 1066.7), # Stone Tooth
	Vector3(-6400.0, -24320.0, 1066.7), # Citadel
	Vector3(21760.0, -5120.0, 1066.7), # Wolf Ravine
	Vector3(7680.0, -13440.0, 1066.7), # factory
	Vector3(1280.0, -8960.0, 1280.0), # Krota
	Vector3(14080.0, -8960.0, 1280.0), # Vels
	Vector3(7040.0, -4480.0, 1066.7), # Pelmen's village
	Vector3(-1280.0, 23040.0, 853.3), # S2 mountain post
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
		var path := DIR + "pad_%s_%s.res" % [kind, pads[i].get("name", str(i))]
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
