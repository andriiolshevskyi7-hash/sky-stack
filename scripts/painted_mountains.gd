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
	# the south (51)
	{"id": "s1", "mesh": "m03", "scale": 505.0, "wide": 1.43, "site": Vector2(-14382.0, 24084.8), "yaw": 0.06, "mirror": true, "snow": 0.19}, # ~1405 m S
	{"id": "s2", "mesh": "m09", "scale": 861.0, "wide": 1.41, "site": Vector2(-14510.9, 28796.4), "yaw": 3.24, "mirror": true, "snow": 0.20}, # ~1505 m S
	{"id": "s3", "mesh": "m08", "scale": 668.0, "wide": 1.51, "site": Vector2(-11231.1, 17407.9), "yaw": 5.05, "mirror": true}, # ~1316 m R
	{"id": "s4", "mesh": "m06", "scale": 392.0, "wide": 1.46, "site": Vector2(-11166.0, 14094.3), "yaw": 6.14, "mirror": true}, # ~759 m G
	{"id": "s5", "mesh": "m02", "scale": 596.0, "wide": 1.34, "site": Vector2(-10474.1, 23592.9), "yaw": 5.89, "mirror": true, "snow": 0.20}, # ~1515 m S
	{"id": "s6", "mesh": "m10", "scale": 680.0, "wide": 1.59, "site": Vector2(-10280.8, 10575.8), "yaw": 0.05, "mirror": true}, # ~879 m G
	{"id": "s7", "mesh": "m02", "scale": 643.0, "wide": 1.33, "site": Vector2(-9631.3, 30147.0), "yaw": 4.71, "snow": 0.27}, # ~1635 m S+
	{"id": "s8", "mesh": "m07", "scale": 660.0, "wide": 1.43, "site": Vector2(-9167.4, 14675.7), "yaw": 6.07, "mirror": true}, # ~1190 m R
	{"id": "s9", "mesh": "m12", "scale": 540.0, "wide": 1.50, "site": Vector2(-6366.6, 18083.7), "yaw": 5.06}, # ~875 m G
	{"id": "s10", "mesh": "m02", "scale": 576.0, "wide": 1.43, "site": Vector2(-6237.5, 24001.2), "yaw": 3.52, "snow": 0.20}, # ~1464 m S
	{"id": "s11", "mesh": "m05", "scale": 474.0, "wide": 1.57, "site": Vector2(-5335.2, 8090.9), "yaw": 2.90, "mirror": true}, # ~853 m G
	{"id": "s12", "mesh": "m12", "scale": 527.0, "wide": 1.58, "site": Vector2(-4779.4, 12713.4), "yaw": 1.93}, # ~854 m G
	{"id": "s13", "mesh": "m03", "scale": 514.0, "wide": 1.38, "site": Vector2(-3534.5, 29381.2), "yaw": 4.43, "mirror": true, "snow": 0.18}, # ~1430 m S
	{"id": "s14", "mesh": "m12", "scale": 482.0, "wide": 1.56, "site": Vector2(-2980.5, 15439.6), "yaw": 4.83}, # ~780 m G
	{"id": "s15", "mesh": "m05", "scale": 413.0, "wide": 1.48, "site": Vector2(-1575.7, 8741.6), "yaw": 2.98, "mirror": true}, # ~744 m G
	{"id": "s16", "mesh": "m09", "scale": 658.0, "wide": 1.40, "site": Vector2(-1572.8, 18992.2), "yaw": 3.47, "mirror": true}, # ~1151 m R
	{"id": "s17", "mesh": "m05", "scale": 445.0, "wide": 1.47, "site": Vector2(-326.7, 10994.9), "yaw": 4.86, "mirror": true}, # ~801 m G
	{"id": "s18", "mesh": "m05", "scale": 400.0, "wide": 1.46, "site": Vector2(999.4, 7956.3), "yaw": 4.32, "mirror": true}, # ~719 m G
	{"id": "s19", "mesh": "m06", "scale": 367.0, "wide": 1.56, "site": Vector2(906.9, 16340.7), "yaw": 5.08}, # ~711 m G
	{"id": "s20", "mesh": "m11", "scale": 641.0, "wide": 1.40, "site": Vector2(818.8, 29929.0), "yaw": 1.91, "mirror": true, "snow": 0.30}, # ~1705 m S+
	{"id": "s21", "mesh": "m05", "scale": 378.0, "wide": 1.49, "site": Vector2(2434.7, 18766.0), "yaw": 3.06, "mirror": true}, # ~680 m G
	{"id": "s22", "mesh": "m08", "scale": 747.0, "wide": 1.31, "site": Vector2(4203.6, 27862.2), "yaw": 4.99, "mirror": true, "snow": 0.16}, # ~1472 m S
	{"id": "s23", "mesh": "m05", "scale": 456.0, "wide": 1.45, "site": Vector2(5582.2, 15578.3), "yaw": 5.01, "mirror": true}, # ~821 m G
	{"id": "s24", "mesh": "m05", "scale": 404.0, "wide": 1.45, "site": Vector2(5585.1, 18557.4), "yaw": 5.05, "mirror": true}, # ~727 m G
	{"id": "s25", "mesh": "m06", "scale": 352.0, "wide": 1.46, "site": Vector2(5483.0, 7356.0), "yaw": 4.81, "mirror": true}, # ~681 m G
	{"id": "s26", "mesh": "m10", "scale": 650.0, "wide": 1.47, "site": Vector2(6842.6, 11050.5), "yaw": 6.27, "mirror": true}, # ~840 m G
	{"id": "s27", "mesh": "m10", "scale": 545.0, "wide": 1.47, "site": Vector2(8460.8, 14750.2), "yaw": 3.52}, # ~705 m G
	{"id": "s28", "mesh": "m12", "scale": 529.0, "wide": 1.50, "site": Vector2(8862.1, 8324.7), "yaw": 1.25}, # ~856 m G
	{"id": "s29", "mesh": "m11", "scale": 555.0, "wide": 1.36, "site": Vector2(9500.5, 28214.6), "yaw": 6.11, "mirror": true, "snow": 0.20}, # ~1477 m S
	{"id": "s30", "mesh": "m12", "scale": 456.0, "wide": 1.46, "site": Vector2(11001.2, 11475.5), "yaw": 4.89}, # ~737 m G
	{"id": "s31", "mesh": "m09", "scale": 640.0, "wide": 1.55, "site": Vector2(12304.7, 17318.1), "yaw": 5.99, "mirror": true}, # ~1120 m R
	{"id": "s32", "mesh": "m02", "scale": 607.0, "wide": 1.42, "site": Vector2(12219.9, 25470.8), "yaw": 2.84, "snow": 0.19}, # ~1543 m S
	{"id": "s33", "mesh": "m03", "scale": 538.0, "wide": 1.38, "site": Vector2(12765.2, 29986.4), "yaw": 4.38, "mirror": true, "snow": 0.18}, # ~1496 m S
	{"id": "s34", "mesh": "m05", "scale": 441.0, "wide": 1.47, "site": Vector2(13459.3, 12907.7), "yaw": 1.60, "mirror": true}, # ~794 m G
	{"id": "s35", "mesh": "m06", "scale": 420.0, "wide": 1.58, "site": Vector2(13308.9, 9341.9), "yaw": 2.89}, # ~814 m G
	{"id": "s36", "mesh": "m02", "scale": 516.0, "wide": 1.43, "site": Vector2(15431.2, 19137.2), "yaw": 1.83}, # ~1311 m R
	{"id": "s37", "mesh": "m06", "scale": 438.0, "wide": 1.59, "site": Vector2(15462.8, 16093.8), "yaw": 4.98}, # ~848 m G
	{"id": "s38", "mesh": "m03", "scale": 620.0, "wide": 1.36, "site": Vector2(16454.5, 30368.9), "yaw": 4.74, "mirror": true, "snow": 0.23}, # ~1725 m S+
	{"id": "s39", "mesh": "m08", "scale": 743.0, "wide": 1.33, "site": Vector2(16619.3, 26627.5), "yaw": 1.95, "mirror": true, "snow": 0.18}, # ~1464 m S
	{"id": "s40", "mesh": "m05", "scale": 435.0, "wide": 1.49, "site": Vector2(17248.4, 23366.3), "yaw": 1.29, "mirror": true}, # ~782 m G
	{"id": "s41", "mesh": "m05", "scale": 398.0, "wide": 1.50, "site": Vector2(17803.1, 18062.1), "yaw": 0.24, "mirror": true}, # ~716 m G
	{"id": "s42", "mesh": "m12", "scale": 472.0, "wide": 1.51, "site": Vector2(18864.3, 9679.2), "yaw": 4.69}, # ~765 m G
	{"id": "s43", "mesh": "m02", "scale": 484.0, "wide": 1.45, "site": Vector2(18931.7, 14705.3), "yaw": 1.51}, # ~1230 m R
	{"id": "s44", "mesh": "m12", "scale": 422.0, "wide": 1.56, "site": Vector2(19706.3, 20054.4), "yaw": 4.85}, # ~684 m G
	{"id": "s45", "mesh": "m02", "scale": 513.0, "wide": 1.49, "site": Vector2(22075.5, 27139.4), "yaw": 6.12, "mirror": true}, # ~1304 m R
	{"id": "s46", "mesh": "m02", "scale": 667.0, "wide": 1.37, "site": Vector2(25625.3, 30067.2), "yaw": 1.74, "snow": 0.25}, # ~1695 m S+
	{"id": "s47", "mesh": "m06", "scale": 353.0, "wide": 1.45, "site": Vector2(25705.0, 17984.7), "yaw": 4.36}, # ~683 m G
	{"id": "s48", "mesh": "m08", "scale": 721.0, "wide": 1.40, "site": Vector2(26108.4, 25379.7), "yaw": 1.66, "mirror": true, "snow": 0.18}, # ~1421 m S
	{"id": "s49", "mesh": "m04", "scale": 598.0, "wide": 1.52, "site": Vector2(27762.7, 20650.0), "yaw": 0.17, "mirror": true}, # ~1160 m R
	{"id": "s50", "mesh": "m02", "scale": 464.0, "wide": 1.46, "site": Vector2(29719.9, 24109.4), "yaw": 1.49}, # ~1179 m R
	{"id": "s51", "mesh": "m02", "scale": 679.0, "wide": 1.31, "site": Vector2(30006.3, 28645.3), "yaw": 1.29, "snow": 0.27}, # ~1726 m S+
	# the north (96)
	{"id": "n1", "mesh": "m06", "scale": 334.0, "wide": 1.48, "site": Vector2(-13431.5, -5549.9), "yaw": 3.48}, # ~647 m G
	{"id": "n2", "mesh": "m09", "scale": 537.0, "wide": 1.44, "site": Vector2(-12534.2, -19396.8), "yaw": 6.21}, # ~939 m R
	{"id": "n3", "mesh": "m02", "scale": 581.0, "wide": 1.31, "site": Vector2(-11725.2, -29342.2), "yaw": 4.37, "mirror": true, "snow": 0.27}, # ~1477 m S+
	{"id": "n4", "mesh": "m06", "scale": 300.0, "wide": 1.52, "site": Vector2(-11783.2, -12003.6), "yaw": 3.19}, # ~581 m G
	{"id": "n5", "mesh": "m07", "scale": 553.0, "wide": 1.58, "site": Vector2(-12396.7, -15865.4), "yaw": 3.16}, # ~998 m R
	{"id": "n6", "mesh": "m06", "scale": 314.0, "wide": 1.46, "site": Vector2(-10839.8, -9602.8), "yaw": 5.97, "mirror": true}, # ~607 m G
	{"id": "n7", "mesh": "m12", "scale": 376.0, "wide": 1.46, "site": Vector2(-9931.4, -5695.4), "yaw": 6.00, "mirror": true}, # ~609 m G
	{"id": "n8", "mesh": "m06", "scale": 321.0, "wide": 1.56, "site": Vector2(-9503.2, -11315.5), "yaw": 3.49}, # ~622 m G
	{"id": "n9", "mesh": "m03", "scale": 390.0, "wide": 1.33, "site": Vector2(-8635.3, -27428.4), "yaw": 4.54, "mirror": true, "snow": 0.18}, # ~1084 m S
	{"id": "n10", "mesh": "m03", "scale": 395.0, "wide": 1.37, "site": Vector2(-8510.6, -30659.5), "yaw": 3.22, "snow": 0.16}, # ~1097 m S
	{"id": "n11", "mesh": "m08", "scale": 572.0, "wide": 1.45, "site": Vector2(-8455.6, -20651.3), "yaw": 4.47, "snow": 0.20}, # ~1126 m S
	{"id": "n12", "mesh": "m10", "scale": 462.0, "wide": 1.54, "site": Vector2(-8517.3, -7528.9), "yaw": 2.98}, # ~597 m G
	{"id": "n13", "mesh": "m05", "scale": 320.0, "wide": 1.51, "site": Vector2(-7459.2, -14384.1), "yaw": 2.79}, # ~575 m G
	{"id": "n14", "mesh": "m02", "scale": 335.0, "wide": 1.50, "site": Vector2(-6569.0, -16820.3), "yaw": 0.17, "mirror": true}, # ~852 m R
	{"id": "n15", "mesh": "m08", "scale": 725.0, "wide": 1.32, "site": Vector2(-5739.1, -28275.1), "yaw": 4.50, "snow": 0.30}, # ~1428 m S+
	{"id": "n16", "mesh": "m10", "scale": 418.0, "wide": 1.56, "site": Vector2(-5752.4, -9731.3), "yaw": 2.86}, # ~540 m G
	{"id": "n17", "mesh": "m12", "scale": 326.0, "wide": 1.46, "site": Vector2(-5468.6, -20045.2), "yaw": 1.95, "mirror": true}, # ~528 m G
	{"id": "n18", "mesh": "m06", "scale": 300.0, "wide": 1.58, "site": Vector2(-4988.3, -6865.7), "yaw": 4.44, "mirror": true}, # ~581 m G
	{"id": "n19", "mesh": "m05", "scale": 346.0, "wide": 1.54, "site": Vector2(-5250.7, -12620.1), "yaw": 3.19}, # ~623 m G
	{"id": "n20", "mesh": "m10", "scale": 412.0, "wide": 1.56, "site": Vector2(-4382.9, -17425.7), "yaw": 2.79}, # ~533 m G
	{"id": "n21", "mesh": "m03", "scale": 381.0, "wide": 1.31, "site": Vector2(-3829.8, -30896.9), "yaw": 6.01, "snow": 0.20}, # ~1059 m S
	{"id": "n22", "mesh": "m03", "scale": 385.0, "wide": 1.35, "site": Vector2(-3620.7, -22170.5), "yaw": 6.17, "snow": 0.19}, # ~1070 m S
	{"id": "n23", "mesh": "m11", "scale": 420.0, "wide": 1.32, "site": Vector2(-3481.6, -25464.5), "yaw": 1.22, "snow": 0.17}, # ~1117 m S
	{"id": "n24", "mesh": "m06", "scale": 300.0, "wide": 1.56, "site": Vector2(-2597.3, -5579.2), "yaw": 4.85, "mirror": true}, # ~581 m G
	{"id": "n25", "mesh": "m12", "scale": 360.0, "wide": 1.49, "site": Vector2(-1877.6, -7552.2), "yaw": 3.35}, # ~583 m G
	{"id": "n26", "mesh": "m07", "scale": 554.0, "wide": 1.60, "site": Vector2(-3663.4, -14274.9), "yaw": 3.15}, # ~999 m R
	{"id": "n27", "mesh": "m12", "scale": 385.0, "wide": 1.47, "site": Vector2(-2348.3, -11082.4), "yaw": 1.96, "mirror": true}, # ~624 m G
	{"id": "n28", "mesh": "m04", "scale": 456.0, "wide": 1.55, "site": Vector2(-2064.2, -19389.8), "yaw": 3.03}, # ~884 m R
	{"id": "n29", "mesh": "m03", "scale": 364.0, "wide": 1.39, "site": Vector2(-1838.1, -28247.2), "yaw": 4.83, "snow": 0.19}, # ~1012 m S
	{"id": "n30", "mesh": "m08", "scale": 526.0, "wide": 1.32, "site": Vector2(-500.5, -22473.0), "yaw": 1.32, "snow": 0.20}, # ~1036 m S
	{"id": "n31", "mesh": "m03", "scale": 391.0, "wide": 1.45, "site": Vector2(125.6, -30879.6), "yaw": 4.60, "mirror": true, "snow": 0.17}, # ~1087 m S
	{"id": "n32", "mesh": "m06", "scale": 308.0, "wide": 1.45, "site": Vector2(499.5, -6604.9), "yaw": 4.86, "mirror": true}, # ~597 m G
	{"id": "n33", "mesh": "m06", "scale": 333.0, "wide": 1.52, "site": Vector2(1353.8, -12444.3), "yaw": 4.81}, # ~645 m G
	{"id": "n34", "mesh": "m07", "scale": 545.0, "wide": 1.45, "site": Vector2(-44.2, -15871.8), "yaw": 3.16}, # ~983 m R
	{"id": "n35", "mesh": "m09", "scale": 786.0, "wide": 1.33, "site": Vector2(1435.5, -27938.6), "yaw": 6.04, "snow": 0.26}, # ~1375 m S+
	{"id": "n36", "mesh": "m04", "scale": 440.0, "wide": 1.45, "site": Vector2(2215.1, -20786.7), "yaw": 0.34}, # ~852 m R
	{"id": "n37", "mesh": "m12", "scale": 316.0, "wide": 1.59, "site": Vector2(3076.3, -11656.0), "yaw": 1.56, "mirror": true}, # ~511 m G
	{"id": "n38", "mesh": "m12", "scale": 317.0, "wide": 1.60, "site": Vector2(4203.7, -18079.7), "yaw": 3.50}, # ~512 m G
	{"id": "n39", "mesh": "m06", "scale": 300.0, "wide": 1.59, "site": Vector2(3792.9, -8060.1), "yaw": 3.03}, # ~581 m G
	{"id": "n40", "mesh": "m06", "scale": 319.0, "wide": 1.47, "site": Vector2(4391.4, -13701.3), "yaw": 5.06}, # ~617 m G
	{"id": "n41", "mesh": "m08", "scale": 578.0, "wide": 1.32, "site": Vector2(5208.0, -21221.9), "yaw": 4.80, "snow": 0.18}, # ~1138 m S
	{"id": "n42", "mesh": "m08", "scale": 555.0, "wide": 1.35, "site": Vector2(5301.2, -24795.5), "yaw": 4.67, "snow": 0.19}, # ~1093 m S
	{"id": "n43", "mesh": "m03", "scale": 372.0, "wide": 1.31, "site": Vector2(5556.7, -30992.2), "yaw": 0.23, "snow": 0.18}, # ~1035 m S
	{"id": "n44", "mesh": "m07", "scale": 489.0, "wide": 1.49, "site": Vector2(4420.3, -16586.3), "yaw": 2.99}, # ~881 m R
	{"id": "n45", "mesh": "m10", "scale": 450.0, "wide": 1.48, "site": Vector2(5640.4, -10062.5), "yaw": 6.01, "mirror": true}, # ~582 m G
	{"id": "n46", "mesh": "m02", "scale": 404.0, "wide": 1.32, "site": Vector2(5951.2, -27884.0), "yaw": 5.11, "mirror": true, "snow": 0.18}, # ~1025 m S
	{"id": "n47", "mesh": "m05", "scale": 300.0, "wide": 1.49, "site": Vector2(9545.1, -20243.0), "yaw": 0.21}, # ~540 m G
	{"id": "n48", "mesh": "m08", "scale": 567.0, "wide": 1.43, "site": Vector2(9615.4, -29908.0), "yaw": 5.05, "snow": 0.21}, # ~1117 m S
	{"id": "n49", "mesh": "m05", "scale": 300.0, "wide": 1.57, "site": Vector2(10013.7, -16600.1), "yaw": 0.13}, # ~540 m G
	{"id": "n50", "mesh": "m03", "scale": 407.0, "wide": 1.35, "site": Vector2(9835.5, -22159.1), "yaw": 3.23, "snow": 0.18}, # ~1131 m S
	{"id": "n51", "mesh": "m05", "scale": 300.0, "wide": 1.59, "site": Vector2(9686.6, -10519.7), "yaw": 3.28}, # ~540 m G
	{"id": "n52", "mesh": "m02", "scale": 426.0, "wide": 1.31, "site": Vector2(10760.9, -26421.0), "yaw": 3.44, "snow": 0.18}, # ~1082 m S
	{"id": "n53", "mesh": "m04", "scale": 451.0, "wide": 1.46, "site": Vector2(10932.3, -14010.5), "yaw": 6.21}, # ~875 m R
	{"id": "n54", "mesh": "m06", "scale": 300.0, "wide": 1.58, "site": Vector2(11375.7, -8205.9), "yaw": 4.87}, # ~581 m G
	{"id": "n55", "mesh": "m07", "scale": 480.0, "wide": 1.56, "site": Vector2(10086.2, -18492.6), "yaw": 3.09}, # ~866 m R
	{"id": "n56", "mesh": "m02", "scale": 402.0, "wide": 1.39, "site": Vector2(12470.6, -31025.3), "yaw": 2.94, "snow": 0.19}, # ~1021 m S
	{"id": "n57", "mesh": "m12", "scale": 314.0, "wide": 1.47, "site": Vector2(12789.3, -5753.4), "yaw": 3.39}, # ~508 m G
	{"id": "n58", "mesh": "m03", "scale": 371.0, "wide": 1.39, "site": Vector2(12468.2, -23517.0), "yaw": 4.79, "mirror": true, "snow": 0.19}, # ~1032 m S
	{"id": "n59", "mesh": "m06", "scale": 300.0, "wide": 1.59, "site": Vector2(13293.3, -12884.7), "yaw": 0.07, "mirror": true}, # ~581 m G
	{"id": "n60", "mesh": "m05", "scale": 300.0, "wide": 1.52, "site": Vector2(13976.8, -15424.3), "yaw": 0.12}, # ~540 m G
	{"id": "n61", "mesh": "m08", "scale": 725.0, "wide": 1.35, "site": Vector2(14304.5, -28234.3), "yaw": 4.88, "snow": 0.25}, # ~1429 m S+
	{"id": "n62", "mesh": "m03", "scale": 371.0, "wide": 1.37, "site": Vector2(14728.8, -25052.4), "yaw": 4.47, "mirror": true, "snow": 0.17}, # ~1030 m S
	{"id": "n63", "mesh": "m09", "scale": 588.0, "wide": 1.33, "site": Vector2(14621.5, -21292.1), "yaw": 0.21, "snow": 0.16}, # ~1028 m S
	{"id": "n64", "mesh": "m12", "scale": 389.0, "wide": 1.54, "site": Vector2(15766.6, -6707.0), "yaw": 6.11, "mirror": true}, # ~630 m G
	{"id": "n65", "mesh": "m09", "scale": 539.0, "wide": 1.45, "site": Vector2(16007.0, -17132.0), "yaw": 3.02}, # ~943 m R
	{"id": "n66", "mesh": "m06", "scale": 316.0, "wide": 1.50, "site": Vector2(16711.4, -10723.4), "yaw": 4.80, "mirror": true}, # ~612 m G
	{"id": "n67", "mesh": "m04", "scale": 496.0, "wide": 1.46, "site": Vector2(16927.4, -13880.8), "yaw": 6.12}, # ~961 m R
	{"id": "n68", "mesh": "m03", "scale": 365.0, "wide": 1.39, "site": Vector2(17598.4, -28020.7), "yaw": 4.80, "mirror": true, "snow": 0.20}, # ~1014 m S
	{"id": "n69", "mesh": "m03", "scale": 391.0, "wide": 1.45, "site": Vector2(18532.7, -24354.0), "yaw": 0.12, "snow": 0.20}, # ~1088 m S
	{"id": "n70", "mesh": "m09", "scale": 604.0, "wide": 1.30, "site": Vector2(18943.1, -20461.2), "yaw": 2.78, "snow": 0.16}, # ~1056 m S
	{"id": "n71", "mesh": "m05", "scale": 300.0, "wide": 1.49, "site": Vector2(18323.8, -6784.7), "yaw": 2.98}, # ~540 m G
	{"id": "n72", "mesh": "m08", "scale": 515.0, "wide": 1.39, "site": Vector2(18801.4, -30467.7), "yaw": 1.56, "snow": 0.19}, # ~1015 m S
	{"id": "n73", "mesh": "m05", "scale": 347.0, "wide": 1.49, "site": Vector2(19003.4, -10638.1), "yaw": 4.70}, # ~625 m G
	{"id": "n74", "mesh": "m10", "scale": 483.0, "wide": 1.54, "site": Vector2(19228.3, -17384.7), "yaw": 3.36}, # ~624 m G
	{"id": "n75", "mesh": "m06", "scale": 300.0, "wide": 1.52, "site": Vector2(19740.2, -9262.0), "yaw": 6.26, "mirror": true}, # ~581 m G
	{"id": "n76", "mesh": "m04", "scale": 475.0, "wide": 1.47, "site": Vector2(20365.5, -13923.8), "yaw": 2.76}, # ~922 m R
	{"id": "n77", "mesh": "m05", "scale": 300.0, "wide": 1.49, "site": Vector2(21073.6, -11076.8), "yaw": 5.00}, # ~540 m G
	{"id": "n78", "mesh": "m12", "scale": 309.0, "wide": 1.59, "site": Vector2(21085.2, -7048.0), "yaw": 2.97}, # ~500 m G
	{"id": "n79", "mesh": "m11", "scale": 546.0, "wide": 1.38, "site": Vector2(21440.0, -28821.3), "yaw": 2.90, "snow": 0.23}, # ~1452 m S+
	{"id": "n80", "mesh": "m10", "scale": 405.0, "wide": 1.49, "site": Vector2(21338.2, -19973.9), "yaw": 6.28, "mirror": true}, # ~524 m G
	{"id": "n81", "mesh": "m11", "scale": 396.0, "wide": 1.35, "site": Vector2(21713.8, -25949.0), "yaw": 1.21, "snow": 0.19}, # ~1053 m S
	{"id": "n82", "mesh": "m02", "scale": 404.0, "wide": 1.36, "site": Vector2(22625.2, -22744.2), "yaw": 6.19, "mirror": true, "snow": 0.19}, # ~1025 m S
	{"id": "n83", "mesh": "m05", "scale": 329.0, "wide": 1.47, "site": Vector2(22403.9, -9591.0), "yaw": 3.51}, # ~592 m G
	{"id": "n84", "mesh": "m04", "scale": 446.0, "wide": 1.47, "site": Vector2(23426.3, -16752.2), "yaw": 0.36}, # ~865 m R
	{"id": "n85", "mesh": "m10", "scale": 486.0, "wide": 1.47, "site": Vector2(23329.4, -7480.9), "yaw": 2.93}, # ~628 m G
	{"id": "n86", "mesh": "m11", "scale": 420.0, "wide": 1.44, "site": Vector2(23876.5, -30792.9), "yaw": 2.79, "snow": 0.16}, # ~1116 m S
	{"id": "n87", "mesh": "m12", "scale": 300.0, "wide": 1.56, "site": Vector2(24278.3, -14457.2), "yaw": 0.18, "mirror": true}, # ~486 m G
	{"id": "n88", "mesh": "m11", "scale": 411.0, "wide": 1.42, "site": Vector2(26059.1, -22728.6), "yaw": 0.11, "snow": 0.17}, # ~1093 m S
	{"id": "n89", "mesh": "m07", "scale": 561.0, "wide": 1.45, "site": Vector2(24677.4, -19301.4), "yaw": 3.26}, # ~1011 m R
	{"id": "n90", "mesh": "m08", "scale": 721.0, "wide": 1.33, "site": Vector2(26710.4, -26892.1), "yaw": 4.42, "snow": 0.24}, # ~1421 m S+
	{"id": "n91", "mesh": "m08", "scale": 539.0, "wide": 1.33, "site": Vector2(27359.7, -31032.9), "yaw": 1.70, "snow": 0.18}, # ~1061 m S
	{"id": "n92", "mesh": "m11", "scale": 407.0, "wide": 1.31, "site": Vector2(28717.7, -24522.1), "yaw": 3.07, "snow": 0.19}, # ~1082 m S
	{"id": "n93", "mesh": "m03", "scale": 379.0, "wide": 1.43, "site": Vector2(28911.0, -21673.2), "yaw": 4.38, "snow": 0.17}, # ~1055 m S
	{"id": "n94", "mesh": "m05", "scale": 335.0, "wide": 1.47, "site": Vector2(29636.8, -19783.8), "yaw": 1.33}, # ~603 m G
	{"id": "n95", "mesh": "m03", "scale": 511.0, "wide": 1.37, "site": Vector2(30716.2, -28983.5), "yaw": 0.27, "snow": 0.28}, # ~1420 m S+
	{"id": "n96", "mesh": "m11", "scale": 389.0, "wide": 1.33, "site": Vector2(30895.5, -23705.0), "yaw": 0.15, "snow": 0.19}, # ~1035 m S
	# the east ridge (15)
	{"id": "e1", "mesh": "m12", "scale": 333.0, "wide": 1.47, "site": Vector2(25406.6, 4461.4), "yaw": 0.40, "mirror": true}, # ~539 m G
	{"id": "e2", "mesh": "m12", "scale": 355.0, "wide": 1.49, "site": Vector2(25491.7, -4148.3), "yaw": 4.61, "mirror": true}, # ~575 m G
	{"id": "e3", "mesh": "m07", "scale": 531.0, "wide": 1.45, "site": Vector2(25668.7, -11692.5), "yaw": 1.45}, # ~957 m R
	{"id": "e4", "mesh": "m12", "scale": 520.0, "wide": 1.47, "site": Vector2(24931.0, 14966.4), "yaw": 3.00, "mirror": true}, # ~841 m G
	{"id": "e5", "mesh": "m03", "scale": 438.0, "wide": 1.58, "site": Vector2(25970.2, 8069.4), "yaw": 3.32}, # ~1219 m R
	{"id": "e6", "mesh": "m05", "scale": 307.0, "wide": 1.52, "site": Vector2(25853.3, -15741.2), "yaw": 2.90}, # ~553 m G
	{"id": "e7", "mesh": "m08", "scale": 453.0, "wide": 1.56, "site": Vector2(26680.8, -6902.5), "yaw": 0.27}, # ~892 m R
	{"id": "e8", "mesh": "m06", "scale": 300.0, "wide": 1.51, "site": Vector2(28319.3, -11620.9), "yaw": 2.95, "mirror": true}, # ~581 m G
	{"id": "e9", "mesh": "m11", "scale": 597.0, "wide": 1.43, "site": Vector2(28714.3, 10680.1), "yaw": 4.52, "snow": 0.19}, # ~1587 m S
	{"id": "e10", "mesh": "m03", "scale": 562.0, "wide": 1.39, "site": Vector2(28803.3, 5613.9), "yaw": 4.56, "snow": 0.30}, # ~1563 m S+
	{"id": "e11", "mesh": "m09", "scale": 632.0, "wide": 1.44, "site": Vector2(29263.2, -15952.8), "yaw": 5.03, "snow": 0.19}, # ~1105 m S
	{"id": "e12", "mesh": "m08", "scale": 548.0, "wide": 1.45, "site": Vector2(29562.1, -5028.8), "yaw": 0.03, "snow": 0.16}, # ~1080 m S
	{"id": "e13", "mesh": "m02", "scale": 546.0, "wide": 1.39, "site": Vector2(29727.2, -8550.1), "yaw": 3.32, "mirror": true, "snow": 0.26}, # ~1387 m S+
	{"id": "e14", "mesh": "m02", "scale": 704.0, "wide": 1.37, "site": Vector2(30134.9, 14875.7), "yaw": 0.11, "mirror": true, "snow": 0.25}, # ~1788 m S+
	{"id": "e15", "mesh": "m02", "scale": 407.0, "wide": 1.32, "site": Vector2(30785.9, -11915.9), "yaw": 1.24, "snow": 0.16}, # ~1034 m S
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
