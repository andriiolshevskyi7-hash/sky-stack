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
	# the south (88)
	{"id": "s1", "mesh": "m09", "scale": 950.0, "wide": 1.35, "site": Vector2(-15337.1, 28569.3), "yaw": 3.18, "mirror": true, "snow": 0.27}, # ~1661 m S+
	{"id": "s2", "mesh": "m11", "scale": 616.0, "wide": 1.37, "site": Vector2(-12252.0, 24846.2), "yaw": 3.02, "mirror": true, "snow": 0.23}, # ~1639 m S+
	{"id": "s3", "mesh": "m11", "scale": 547.0, "wide": 1.38, "site": Vector2(-11929.8, 30320.2), "yaw": 0.25, "mirror": true, "snow": 0.18}, # ~1455 m S
	{"id": "s4", "mesh": "m06", "scale": 400.0, "wide": 1.51, "site": Vector2(-11858.5, 7758.8), "yaw": 4.91, "mirror": true}, # ~774 m G
	{"id": "s5", "mesh": "m06", "scale": 381.0, "wide": 1.52, "site": Vector2(-12143.8, 21976.0), "yaw": 3.15}, # ~737 m G
	{"id": "s6", "mesh": "m04", "scale": 595.0, "wide": 1.51, "site": Vector2(-11422.6, 15923.9), "yaw": 2.80, "mirror": true}, # ~1154 m R
	{"id": "s7", "mesh": "m03", "scale": 589.0, "wide": 1.37, "site": Vector2(-11441.7, 27369.0), "yaw": 4.52, "snow": 0.28}, # ~1638 m S+
	{"id": "s8", "mesh": "m09", "scale": 878.0, "wide": 1.32, "site": Vector2(-11927.0, 12293.4), "yaw": 3.26, "mirror": true, "snow": 0.18}, # ~1536 m S
	{"id": "s9", "mesh": "m03", "scale": 535.0, "wide": 1.38, "site": Vector2(-9873.4, 24510.5), "yaw": 0.03, "mirror": true, "snow": 0.18}, # ~1487 m S
	{"id": "s10", "mesh": "m09", "scale": 950.0, "wide": 1.40, "site": Vector2(-10168.4, 18711.4), "yaw": 3.00, "mirror": true, "snow": 0.28}, # ~1661 m S+
	{"id": "s11", "mesh": "m06", "scale": 469.0, "wide": 1.59, "site": Vector2(-8962.2, 16113.4), "yaw": 4.42}, # ~908 m G
	{"id": "s12", "mesh": "m03", "scale": 646.0, "wide": 1.32, "site": Vector2(-8705.9, 30197.3), "yaw": 3.41, "mirror": true, "snow": 0.26}, # ~1796 m S+
	{"id": "s13", "mesh": "m10", "scale": 661.0, "wide": 1.58, "site": Vector2(-8942.4, 9480.9), "yaw": 3.04}, # ~854 m G
	{"id": "s14", "mesh": "m03", "scale": 572.0, "wide": 1.43, "site": Vector2(-7257.7, 23784.5), "yaw": 4.64, "mirror": true, "snow": 0.21}, # ~1591 m S
	{"id": "s15", "mesh": "m06", "scale": 388.0, "wide": 1.46, "site": Vector2(-6707.5, 26549.3), "yaw": 4.45, "mirror": true}, # ~751 m G
	{"id": "s16", "mesh": "m08", "scale": 757.0, "wide": 1.44, "site": Vector2(-6224.6, 12859.8), "yaw": 4.94, "mirror": true, "snow": 0.20}, # ~1492 m S
	{"id": "s17", "mesh": "m02", "scale": 500.0, "wide": 1.59, "site": Vector2(-6065.0, 16598.6), "yaw": 4.57}, # ~1271 m R
	{"id": "s18", "mesh": "m11", "scale": 614.0, "wide": 1.36, "site": Vector2(-5927.2, 20699.1), "yaw": 3.10, "mirror": true, "snow": 0.26}, # ~1634 m S+
	{"id": "s19", "mesh": "m04", "scale": 700.0, "wide": 1.59, "site": Vector2(-4211.7, 8325.5), "yaw": 6.17, "mirror": true}, # ~1357 m R
	{"id": "s20", "mesh": "m06", "scale": 407.0, "wide": 1.60, "site": Vector2(-3528.5, 29851.1), "yaw": 4.33, "mirror": true}, # ~789 m G
	{"id": "s21", "mesh": "m03", "scale": 587.0, "wide": 1.36, "site": Vector2(-3690.3, 24542.9), "yaw": 5.98, "mirror": true, "snow": 0.29}, # ~1632 m S+
	{"id": "s22", "mesh": "m05", "scale": 418.0, "wide": 1.15, "site": Vector2(-3726.9, 27398.4), "yaw": 6.18, "mirror": true}, # ~752 m G
	{"id": "s23", "mesh": "m03", "scale": 523.0, "wide": 1.20, "site": Vector2(-3142.2, 21944.6), "yaw": 0.29, "mirror": true, "snow": 0.29}, # ~1454 m S+
	{"id": "s24", "mesh": "m02", "scale": 566.0, "wide": 1.35, "site": Vector2(-2749.1, 14058.6), "yaw": 4.33, "snow": 0.16}, # ~1438 m S
	{"id": "s25", "mesh": "m02", "scale": 319.0, "wide": 1.00, "site": Vector2(-524.4, 27259.6), "yaw": 3.03, "snow": 0.18}, # ~809 m S
	{"id": "s26", "mesh": "m09", "scale": 808.0, "wide": 1.00, "site": Vector2(216.7, 24726.5), "yaw": 6.21, "mirror": true, "snow": 0.28}, # ~1412 m S+
	{"id": "s27", "mesh": "m12", "scale": 457.0, "wide": 1.20, "site": Vector2(-579.6, 30773.5), "yaw": 1.23}, # ~740 m G
	{"id": "s28", "mesh": "m10", "scale": 618.0, "wide": 1.53, "site": Vector2(-529.2, 7727.7), "yaw": 6.03, "mirror": true}, # ~799 m G
	{"id": "s29", "mesh": "m03", "scale": 612.0, "wide": 1.34, "site": Vector2(-144.2, 18711.3), "yaw": 0.31, "mirror": true, "snow": 0.27}, # ~1702 m S+
	{"id": "s30", "mesh": "m05", "scale": 412.0, "wide": 1.56, "site": Vector2(-102.9, 13657.4), "yaw": 1.54, "mirror": true}, # ~741 m G
	{"id": "s31", "mesh": "m02", "scale": 505.0, "wide": 1.00, "site": Vector2(1652.8, 15423.9), "yaw": 4.95, "snow": 0.18}, # ~1283 m S
	{"id": "s32", "mesh": "m11", "scale": 626.0, "wide": 1.35, "site": Vector2(1745.6, 20573.3), "yaw": 0.21, "mirror": true, "snow": 0.24}, # ~1665 m S+
	{"id": "s33", "mesh": "m05", "scale": 377.0, "wide": 1.57, "site": Vector2(2291.4, 30104.3), "yaw": 4.70, "mirror": true}, # ~678 m G
	{"id": "s34", "mesh": "m07", "scale": 561.0, "wide": 1.00, "site": Vector2(1081.5, 8465.0), "yaw": 5.94, "mirror": true}, # ~1011 m R
	{"id": "s35", "mesh": "m09", "scale": 950.0, "wide": 1.30, "site": Vector2(3473.9, 23833.8), "yaw": 5.96, "mirror": true, "snow": 0.23}, # ~1661 m S+
	{"id": "s36", "mesh": "m08", "scale": 744.0, "wide": 1.42, "site": Vector2(3023.4, 18298.2), "yaw": 1.78, "mirror": true, "snow": 0.21}, # ~1467 m S
	{"id": "s37", "mesh": "m11", "scale": 627.0, "wide": 1.38, "site": Vector2(3760.0, 27585.7), "yaw": 3.10, "mirror": true, "snow": 0.25}, # ~1668 m S+
	{"id": "s38", "mesh": "m08", "scale": 783.0, "wide": 1.15, "site": Vector2(5013.4, 30097.3), "yaw": 1.62, "mirror": true, "snow": 0.19}, # ~1543 m S
	{"id": "s39", "mesh": "m02", "scale": 498.0, "wide": 1.00, "site": Vector2(5463.3, 19714.2), "yaw": 4.80, "snow": 0.17}, # ~1264 m S
	{"id": "s40", "mesh": "m08", "scale": 618.0, "wide": 1.10, "site": Vector2(5991.3, 26332.1), "yaw": 4.92, "mirror": true, "snow": 0.24}, # ~1218 m S+
	{"id": "s41", "mesh": "m03", "scale": 631.0, "wide": 1.32, "site": Vector2(6076.4, 16491.0), "yaw": 6.15, "mirror": true, "snow": 0.26}, # ~1755 m S+
	{"id": "s42", "mesh": "m07", "scale": 712.0, "wide": 1.46, "site": Vector2(5230.3, 10806.4), "yaw": 6.16, "mirror": true}, # ~1284 m R
	{"id": "s43", "mesh": "m02", "scale": 586.0, "wide": 1.36, "site": Vector2(7911.5, 25122.9), "yaw": 0.26, "mirror": true, "snow": 0.16}, # ~1488 m S
	{"id": "s44", "mesh": "m10", "scale": 452.0, "wide": 1.20, "site": Vector2(7871.9, 20490.8), "yaw": 6.03, "mirror": true}, # ~583 m G
	{"id": "s45", "mesh": "m06", "scale": 368.0, "wide": 1.15, "site": Vector2(8537.8, 31425.7), "yaw": 5.05}, # ~712 m G
	{"id": "s46", "mesh": "m03", "scale": 351.0, "wide": 1.00, "site": Vector2(9041.9, 29261.1), "yaw": 5.92, "mirror": true, "snow": 0.28}, # ~975 m S+
	{"id": "s47", "mesh": "m09", "scale": 911.0, "wide": 1.40, "site": Vector2(9476.8, 16755.9), "yaw": 3.34, "mirror": true, "snow": 0.16}, # ~1592 m S
	{"id": "s48", "mesh": "m11", "scale": 541.0, "wide": 1.36, "site": Vector2(11006.1, 28915.3), "yaw": 3.50, "mirror": true, "snow": 0.18}, # ~1440 m S
	{"id": "s49", "mesh": "m02", "scale": 573.0, "wide": 1.00, "site": Vector2(11348.9, 21365.9), "yaw": 1.63, "snow": 0.26}, # ~1455 m S+
	{"id": "s50", "mesh": "m07", "scale": 665.0, "wide": 1.54, "site": Vector2(10023.2, 11556.5), "yaw": 0.10, "mirror": true}, # ~1199 m R
	{"id": "s51", "mesh": "m08", "scale": 806.0, "wide": 1.38, "site": Vector2(12206.2, 25289.8), "yaw": 1.26, "mirror": true, "snow": 0.18}, # ~1587 m S
	{"id": "s52", "mesh": "m03", "scale": 595.0, "wide": 1.39, "site": Vector2(13504.3, 29686.4), "yaw": 0.17, "mirror": true, "snow": 0.29}, # ~1653 m S+
	{"id": "s53", "mesh": "m02", "scale": 688.0, "wide": 1.38, "site": Vector2(15267.0, 19057.7), "yaw": 1.69, "snow": 0.25}, # ~1749 m S+
	{"id": "s54", "mesh": "m09", "scale": 950.0, "wide": 1.34, "site": Vector2(15933.3, 14875.7), "yaw": 6.05, "mirror": true, "snow": 0.24}, # ~1661 m S+
	{"id": "s55", "mesh": "m02", "scale": 648.0, "wide": 1.40, "site": Vector2(15275.2, 24981.2), "yaw": 1.19, "snow": 0.24}, # ~1648 m S+
	{"id": "s56", "mesh": "m05", "scale": 413.0, "wide": 1.59, "site": Vector2(15613.0, 7384.3), "yaw": 1.58, "mirror": true}, # ~744 m G
	{"id": "s57", "mesh": "m04", "scale": 695.0, "wide": 1.50, "site": Vector2(15846.6, 10664.8), "yaw": 0.31, "mirror": true}, # ~1347 m R
	{"id": "s58", "mesh": "m09", "scale": 665.0, "wide": 1.10, "site": Vector2(17167.1, 27871.2), "yaw": 3.50, "mirror": true, "snow": 0.22}, # ~1163 m S+
	{"id": "s59", "mesh": "m08", "scale": 885.0, "wide": 1.36, "site": Vector2(18051.6, 17613.2), "yaw": 4.81, "mirror": true, "snow": 0.27}, # ~1744 m S+
	{"id": "s60", "mesh": "m10", "scale": 605.0, "wide": 1.48, "site": Vector2(18082.5, 7823.1), "yaw": 6.04, "mirror": true}, # ~782 m G
	{"id": "s61", "mesh": "m12", "scale": 454.0, "wide": 1.46, "site": Vector2(18794.8, 21149.3), "yaw": 4.77}, # ~734 m G
	{"id": "s62", "mesh": "m04", "scale": 650.0, "wide": 1.54, "site": Vector2(18483.0, 24132.6), "yaw": 0.03, "mirror": true}, # ~1261 m R
	{"id": "s63", "mesh": "m02", "scale": 315.0, "wide": 1.00, "site": Vector2(18820.5, 30501.2), "yaw": 3.21, "snow": 0.16}, # ~799 m S
	{"id": "s64", "mesh": "m02", "scale": 606.0, "wide": 1.33, "site": Vector2(19335.9, 12869.8), "yaw": 4.65, "snow": 0.18}, # ~1540 m S
	{"id": "s65", "mesh": "m06", "scale": 429.0, "wide": 1.57, "site": Vector2(19739.5, 10733.7), "yaw": 3.14}, # ~831 m G
	{"id": "s66", "mesh": "m09", "scale": 464.0, "wide": 1.00, "site": Vector2(20015.6, 26503.4), "yaw": 3.31, "mirror": true, "snow": 0.16}, # ~812 m S
	{"id": "s67", "mesh": "m08", "scale": 489.0, "wide": 1.00, "site": Vector2(21260.4, 17111.6), "yaw": 4.68, "mirror": true, "snow": 0.25}, # ~964 m S+
	{"id": "s68", "mesh": "m05", "scale": 381.0, "wide": 1.49, "site": Vector2(20982.6, 21961.2), "yaw": 1.33, "mirror": true}, # ~687 m G
	{"id": "s69", "mesh": "m12", "scale": 466.0, "wide": 1.51, "site": Vector2(21202.7, 23888.3), "yaw": 1.49}, # ~754 m G
	{"id": "s70", "mesh": "m12", "scale": 447.0, "wide": 1.52, "site": Vector2(22217.3, 25538.2), "yaw": 4.82}, # ~724 m G
	{"id": "s71", "mesh": "m07", "scale": 379.0, "wide": 1.00, "site": Vector2(21444.0, 14219.6), "yaw": 6.19, "mirror": true}, # ~683 m R
	{"id": "s72", "mesh": "m03", "scale": 592.0, "wide": 1.36, "site": Vector2(23885.0, 29969.2), "yaw": 3.19, "mirror": true, "snow": 0.27}, # ~1647 m S+
	{"id": "s73", "mesh": "m10", "scale": 581.0, "wide": 1.48, "site": Vector2(23496.7, 21163.0), "yaw": 2.78}, # ~751 m G
	{"id": "s74", "mesh": "m05", "scale": 425.0, "wide": 1.59, "site": Vector2(24245.2, 26143.5), "yaw": 2.81, "mirror": true}, # ~765 m G
	{"id": "s75", "mesh": "m07", "scale": 655.0, "wide": 1.50, "site": Vector2(22401.4, 11361.2), "yaw": 5.94, "mirror": true}, # ~1182 m R
	{"id": "s76", "mesh": "m02", "scale": 551.0, "wide": 1.00, "site": Vector2(25164.7, 18231.2), "yaw": 1.65, "snow": 0.23}, # ~1400 m S+
	{"id": "s77", "mesh": "m10", "scale": 674.0, "wide": 1.53, "site": Vector2(24713.0, 7246.8), "yaw": 3.38}, # ~871 m G
	{"id": "s78", "mesh": "m05", "scale": 440.0, "wide": 1.45, "site": Vector2(26207.8, 16274.8), "yaw": 3.31, "mirror": true}, # ~791 m G
	{"id": "s79", "mesh": "m08", "scale": 729.0, "wide": 1.38, "site": Vector2(26643.0, 19839.3), "yaw": 4.61, "mirror": true, "snow": 0.16}, # ~1436 m S
	{"id": "s80", "mesh": "m06", "scale": 354.0, "wide": 1.57, "site": Vector2(26897.4, 17854.3), "yaw": 3.26}, # ~686 m G
	{"id": "s81", "mesh": "m09", "scale": 950.0, "wide": 1.33, "site": Vector2(28126.9, 28689.6), "yaw": 5.91, "mirror": true, "snow": 0.27}, # ~1661 m S+
	{"id": "s82", "mesh": "m05", "scale": 440.0, "wide": 1.52, "site": Vector2(27829.8, 12663.5), "yaw": 4.39, "mirror": true}, # ~792 m G
	{"id": "s83", "mesh": "m03", "scale": 509.0, "wide": 1.31, "site": Vector2(28385.2, 21859.8), "yaw": 4.67, "mirror": true, "snow": 0.20}, # ~1416 m S
	{"id": "s84", "mesh": "m03", "scale": 415.0, "wide": 1.56, "site": Vector2(28668.0, 24162.1), "yaw": 0.26, "mirror": true}, # ~1154 m R
	{"id": "s85", "mesh": "m03", "scale": 535.0, "wide": 1.35, "site": Vector2(30293.8, 17757.3), "yaw": 3.27, "mirror": true, "snow": 0.17}, # ~1488 m S
	{"id": "s86", "mesh": "m11", "scale": 538.0, "wide": 1.44, "site": Vector2(30618.2, 27453.3), "yaw": 6.12, "mirror": true, "snow": 0.16}, # ~1431 m S
	{"id": "s87", "mesh": "m03", "scale": 541.0, "wide": 1.33, "site": Vector2(30844.1, 22666.8), "yaw": 2.79, "mirror": true, "snow": 0.19}, # ~1503 m S
	{"id": "s88", "mesh": "m06", "scale": 417.0, "wide": 1.47, "site": Vector2(30912.5, 30936.7), "yaw": 4.59}, # ~807 m G
	# the north (136)
	{"id": "n1", "mesh": "m12", "scale": 346.0, "wide": 1.54, "site": Vector2(-12860.3, -28147.4), "yaw": 6.03, "mirror": true}, # ~560 m G
	{"id": "n2", "mesh": "m08", "scale": 492.0, "wide": 1.51, "site": Vector2(-12924.3, -30944.3), "yaw": 1.79}, # ~969 m R
	{"id": "n3", "mesh": "m06", "scale": 303.0, "wide": 1.59, "site": Vector2(-13207.5, -5974.0), "yaw": 2.76}, # ~587 m G
	{"id": "n4", "mesh": "m11", "scale": 404.0, "wide": 1.39, "site": Vector2(-12596.1, -15188.0), "yaw": 3.50, "snow": 0.17}, # ~1075 m S
	{"id": "n5", "mesh": "m09", "scale": 437.0, "wide": 1.00, "site": Vector2(-12187.6, -26978.5), "yaw": 0.40, "snow": 0.27}, # ~763 m S+
	{"id": "n6", "mesh": "m04", "scale": 524.0, "wide": 1.50, "site": Vector2(-11945.0, -9630.2), "yaw": 3.21}, # ~1015 m R
	{"id": "n7", "mesh": "m04", "scale": 459.0, "wide": 1.15, "site": Vector2(-11854.4, -21436.6), "yaw": 3.54}, # ~891 m R
	{"id": "n8", "mesh": "m12", "scale": 364.0, "wide": 1.48, "site": Vector2(-11082.9, -5546.4), "yaw": 2.77}, # ~590 m G
	{"id": "n9", "mesh": "m10", "scale": 383.0, "wide": 1.57, "site": Vector2(-11037.0, -11642.1), "yaw": 3.50}, # ~495 m G
	{"id": "n10", "mesh": "m04", "scale": 527.0, "wide": 1.49, "site": Vector2(-10584.4, -19068.1), "yaw": 0.02}, # ~1021 m R
	{"id": "n11", "mesh": "m03", "scale": 381.0, "wide": 1.36, "site": Vector2(-10339.6, -15273.2), "yaw": 0.29, "snow": 0.18}, # ~1059 m S
	{"id": "n12", "mesh": "m11", "scale": 391.0, "wide": 1.35, "site": Vector2(-10057.7, -31156.7), "yaw": 6.14, "snow": 0.20}, # ~1041 m S
	{"id": "n13", "mesh": "m06", "scale": 300.0, "wide": 1.60, "site": Vector2(-10063.0, -8200.2), "yaw": 4.49}, # ~581 m G
	{"id": "n14", "mesh": "m12", "scale": 360.0, "wide": 1.51, "site": Vector2(-9348.5, -28723.9), "yaw": 4.85, "mirror": true}, # ~582 m G
	{"id": "n15", "mesh": "m04", "scale": 416.0, "wide": 1.00, "site": Vector2(-9533.6, -26785.2), "yaw": 3.10}, # ~807 m R
	{"id": "n16", "mesh": "m10", "scale": 365.0, "wide": 1.20, "site": Vector2(-9276.3, -21850.1), "yaw": 6.27, "mirror": true}, # ~471 m G
	{"id": "n17", "mesh": "m05", "scale": 300.0, "wide": 1.54, "site": Vector2(-9247.3, -18116.4), "yaw": 1.60}, # ~540 m G
	{"id": "n18", "mesh": "m12", "scale": 300.0, "wide": 1.53, "site": Vector2(-8534.1, -9609.4), "yaw": 5.91, "mirror": true}, # ~486 m G
	{"id": "n19", "mesh": "m08", "scale": 514.0, "wide": 1.54, "site": Vector2(-8870.4, -11939.2), "yaw": 4.55}, # ~1013 m R
	{"id": "n20", "mesh": "m11", "scale": 380.0, "wide": 1.45, "site": Vector2(-8425.7, -14912.4), "yaw": 6.01, "snow": 0.21}, # ~1012 m S
	{"id": "n21", "mesh": "m12", "scale": 320.0, "wide": 1.50, "site": Vector2(-7919.2, -18787.8), "yaw": 4.98, "mirror": true}, # ~518 m G
	{"id": "n22", "mesh": "m05", "scale": 330.0, "wide": 1.46, "site": Vector2(-7580.5, -8569.1), "yaw": 1.20}, # ~595 m G
	{"id": "n23", "mesh": "m02", "scale": 589.0, "wide": 1.32, "site": Vector2(-7168.6, -16962.2), "yaw": 0.24, "mirror": true, "snow": 0.30}, # ~1496 m S+
	{"id": "n24", "mesh": "m07", "scale": 520.0, "wide": 1.45, "site": Vector2(-8308.6, -10280.1), "yaw": 3.51}, # ~938 m R
	{"id": "n25", "mesh": "m02", "scale": 586.0, "wide": 1.39, "site": Vector2(-6657.2, -29530.1), "yaw": 0.24, "mirror": true, "snow": 0.22}, # ~1490 m S+
	{"id": "n26", "mesh": "m12", "scale": 343.0, "wide": 1.46, "site": Vector2(-5657.7, -13600.8), "yaw": 0.18, "mirror": true}, # ~555 m G
	{"id": "n27", "mesh": "m06", "scale": 300.0, "wide": 1.56, "site": Vector2(-5375.0, -9956.2), "yaw": 3.38}, # ~581 m G
	{"id": "n28", "mesh": "m09", "scale": 800.0, "wide": 1.34, "site": Vector2(-4400.1, -18737.4), "yaw": 3.31, "snow": 0.28}, # ~1399 m S+
	{"id": "n29", "mesh": "m10", "scale": 457.0, "wide": 1.57, "site": Vector2(-4983.4, -28346.4), "yaw": 2.86}, # ~591 m G
	{"id": "n30", "mesh": "m08", "scale": 756.0, "wide": 1.40, "site": Vector2(-4677.3, -15371.5), "yaw": 4.91, "snow": 0.25}, # ~1490 m S+
	{"id": "n31", "mesh": "m12", "scale": 311.0, "wide": 1.59, "site": Vector2(-2958.7, -21129.8), "yaw": 4.93, "mirror": true}, # ~503 m G
	{"id": "n32", "mesh": "m05", "scale": 300.0, "wide": 1.53, "site": Vector2(-2872.8, -29678.4), "yaw": 4.76}, # ~540 m G
	{"id": "n33", "mesh": "m04", "scale": 500.0, "wide": 1.49, "site": Vector2(-2869.1, -10454.0), "yaw": 0.00}, # ~970 m R
	{"id": "n34", "mesh": "m03", "scale": 505.0, "wide": 1.15, "site": Vector2(-3022.9, -25085.8), "yaw": 3.28, "snow": 0.23}, # ~1404 m S+
	{"id": "n35", "mesh": "m08", "scale": 521.0, "wide": 1.37, "site": Vector2(-2171.7, -16128.1), "yaw": 4.33, "snow": 0.18}, # ~1027 m S
	{"id": "n36", "mesh": "m10", "scale": 453.0, "wide": 1.49, "site": Vector2(-2021.6, -27989.6), "yaw": 3.41}, # ~585 m G
	{"id": "n37", "mesh": "m02", "scale": 418.0, "wide": 1.31, "site": Vector2(-1127.0, -30857.0), "yaw": 0.08, "mirror": true, "snow": 0.15}, # ~1063 m S
	{"id": "n38", "mesh": "m05", "scale": 341.0, "wide": 1.55, "site": Vector2(-475.4, -10099.8), "yaw": 4.99}, # ~614 m G
	{"id": "n39", "mesh": "m08", "scale": 690.0, "wide": 1.32, "site": Vector2(-770.8, -24982.8), "yaw": 4.73, "snow": 0.25}, # ~1359 m S+
	{"id": "n40", "mesh": "m08", "scale": 726.0, "wide": 1.30, "site": Vector2(-409.5, -20821.7), "yaw": 1.45, "snow": 0.26}, # ~1430 m S+
	{"id": "n41", "mesh": "m05", "scale": 357.0, "wide": 1.54, "site": Vector2(113.5, -15604.9), "yaw": 4.97}, # ~642 m G
	{"id": "n42", "mesh": "m08", "scale": 433.0, "wide": 1.59, "site": Vector2(226.6, -27831.1), "yaw": 1.55}, # ~853 m R
	{"id": "n43", "mesh": "m10", "scale": 423.0, "wide": 1.59, "site": Vector2(880.8, -10764.2), "yaw": 0.07, "mirror": true}, # ~546 m G
	{"id": "n44", "mesh": "m09", "scale": 793.0, "wide": 1.32, "site": Vector2(1770.5, -30037.8), "yaw": 3.02, "snow": 0.29}, # ~1386 m S+
	{"id": "n45", "mesh": "m05", "scale": 306.0, "wide": 1.52, "site": Vector2(1623.9, -18187.1), "yaw": 1.25}, # ~550 m G
	{"id": "n46", "mesh": "m03", "scale": 395.0, "wide": 1.30, "site": Vector2(2036.6, -21028.3), "yaw": 0.28, "snow": 0.18}, # ~1099 m S
	{"id": "n47", "mesh": "m03", "scale": 497.0, "wide": 1.40, "site": Vector2(1977.5, -25739.5), "yaw": 3.50, "snow": 0.27}, # ~1382 m S+
	{"id": "n48", "mesh": "m05", "scale": 300.0, "wide": 1.46, "site": Vector2(2355.1, -16095.5), "yaw": 0.30}, # ~540 m G
	{"id": "n49", "mesh": "m06", "scale": 300.0, "wide": 1.60, "site": Vector2(3427.5, -17812.8), "yaw": 5.90, "mirror": true}, # ~581 m G
	{"id": "n50", "mesh": "m02", "scale": 409.0, "wide": 1.39, "site": Vector2(3991.0, -21100.9), "yaw": 3.33, "snow": 0.16}, # ~1040 m S
	{"id": "n51", "mesh": "m09", "scale": 541.0, "wide": 1.47, "site": Vector2(4398.0, -10217.4), "yaw": 2.88}, # ~946 m R
	{"id": "n52", "mesh": "m12", "scale": 310.0, "wide": 1.54, "site": Vector2(4650.3, -23039.5), "yaw": 5.03, "mirror": true}, # ~502 m G
	{"id": "n53", "mesh": "m06", "scale": 300.0, "wide": 1.45, "site": Vector2(4579.9, -30755.0), "yaw": 0.20, "mirror": true}, # ~581 m G
	{"id": "n54", "mesh": "m08", "scale": 725.0, "wide": 1.35, "site": Vector2(4927.2, -28085.9), "yaw": 1.69, "snow": 0.29}, # ~1429 m S+
	{"id": "n55", "mesh": "m12", "scale": 393.0, "wide": 1.45, "site": Vector2(5834.2, -24779.2), "yaw": 2.96}, # ~636 m G
	{"id": "n56", "mesh": "m09", "scale": 625.0, "wide": 1.34, "site": Vector2(5055.6, -15314.8), "yaw": 0.12, "snow": 0.16}, # ~1093 m S
	{"id": "n57", "mesh": "m12", "scale": 335.0, "wide": 1.46, "site": Vector2(6176.7, -10080.7), "yaw": 1.17, "mirror": true}, # ~543 m G
	{"id": "n58", "mesh": "m08", "scale": 313.0, "wide": 1.00, "site": Vector2(6605.3, -29846.5), "yaw": 4.66, "snow": 0.20}, # ~616 m S
	{"id": "n59", "mesh": "m12", "scale": 323.0, "wide": 1.50, "site": Vector2(6963.0, -18905.9), "yaw": 6.19, "mirror": true}, # ~522 m G
	{"id": "n60", "mesh": "m02", "scale": 430.0, "wide": 1.33, "site": Vector2(6899.3, -20977.1), "yaw": 3.49, "snow": 0.18}, # ~1092 m S
	{"id": "n61", "mesh": "m03", "scale": 311.0, "wide": 1.00, "site": Vector2(7526.3, -31151.3), "yaw": 5.03, "mirror": true, "snow": 0.20}, # ~866 m S
	{"id": "n62", "mesh": "m07", "scale": 475.0, "wide": 1.45, "site": Vector2(6784.8, -9356.7), "yaw": 3.01}, # ~856 m R
	{"id": "n63", "mesh": "m05", "scale": 324.0, "wide": 1.15, "site": Vector2(8992.5, -25327.3), "yaw": 5.04}, # ~583 m G
	{"id": "n64", "mesh": "m06", "scale": 300.0, "wide": 1.58, "site": Vector2(8437.1, -18166.7), "yaw": 6.12, "mirror": true}, # ~581 m G
	{"id": "n65", "mesh": "m03", "scale": 510.0, "wide": 1.34, "site": Vector2(8933.8, -20709.3), "yaw": 6.09, "snow": 0.24}, # ~1419 m S+
	{"id": "n66", "mesh": "m03", "scale": 334.0, "wide": 1.20, "site": Vector2(9405.3, -13359.4), "yaw": 0.03, "snow": 0.17}, # ~927 m S
	{"id": "n67", "mesh": "m03", "scale": 367.0, "wide": 1.49, "site": Vector2(9989.4, -28037.2), "yaw": 2.91}, # ~1019 m R
	{"id": "n68", "mesh": "m05", "scale": 300.0, "wide": 1.51, "site": Vector2(9931.3, -9073.9), "yaw": 1.44}, # ~540 m G
	{"id": "n69", "mesh": "m05", "scale": 305.0, "wide": 1.54, "site": Vector2(10240.0, -24923.5), "yaw": 1.30}, # ~549 m G
	{"id": "n70", "mesh": "m12", "scale": 311.0, "wide": 1.51, "site": Vector2(10728.3, -22425.5), "yaw": 4.98, "mirror": true}, # ~504 m G
	{"id": "n71", "mesh": "m11", "scale": 406.0, "wide": 1.41, "site": Vector2(10640.4, -30847.7), "yaw": 0.40, "snow": 0.20}, # ~1081 m S
	{"id": "n72", "mesh": "m02", "scale": 421.0, "wide": 1.41, "site": Vector2(11162.1, -12555.0), "yaw": 0.05, "mirror": true, "snow": 0.17}, # ~1068 m S
	{"id": "n73", "mesh": "m09", "scale": 589.0, "wide": 1.39, "site": Vector2(11140.6, -17114.0), "yaw": 0.09, "snow": 0.20}, # ~1029 m S
	{"id": "n74", "mesh": "m05", "scale": 349.0, "wide": 1.47, "site": Vector2(11911.4, -27877.6), "yaw": 4.67}, # ~627 m G
	{"id": "n75", "mesh": "m08", "scale": 700.0, "wide": 1.31, "site": Vector2(12228.8, -20611.1), "yaw": 4.45, "snow": 0.29}, # ~1378 m S+
	{"id": "n76", "mesh": "m02", "scale": 392.0, "wide": 1.15, "site": Vector2(12344.6, -8811.9), "yaw": 0.16, "mirror": true}, # ~995 m R
	{"id": "n77", "mesh": "m03", "scale": 311.0, "wide": 1.49, "site": Vector2(12397.8, -22870.7), "yaw": 6.21}, # ~864 m R
	{"id": "n78", "mesh": "m05", "scale": 300.0, "wide": 1.45, "site": Vector2(12698.6, -26545.6), "yaw": 1.97}, # ~540 m G
	{"id": "n79", "mesh": "m06", "scale": 300.0, "wide": 1.49, "site": Vector2(13000.2, -28668.8), "yaw": 0.13, "mirror": true}, # ~581 m G
	{"id": "n80", "mesh": "m05", "scale": 319.0, "wide": 1.48, "site": Vector2(13916.9, -6412.2), "yaw": 0.07}, # ~574 m G
	{"id": "n81", "mesh": "m09", "scale": 568.0, "wide": 1.58, "site": Vector2(13325.6, -12166.6), "yaw": 0.35}, # ~993 m R
	{"id": "n82", "mesh": "m02", "scale": 411.0, "wide": 1.30, "site": Vector2(14203.9, -24858.9), "yaw": 3.45, "snow": 0.18}, # ~1045 m S
	{"id": "n83", "mesh": "m02", "scale": 571.0, "wide": 1.35, "site": Vector2(14152.3, -16037.2), "yaw": 4.64, "mirror": true, "snow": 0.26}, # ~1452 m S+
	{"id": "n84", "mesh": "m03", "scale": 385.0, "wide": 1.39, "site": Vector2(14639.6, -27618.9), "yaw": 4.96, "snow": 0.19}, # ~1071 m S
	{"id": "n85", "mesh": "m03", "scale": 399.0, "wide": 1.40, "site": Vector2(14924.0, -30853.1), "yaw": 4.65, "mirror": true, "snow": 0.18}, # ~1108 m S
	{"id": "n86", "mesh": "m08", "scale": 713.0, "wide": 1.35, "site": Vector2(15449.8, -22112.3), "yaw": 4.79, "snow": 0.29}, # ~1406 m S+
	{"id": "n87", "mesh": "m04", "scale": 525.0, "wide": 1.48, "site": Vector2(16020.5, -6497.9), "yaw": 5.96}, # ~1019 m R
	{"id": "n88", "mesh": "m02", "scale": 424.0, "wide": 1.41, "site": Vector2(16055.7, -12488.7), "yaw": 4.83, "mirror": true, "snow": 0.16}, # ~1076 m S
	{"id": "n89", "mesh": "m02", "scale": 408.0, "wide": 1.15, "site": Vector2(16218.8, -8842.2), "yaw": 3.30}, # ~1036 m R
	{"id": "n90", "mesh": "m11", "scale": 514.0, "wide": 1.35, "site": Vector2(16223.1, -24868.0), "yaw": 0.11, "snow": 0.23}, # ~1368 m S+
	{"id": "n91", "mesh": "m03", "scale": 383.0, "wide": 1.37, "site": Vector2(16522.6, -16252.9), "yaw": 3.13, "snow": 0.16}, # ~1066 m S
	{"id": "n92", "mesh": "m03", "scale": 521.0, "wide": 1.36, "site": Vector2(16733.7, -18595.2), "yaw": 4.62, "snow": 0.27}, # ~1448 m S+
	{"id": "n93", "mesh": "m02", "scale": 407.0, "wide": 1.34, "site": Vector2(17424.3, -30898.3), "yaw": 3.13, "snow": 0.17}, # ~1033 m S
	{"id": "n94", "mesh": "m12", "scale": 314.0, "wide": 1.51, "site": Vector2(18155.5, -6613.7), "yaw": 5.96, "mirror": true}, # ~509 m G
	{"id": "n95", "mesh": "m02", "scale": 587.0, "wide": 1.38, "site": Vector2(18173.4, -26659.8), "yaw": 0.01, "mirror": true, "snow": 0.28}, # ~1491 m S+
	{"id": "n96", "mesh": "m03", "scale": 525.0, "wide": 1.36, "site": Vector2(18300.7, -23859.5), "yaw": 4.93, "mirror": true, "snow": 0.24}, # ~1460 m S+
	{"id": "n97", "mesh": "m03", "scale": 384.0, "wide": 1.32, "site": Vector2(18981.7, -13827.0), "yaw": 4.83, "snow": 0.17}, # ~1067 m S
	{"id": "n98", "mesh": "m03", "scale": 507.0, "wide": 1.34, "site": Vector2(19110.8, -16780.3), "yaw": 4.87, "snow": 0.27}, # ~1409 m S+
	{"id": "n99", "mesh": "m05", "scale": 331.0, "wide": 1.58, "site": Vector2(19501.3, -5826.7), "yaw": 6.10}, # ~595 m G
	{"id": "n100", "mesh": "m02", "scale": 539.0, "wide": 1.31, "site": Vector2(19720.0, -20254.2), "yaw": 0.05, "mirror": true, "snow": 0.25}, # ~1370 m S+
	{"id": "n101", "mesh": "m06", "scale": 300.0, "wide": 1.50, "site": Vector2(19371.9, -8712.6), "yaw": 0.26, "mirror": true}, # ~581 m G
	{"id": "n102", "mesh": "m05", "scale": 319.0, "wide": 1.59, "site": Vector2(19571.0, -31478.4), "yaw": 1.45}, # ~574 m G
	{"id": "n103", "mesh": "m06", "scale": 321.0, "wide": 1.55, "site": Vector2(19390.6, -22152.0), "yaw": 3.44}, # ~622 m G
	{"id": "n104", "mesh": "m08", "scale": 515.0, "wide": 1.31, "site": Vector2(20001.9, -27829.7), "yaw": 5.02, "snow": 0.19}, # ~1015 m S
	{"id": "n105", "mesh": "m03", "scale": 366.0, "wide": 1.43, "site": Vector2(20604.8, -25060.8), "yaw": 6.17, "snow": 0.17}, # ~1017 m S
	{"id": "n106", "mesh": "m02", "scale": 411.0, "wide": 1.42, "site": Vector2(21308.7, -16022.6), "yaw": 0.37, "mirror": true, "snow": 0.19}, # ~1044 m S
	{"id": "n107", "mesh": "m11", "scale": 406.0, "wide": 1.35, "site": Vector2(21336.2, -18451.6), "yaw": 3.15, "snow": 0.17}, # ~1081 m S
	{"id": "n108", "mesh": "m12", "scale": 306.0, "wide": 1.56, "site": Vector2(21345.0, -9121.2), "yaw": 1.45, "mirror": true}, # ~495 m G
	{"id": "n109", "mesh": "m06", "scale": 300.0, "wide": 1.47, "site": Vector2(22066.0, -13595.2), "yaw": 5.02}, # ~581 m G
	{"id": "n110", "mesh": "m08", "scale": 748.0, "wide": 1.34, "site": Vector2(22243.9, -29330.1), "yaw": 1.23, "snow": 0.24}, # ~1474 m S+
	{"id": "n111", "mesh": "m03", "scale": 373.0, "wide": 1.40, "site": Vector2(22209.2, -20881.3), "yaw": 4.39, "snow": 0.16}, # ~1037 m S
	{"id": "n112", "mesh": "m04", "scale": 500.0, "wide": 1.41, "site": Vector2(22309.4, -25638.1), "yaw": 3.20}, # ~969 m R
	{"id": "n113", "mesh": "m03", "scale": 306.0, "wide": 1.57, "site": Vector2(22917.6, -17645.5), "yaw": 4.95}, # ~850 m R
	{"id": "n114", "mesh": "m07", "scale": 551.0, "wide": 1.47, "site": Vector2(22062.7, -9435.4), "yaw": 2.95}, # ~994 m R
	{"id": "n115", "mesh": "m02", "scale": 437.0, "wide": 1.35, "site": Vector2(23904.9, -22812.3), "yaw": 0.29, "mirror": true, "snow": 0.19}, # ~1111 m S
	{"id": "n116", "mesh": "m11", "scale": 537.0, "wide": 1.30, "site": Vector2(24166.0, -20233.8), "yaw": 5.99, "snow": 0.28}, # ~1429 m S+
	{"id": "n117", "mesh": "m09", "scale": 519.0, "wide": 1.51, "site": Vector2(24924.5, -27003.4), "yaw": 3.21}, # ~907 m R
	{"id": "n118", "mesh": "m10", "scale": 478.0, "wide": 1.47, "site": Vector2(24281.3, -15793.7), "yaw": 3.18}, # ~617 m G
	{"id": "n119", "mesh": "m11", "scale": 422.0, "wide": 1.37, "site": Vector2(24792.3, -30979.5), "yaw": 3.09, "snow": 0.16}, # ~1121 m S
	{"id": "n120", "mesh": "m05", "scale": 343.0, "wide": 1.47, "site": Vector2(26169.7, -24791.2), "yaw": 5.92}, # ~617 m G
	{"id": "n121", "mesh": "m08", "scale": 487.0, "wide": 1.42, "site": Vector2(25847.7, -10257.1), "yaw": 4.77}, # ~960 m R
	{"id": "n122", "mesh": "m02", "scale": 402.0, "wide": 1.37, "site": Vector2(26028.1, -19386.4), "yaw": 4.45, "mirror": true, "snow": 0.19}, # ~1023 m S
	{"id": "n123", "mesh": "m02", "scale": 413.0, "wide": 1.36, "site": Vector2(26389.0, -22458.8), "yaw": 6.11, "mirror": true, "snow": 0.20}, # ~1050 m S
	{"id": "n124", "mesh": "m06", "scale": 327.0, "wide": 1.58, "site": Vector2(26037.0, -16253.3), "yaw": 0.37, "mirror": true}, # ~634 m G
	{"id": "n125", "mesh": "m05", "scale": 310.0, "wide": 1.45, "site": Vector2(26234.9, -26806.7), "yaw": 3.43}, # ~557 m G
	{"id": "n126", "mesh": "m12", "scale": 349.0, "wide": 1.47, "site": Vector2(26996.4, -31521.5), "yaw": 1.62, "mirror": true}, # ~565 m G
	{"id": "n127", "mesh": "m06", "scale": 300.0, "wide": 1.46, "site": Vector2(27060.1, -9284.8), "yaw": 3.33}, # ~581 m G
	{"id": "n128", "mesh": "m08", "scale": 559.0, "wide": 1.15, "site": Vector2(27443.5, -11607.6), "yaw": 4.74, "snow": 0.19}, # ~1101 m S
	{"id": "n129", "mesh": "m11", "scale": 385.0, "wide": 1.41, "site": Vector2(27680.4, -18763.2), "yaw": 2.97, "snow": 0.16}, # ~1023 m S
	{"id": "n130", "mesh": "m08", "scale": 513.0, "wide": 1.44, "site": Vector2(28587.1, -24507.5), "yaw": 1.77, "snow": 0.18}, # ~1011 m S
	{"id": "n131", "mesh": "m02", "scale": 584.0, "wide": 1.36, "site": Vector2(28683.0, -21958.6), "yaw": 3.37, "snow": 0.22}, # ~1485 m S+
	{"id": "n132", "mesh": "m04", "scale": 445.0, "wide": 1.53, "site": Vector2(29185.4, -27702.4), "yaw": 5.89}, # ~863 m R
	{"id": "n133", "mesh": "m03", "scale": 395.0, "wide": 1.36, "site": Vector2(29232.1, -18136.9), "yaw": 3.35, "snow": 0.18}, # ~1099 m S
	{"id": "n134", "mesh": "m10", "scale": 392.0, "wide": 1.45, "site": Vector2(29646.3, -31131.0), "yaw": 6.28, "mirror": true}, # ~506 m G
	{"id": "n135", "mesh": "m02", "scale": 445.0, "wide": 1.38, "site": Vector2(30751.8, -25012.9), "yaw": 4.88, "mirror": true, "snow": 0.20}, # ~1132 m S
	{"id": "n136", "mesh": "m05", "scale": 351.0, "wide": 1.53, "site": Vector2(30881.8, -19654.2), "yaw": 3.41}, # ~632 m G
	# the east ridge (17)
	{"id": "e1", "mesh": "m07", "scale": 551.0, "wide": 1.41, "site": Vector2(26827.4, -371.0), "yaw": 1.78}, # ~994 m R
	{"id": "e2", "mesh": "m06", "scale": 462.0, "wide": 1.59, "site": Vector2(27839.2, 9893.3), "yaw": 2.92, "mirror": true}, # ~894 m G
	{"id": "e3", "mesh": "m08", "scale": 664.0, "wide": 1.33, "site": Vector2(27804.1, 6359.5), "yaw": 6.02, "snow": 0.20}, # ~1308 m S
	{"id": "e4", "mesh": "m10", "scale": 478.0, "wide": 1.48, "site": Vector2(27807.8, -14864.0), "yaw": 4.60, "mirror": true}, # ~617 m G
	{"id": "e5", "mesh": "m06", "scale": 322.0, "wide": 1.46, "site": Vector2(28815.9, -8208.9), "yaw": 1.94}, # ~623 m G
	{"id": "e6", "mesh": "m06", "scale": 308.0, "wide": 1.57, "site": Vector2(29650.7, -1780.3), "yaw": 1.31}, # ~596 m G
	{"id": "e7", "mesh": "m11", "scale": 561.0, "wide": 1.34, "site": Vector2(29580.3, -13351.4), "yaw": 4.80, "snow": 0.26}, # ~1493 m S+
	{"id": "e8", "mesh": "m04", "scale": 465.0, "wide": 1.40, "site": Vector2(29887.3, -15451.0), "yaw": 4.55}, # ~901 m R
	{"id": "e9", "mesh": "m08", "scale": 889.0, "wide": 1.38, "site": Vector2(29766.3, 14286.0), "yaw": 2.90, "snow": 0.29}, # ~1751 m S+
	{"id": "e10", "mesh": "m03", "scale": 403.0, "wide": 1.49, "site": Vector2(29916.0, 11629.6), "yaw": 1.76}, # ~1121 m R
	{"id": "e11", "mesh": "m09", "scale": 873.0, "wide": 1.34, "site": Vector2(30511.6, 3987.6), "yaw": 4.36, "snow": 0.26}, # ~1527 m S+
	{"id": "e12", "mesh": "m07", "scale": 538.0, "wide": 1.45, "site": Vector2(29772.8, -12487.6), "yaw": 1.87}, # ~970 m R
	{"id": "e13", "mesh": "m08", "scale": 720.0, "wide": 1.34, "site": Vector2(30441.6, 450.7), "yaw": 0.31, "snow": 0.29}, # ~1419 m S+
	{"id": "e14", "mesh": "m03", "scale": 361.0, "wide": 1.56, "site": Vector2(30438.1, -3409.0), "yaw": 2.98}, # ~1002 m R
	{"id": "e15", "mesh": "m12", "scale": 517.0, "wide": 1.54, "site": Vector2(31298.8, 8102.3), "yaw": 0.05, "mirror": true}, # ~837 m G
	{"id": "e16", "mesh": "m02", "scale": 412.0, "wide": 1.32, "site": Vector2(31078.4, -8233.3), "yaw": 2.81, "mirror": true, "snow": 0.16}, # ~1046 m S
	{"id": "e17", "mesh": "m05", "scale": 300.0, "wide": 1.51, "site": Vector2(31502.5, -5192.2), "yaw": 0.16}, # ~540 m G
	# LAYOUT END
]
## the places kept clear (written with the layout): the ground's lift
## under the mountains (the bake) fades out round them; circles (x, z, r),
## boxes, metres
const KEEP_CIRCLES := [
	Vector3(7680.0, 21760.0, 384.0), # airfield
	Vector3(23040.0, 16640.0, 320.0), # transport airfield
	Vector3(3200.0, 10240.0, 448.0), # capital
	Vector3(-10240.0, 5120.0, 512.0), # harbour
	Vector3(26240.0, -13440.0, 320.0), # Stone Tooth
	Vector3(-6400.0, -24320.0, 320.0), # Citadel
	Vector3(21760.0, -5120.0, 320.0), # Wolf Ravine
	Vector3(7680.0, -13440.0, 320.0), # factory
	Vector3(1280.0, -8960.0, 384.0), # Krota
	Vector3(14080.0, -8960.0, 384.0), # Vels
	Vector3(7040.0, -4480.0, 320.0), # Pelmen's village
	Vector3(-1280.0, 23040.0, 256.0), # S2 mountain post
]
const KEEP_BOXES := [
	Rect2(6144.0, 21683.2, 3072.0, 153.6), # runway approaches
	Rect2(22963.2, 15104.0, 153.6, 3072.0), # transport approaches
	Rect2(-44800.0, -2880.0, 89600.0, 6080.0), # river
	Rect2(7603.2, -29952.0, 153.6, 4864.0), # serpentine pass
	Rect2(-19200.0, -25920.0, 14080.0, 3200.0), # fjord
	Rect2(-1676.8, 27648.0, 153.6, 2304.0), # west pass
	Rect2(7603.2, 27648.0, 153.6, 2304.0), # airfield's pass
	Rect2(19763.2, 27648.0, 153.6, 2304.0), # east pass
	Rect2(3507.2, 12390.4, 153.6, 2995.2), # capital to airfield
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
