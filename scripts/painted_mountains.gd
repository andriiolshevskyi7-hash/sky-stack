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
	# the south (90)
	{"id": "s1", "mesh": "m09", "scale": 950.0, "wide": 1.32, "site": Vector2(-15274.3, 28708.0), "yaw": 3.39, "mirror": true, "snow": 0.25}, # ~1661 m S+
	{"id": "s2", "mesh": "m09", "scale": 936.0, "wide": 1.35, "site": Vector2(-11533.1, 24868.4), "yaw": 6.08, "mirror": true, "snow": 0.29}, # ~1636 m S+
	{"id": "s3", "mesh": "m06", "scale": 458.0, "wide": 1.58, "site": Vector2(-12748.2, 8023.3), "yaw": 3.51}, # ~887 m G
	{"id": "s4", "mesh": "m02", "scale": 490.0, "wide": 1.41, "site": Vector2(-12139.9, 18286.5), "yaw": 3.01}, # ~1245 m R
	{"id": "s5", "mesh": "m10", "scale": 546.0, "wide": 1.46, "site": Vector2(-11925.1, 15780.8), "yaw": 0.01, "mirror": true}, # ~706 m G
	{"id": "s6", "mesh": "m09", "scale": 831.0, "wide": 1.35, "site": Vector2(-10713.9, 11791.6), "yaw": 0.28, "mirror": true, "snow": 0.18}, # ~1454 m S
	{"id": "s7", "mesh": "m10", "scale": 556.0, "wide": 1.46, "site": Vector2(-11339.1, 20649.4), "yaw": 6.23, "mirror": true}, # ~718 m G
	{"id": "s8", "mesh": "m06", "scale": 428.0, "wide": 1.48, "site": Vector2(-10476.4, 8621.4), "yaw": 4.90, "mirror": true}, # ~829 m G
	{"id": "s9", "mesh": "m03", "scale": 587.0, "wide": 1.30, "site": Vector2(-10094.0, 27721.3), "yaw": 3.49, "mirror": true, "snow": 0.24}, # ~1631 m S+
	{"id": "s10", "mesh": "m03", "scale": 625.0, "wide": 1.36, "site": Vector2(-9335.6, 18688.0), "yaw": 2.82, "mirror": true, "snow": 0.23}, # ~1737 m S+
	{"id": "s11", "mesh": "m05", "scale": 440.0, "wide": 1.53, "site": Vector2(-8845.3, 15846.2), "yaw": 2.81, "mirror": true}, # ~793 m G
	{"id": "s12", "mesh": "m08", "scale": 867.0, "wide": 1.31, "site": Vector2(-8831.4, 30088.6), "yaw": 5.04, "mirror": true, "snow": 0.26}, # ~1708 m S+
	{"id": "s13", "mesh": "m05", "scale": 434.0, "wide": 1.48, "site": Vector2(-8762.3, 9941.2), "yaw": 1.61, "mirror": true}, # ~782 m G
	{"id": "s14", "mesh": "m02", "scale": 654.0, "wide": 1.36, "site": Vector2(-8357.4, 23245.7), "yaw": 0.38, "mirror": true, "snow": 0.24}, # ~1663 m S+
	{"id": "s15", "mesh": "m11", "scale": 559.0, "wide": 1.42, "site": Vector2(-8397.5, 12286.5), "yaw": 1.24, "mirror": true, "snow": 0.20}, # ~1487 m S
	{"id": "s16", "mesh": "m08", "scale": 874.0, "wide": 1.35, "site": Vector2(-6878.9, 20140.1), "yaw": 4.94, "mirror": true, "snow": 0.22}, # ~1722 m S+
	{"id": "s17", "mesh": "m05", "scale": 395.0, "wide": 1.53, "site": Vector2(-6707.9, 26488.3), "yaw": 5.01, "mirror": true}, # ~711 m G
	{"id": "s18", "mesh": "m03", "scale": 532.0, "wide": 1.38, "site": Vector2(-5968.9, 12851.9), "yaw": 4.45, "mirror": true, "snow": 0.19}, # ~1478 m S
	{"id": "s19", "mesh": "m04", "scale": 587.0, "wide": 1.51, "site": Vector2(-5774.9, 16801.8), "yaw": 3.01, "mirror": true}, # ~1139 m R
	{"id": "s20", "mesh": "m03", "scale": 631.0, "wide": 1.38, "site": Vector2(-4311.4, 21934.9), "yaw": 4.92, "mirror": true, "snow": 0.24}, # ~1754 m S+
	{"id": "s21", "mesh": "m07", "scale": 748.0, "wide": 1.55, "site": Vector2(-6184.4, 8172.4), "yaw": 6.14, "mirror": true}, # ~1349 m R
	{"id": "s22", "mesh": "m05", "scale": 395.0, "wide": 1.50, "site": Vector2(-3523.8, 29862.4), "yaw": 4.84, "mirror": true}, # ~712 m G
	{"id": "s23", "mesh": "m02", "scale": 642.0, "wide": 1.15, "site": Vector2(-3560.3, 24683.0), "yaw": 5.98, "mirror": true, "snow": 0.29}, # ~1632 m S+
	{"id": "s24", "mesh": "m05", "scale": 408.0, "wide": 1.15, "site": Vector2(-3225.3, 27313.7), "yaw": 4.67, "mirror": true}, # ~734 m G
	{"id": "s25", "mesh": "m02", "scale": 669.0, "wide": 1.30, "site": Vector2(-3537.2, 18650.0), "yaw": 4.70, "snow": 0.25}, # ~1700 m S+
	{"id": "s26", "mesh": "m08", "scale": 793.0, "wide": 1.40, "site": Vector2(-2706.3, 14052.2), "yaw": 4.73, "mirror": true, "snow": 0.20}, # ~1562 m S
	{"id": "s27", "mesh": "m09", "scale": 800.0, "wide": 1.00, "site": Vector2(-704.4, 24844.1), "yaw": 3.07, "mirror": true, "snow": 0.24}, # ~1399 m S+
	{"id": "s28", "mesh": "m06", "scale": 401.0, "wide": 1.52, "site": Vector2(-377.4, 31386.9), "yaw": 4.39}, # ~777 m G
	{"id": "s29", "mesh": "m12", "scale": 475.0, "wide": 1.47, "site": Vector2(294.8, 7537.6), "yaw": 6.19, "mirror": true}, # ~769 m G
	{"id": "s30", "mesh": "m08", "scale": 581.0, "wide": 1.10, "site": Vector2(261.6, 28039.5), "yaw": 1.97, "mirror": true, "snow": 0.30}, # ~1144 m S+
	{"id": "s31", "mesh": "m07", "scale": 641.0, "wide": 1.46, "site": Vector2(-1379.6, 15139.5), "yaw": 6.17, "mirror": true}, # ~1155 m R
	{"id": "s32", "mesh": "m07", "scale": 411.0, "wide": 1.00, "site": Vector2(926.7, 9013.1), "yaw": 0.13, "mirror": true}, # ~741 m R
	{"id": "s33", "mesh": "m09", "scale": 950.0, "wide": 1.32, "site": Vector2(1069.8, 20795.3), "yaw": 3.29, "mirror": true, "snow": 0.28}, # ~1661 m S+
	{"id": "s34", "mesh": "m11", "scale": 305.0, "wide": 1.00, "site": Vector2(2410.2, 15582.6), "yaw": 3.02, "mirror": true, "snow": 0.17}, # ~811 m S
	{"id": "s35", "mesh": "m02", "scale": 702.0, "wide": 1.31, "site": Vector2(2848.5, 23894.9), "yaw": 6.01, "mirror": true, "snow": 0.25}, # ~1784 m S+
	{"id": "s36", "mesh": "m02", "scale": 678.0, "wide": 1.38, "site": Vector2(3667.6, 27453.0), "yaw": 4.42, "snow": 0.24}, # ~1723 m S+
	{"id": "s37", "mesh": "m06", "scale": 334.0, "wide": 1.20, "site": Vector2(4077.4, 8475.0), "yaw": 0.25, "mirror": true}, # ~647 m G
	{"id": "s38", "mesh": "m03", "scale": 537.0, "wide": 1.42, "site": Vector2(4595.1, 19109.7), "yaw": 0.12, "mirror": true, "snow": 0.17}, # ~1493 m S
	{"id": "s39", "mesh": "m12", "scale": 485.0, "wide": 1.15, "site": Vector2(5859.6, 30179.3), "yaw": 0.26, "mirror": true}, # ~785 m G
	{"id": "s40", "mesh": "m08", "scale": 716.0, "wide": 1.00, "site": Vector2(6033.3, 26501.8), "yaw": 1.69, "mirror": true, "snow": 0.25}, # ~1410 m S+
	{"id": "s41", "mesh": "m09", "scale": 946.0, "wide": 1.15, "site": Vector2(6740.2, 16291.1), "yaw": 0.14, "mirror": true, "snow": 0.25}, # ~1654 m S+
	{"id": "s42", "mesh": "m06", "scale": 313.0, "wide": 1.00, "site": Vector2(6691.9, 23359.6), "yaw": 4.39, "mirror": true}, # ~606 m G
	{"id": "s43", "mesh": "m04", "scale": 613.0, "wide": 1.51, "site": Vector2(7013.7, 10889.5), "yaw": 6.17, "mirror": true}, # ~1189 m R
	{"id": "s44", "mesh": "m06", "scale": 357.0, "wide": 1.50, "site": Vector2(8344.6, 25647.9), "yaw": 6.20, "mirror": true}, # ~691 m G
	{"id": "s45", "mesh": "m08", "scale": 469.0, "wide": 1.00, "site": Vector2(9084.0, 29327.7), "yaw": 1.73, "mirror": true, "snow": 0.29}, # ~924 m S+
	{"id": "s46", "mesh": "m05", "scale": 397.0, "wide": 1.57, "site": Vector2(9723.7, 18618.0), "yaw": 4.46, "mirror": true}, # ~715 m G
	{"id": "s47", "mesh": "m03", "scale": 447.0, "wide": 1.10, "site": Vector2(9737.0, 23545.7), "yaw": 4.73, "mirror": true, "snow": 0.27}, # ~1242 m S+
	{"id": "s48", "mesh": "m08", "scale": 787.0, "wide": 1.43, "site": Vector2(10152.2, 16332.8), "yaw": 4.67, "mirror": true, "snow": 0.17}, # ~1551 m S
	{"id": "s49", "mesh": "m11", "scale": 592.0, "wide": 1.42, "site": Vector2(11022.5, 28951.4), "yaw": 1.18, "mirror": true, "snow": 0.15}, # ~1576 m S
	{"id": "s50", "mesh": "m09", "scale": 663.0, "wide": 1.00, "site": Vector2(10888.4, 21338.5), "yaw": 3.06, "mirror": true, "snow": 0.24}, # ~1160 m S+
	{"id": "s51", "mesh": "m07", "scale": 719.0, "wide": 1.54, "site": Vector2(9954.5, 11977.9), "yaw": 0.29, "mirror": true}, # ~1297 m R
	{"id": "s52", "mesh": "m02", "scale": 577.0, "wide": 1.33, "site": Vector2(12173.0, 25026.0), "yaw": 4.40, "snow": 0.18}, # ~1466 m S
	{"id": "s53", "mesh": "m11", "scale": 675.0, "wide": 1.36, "site": Vector2(13566.3, 29696.5), "yaw": 0.12, "mirror": true, "snow": 0.28}, # ~1796 m S+
	{"id": "s54", "mesh": "m03", "scale": 638.0, "wide": 1.38, "site": Vector2(15053.4, 18937.3), "yaw": 6.11, "mirror": true, "snow": 0.26}, # ~1774 m S+
	{"id": "s55", "mesh": "m09", "scale": 944.0, "wide": 1.32, "site": Vector2(15886.9, 14634.5), "yaw": 0.10, "mirror": true, "snow": 0.28}, # ~1651 m S+
	{"id": "s56", "mesh": "m04", "scale": 690.0, "wide": 1.52, "site": Vector2(14994.8, 24683.0), "yaw": 5.96, "mirror": true}, # ~1338 m R
	{"id": "s57", "mesh": "m07", "scale": 694.0, "wide": 1.48, "site": Vector2(14129.5, 10902.3), "yaw": 0.09, "mirror": true}, # ~1252 m R
	{"id": "s58", "mesh": "m06", "scale": 365.0, "wide": 1.49, "site": Vector2(16879.9, 7499.6), "yaw": 5.01}, # ~708 m G
	{"id": "s59", "mesh": "m02", "scale": 570.0, "wide": 1.20, "site": Vector2(17468.1, 27534.9), "yaw": 4.40, "snow": 0.23}, # ~1449 m S+
	{"id": "s60", "mesh": "m05", "scale": 469.0, "wide": 1.48, "site": Vector2(18141.0, 22004.3), "yaw": 2.98, "mirror": true}, # ~844 m G
	{"id": "s61", "mesh": "m03", "scale": 637.0, "wide": 1.35, "site": Vector2(18149.3, 17742.6), "yaw": 3.37, "mirror": true, "snow": 0.23}, # ~1772 m S+
	{"id": "s62", "mesh": "m05", "scale": 423.0, "wide": 1.59, "site": Vector2(18786.7, 7547.3), "yaw": 4.49, "mirror": true}, # ~761 m G
	{"id": "s63", "mesh": "m04", "scale": 672.0, "wide": 1.51, "site": Vector2(18473.1, 24182.4), "yaw": 0.23, "mirror": true}, # ~1302 m R
	{"id": "s64", "mesh": "m11", "scale": 343.0, "wide": 1.00, "site": Vector2(18784.8, 30536.6), "yaw": 3.17, "mirror": true, "snow": 0.29}, # ~913 m S+
	{"id": "s65", "mesh": "m09", "scale": 845.0, "wide": 1.42, "site": Vector2(20125.4, 12958.3), "yaw": 6.12, "mirror": true, "snow": 0.19}, # ~1477 m S
	{"id": "s66", "mesh": "m04", "scale": 345.0, "wide": 1.00, "site": Vector2(20103.9, 26854.5), "yaw": 2.80, "mirror": true}, # ~669 m R
	{"id": "s67", "mesh": "m11", "scale": 363.0, "wide": 1.00, "site": Vector2(20706.1, 17074.6), "yaw": 0.15, "mirror": true, "snow": 0.27}, # ~967 m S+
	{"id": "s68", "mesh": "m05", "scale": 374.0, "wide": 1.58, "site": Vector2(21097.9, 9689.0), "yaw": 3.04, "mirror": true}, # ~673 m G
	{"id": "s69", "mesh": "m05", "scale": 387.0, "wide": 1.50, "site": Vector2(20744.3, 23066.8), "yaw": 0.31, "mirror": true}, # ~697 m G
	{"id": "s70", "mesh": "m05", "scale": 458.0, "wide": 1.15, "site": Vector2(21390.0, 19324.3), "yaw": 1.59, "mirror": true}, # ~825 m G
	{"id": "s71", "mesh": "m05", "scale": 391.0, "wide": 1.46, "site": Vector2(21240.1, 27233.9), "yaw": 0.32, "mirror": true}, # ~704 m G
	{"id": "s72", "mesh": "m06", "scale": 406.0, "wide": 1.51, "site": Vector2(21568.3, 21513.6), "yaw": 6.25, "mirror": true}, # ~786 m G
	{"id": "s73", "mesh": "m06", "scale": 306.0, "wide": 1.10, "site": Vector2(21930.3, 14242.2), "yaw": 3.06}, # ~593 m G
	{"id": "s74", "mesh": "m12", "scale": 503.0, "wide": 1.46, "site": Vector2(23023.1, 26105.7), "yaw": 3.05}, # ~815 m G
	{"id": "s75", "mesh": "m11", "scale": 673.0, "wide": 1.34, "site": Vector2(23841.5, 29977.2), "yaw": 1.86, "mirror": true, "snow": 0.23}, # ~1791 m S+
	{"id": "s76", "mesh": "m04", "scale": 676.0, "wide": 1.47, "site": Vector2(23969.5, 11937.1), "yaw": 0.25, "mirror": true}, # ~1312 m R
	{"id": "s77", "mesh": "m05", "scale": 444.0, "wide": 1.57, "site": Vector2(25039.9, 25037.2), "yaw": 4.61, "mirror": true}, # ~799 m G
	{"id": "s78", "mesh": "m08", "scale": 479.0, "wide": 1.00, "site": Vector2(25087.4, 18104.1), "yaw": 4.61, "mirror": true, "snow": 0.27}, # ~944 m S+
	{"id": "s79", "mesh": "m06", "scale": 385.0, "wide": 1.52, "site": Vector2(25271.1, 6728.9), "yaw": 4.33, "mirror": true}, # ~746 m G
	{"id": "s80", "mesh": "m06", "scale": 407.0, "wide": 1.15, "site": Vector2(25736.2, 16525.9), "yaw": 0.14, "mirror": true}, # ~788 m G
	{"id": "s81", "mesh": "m11", "scale": 598.0, "wide": 1.37, "site": Vector2(26659.9, 19975.7), "yaw": 1.44, "mirror": true, "snow": 0.16}, # ~1591 m S
	{"id": "s82", "mesh": "m12", "scale": 453.0, "wide": 1.48, "site": Vector2(27377.9, 8173.6), "yaw": 2.95}, # ~733 m G
	{"id": "s83", "mesh": "m02", "scale": 682.0, "wide": 1.38, "site": Vector2(27505.1, 28412.2), "yaw": 3.37, "snow": 0.26}, # ~1733 m S+
	{"id": "s84", "mesh": "m06", "scale": 382.0, "wide": 1.46, "site": Vector2(27417.6, 13410.1), "yaw": 4.66}, # ~739 m G
	{"id": "s85", "mesh": "m06", "scale": 367.0, "wide": 1.46, "site": Vector2(28306.5, 18283.5), "yaw": 4.59, "mirror": true}, # ~711 m G
	{"id": "s86", "mesh": "m06", "scale": 410.0, "wide": 1.58, "site": Vector2(28889.4, 23707.6), "yaw": 4.35, "mirror": true}, # ~794 m G
	{"id": "s87", "mesh": "m02", "scale": 572.0, "wide": 1.43, "site": Vector2(30158.0, 17633.7), "yaw": 4.44, "snow": 0.20}, # ~1454 m S
	{"id": "s88", "mesh": "m03", "scale": 509.0, "wide": 1.40, "site": Vector2(30539.8, 22478.4), "yaw": 0.04, "mirror": true, "snow": 0.18}, # ~1416 m S
	{"id": "s89", "mesh": "m11", "scale": 548.0, "wide": 1.40, "site": Vector2(30649.1, 27441.6), "yaw": 1.63, "mirror": true, "snow": 0.18}, # ~1458 m S
	{"id": "s90", "mesh": "m05", "scale": 424.0, "wide": 1.55, "site": Vector2(30838.1, 30994.3), "yaw": 1.85, "mirror": true}, # ~762 m G
	# the north (136)
	{"id": "n1", "mesh": "m10", "scale": 413.0, "wide": 1.52, "site": Vector2(-14211.8, -30853.9), "yaw": 2.87}, # ~533 m G
	{"id": "n2", "mesh": "m12", "scale": 349.0, "wide": 1.47, "site": Vector2(-12872.2, -27807.0), "yaw": 3.41}, # ~564 m G
	{"id": "n3", "mesh": "m05", "scale": 304.0, "wide": 1.59, "site": Vector2(-13076.8, -6170.9), "yaw": 1.58}, # ~547 m G
	{"id": "n4", "mesh": "m03", "scale": 381.0, "wide": 1.32, "site": Vector2(-12599.4, -15216.8), "yaw": 5.00, "mirror": true, "snow": 0.20}, # ~1060 m S
	{"id": "n5", "mesh": "m06", "scale": 300.0, "wide": 1.48, "site": Vector2(-12193.5, -12043.8), "yaw": 4.36}, # ~581 m G
	{"id": "n6", "mesh": "m08", "scale": 308.0, "wide": 1.00, "site": Vector2(-11955.3, -26993.2), "yaw": 4.40, "snow": 0.20}, # ~606 m S
	{"id": "n7", "mesh": "m04", "scale": 468.0, "wide": 1.49, "site": Vector2(-11929.2, -9655.8), "yaw": 3.10}, # ~907 m R
	{"id": "n8", "mesh": "m02", "scale": 339.0, "wide": 1.00, "site": Vector2(-11694.9, -21544.2), "yaw": 2.81}, # ~860 m R
	{"id": "n9", "mesh": "m05", "scale": 315.0, "wide": 1.54, "site": Vector2(-11509.5, -31597.6), "yaw": 1.42}, # ~567 m G
	{"id": "n10", "mesh": "m12", "scale": 377.0, "wide": 1.54, "site": Vector2(-10906.3, -5667.0), "yaw": 5.02, "mirror": true}, # ~610 m G
	{"id": "n11", "mesh": "m06", "scale": 300.0, "wide": 1.47, "site": Vector2(-11264.5, -11453.4), "yaw": 6.19, "mirror": true}, # ~581 m G
	{"id": "n12", "mesh": "m03", "scale": 374.0, "wide": 1.58, "site": Vector2(-10816.7, -19030.7), "yaw": 2.82}, # ~1038 m R
	{"id": "n13", "mesh": "m12", "scale": 320.0, "wide": 1.15, "site": Vector2(-10131.5, -27182.5), "yaw": 3.20}, # ~518 m G
	{"id": "n14", "mesh": "m05", "scale": 333.0, "wide": 1.58, "site": Vector2(-10432.0, -29882.5), "yaw": 1.88}, # ~599 m G
	{"id": "n15", "mesh": "m12", "scale": 356.0, "wide": 1.56, "site": Vector2(-9829.7, -8431.0), "yaw": 2.76}, # ~576 m G
	{"id": "n16", "mesh": "m12", "scale": 315.0, "wide": 1.00, "site": Vector2(-9625.0, -21483.5), "yaw": 5.00, "mirror": true}, # ~510 m G
	{"id": "n17", "mesh": "m10", "scale": 403.0, "wide": 1.55, "site": Vector2(-9405.7, -11516.1), "yaw": 5.94, "mirror": true}, # ~521 m G
	{"id": "n18", "mesh": "m11", "scale": 404.0, "wide": 1.40, "site": Vector2(-8523.5, -17658.1), "yaw": 0.02, "snow": 0.20}, # ~1074 m S
	{"id": "n19", "mesh": "m02", "scale": 543.0, "wide": 1.38, "site": Vector2(-8337.4, -14819.3), "yaw": 6.19, "mirror": true, "snow": 0.27}, # ~1380 m S+
	{"id": "n20", "mesh": "m06", "scale": 333.0, "wide": 1.47, "site": Vector2(-8303.2, -19661.1), "yaw": 4.99}, # ~645 m G
	{"id": "n21", "mesh": "m06", "scale": 300.0, "wide": 1.58, "site": Vector2(-7842.5, -8070.5), "yaw": 3.51}, # ~581 m G
	{"id": "n22", "mesh": "m07", "scale": 559.0, "wide": 1.59, "site": Vector2(-8655.2, -10731.0), "yaw": 3.19}, # ~1009 m R
	{"id": "n23", "mesh": "m11", "scale": 403.0, "wide": 1.31, "site": Vector2(-6798.5, -17081.3), "yaw": 6.04, "snow": 0.18}, # ~1072 m S
	{"id": "n24", "mesh": "m09", "scale": 838.0, "wide": 1.33, "site": Vector2(-6160.4, -29464.1), "yaw": 3.11, "snow": 0.29}, # ~1465 m S+
	{"id": "n25", "mesh": "m04", "scale": 524.0, "wide": 1.40, "site": Vector2(-5770.3, -13403.2), "yaw": 0.37}, # ~1016 m R
	{"id": "n26", "mesh": "m08", "scale": 701.0, "wide": 1.34, "site": Vector2(-4990.5, -18869.3), "yaw": 1.41, "snow": 0.25}, # ~1381 m S+
	{"id": "n27", "mesh": "m05", "scale": 300.0, "wide": 1.51, "site": Vector2(-4600.9, -10545.9), "yaw": 6.28}, # ~540 m G
	{"id": "n28", "mesh": "m05", "scale": 302.0, "wide": 1.47, "site": Vector2(-4467.0, -28027.8), "yaw": 4.92}, # ~543 m G
	{"id": "n29", "mesh": "m03", "scale": 502.0, "wide": 1.31, "site": Vector2(-4637.2, -15503.2), "yaw": 0.03, "snow": 0.29}, # ~1396 m S+
	{"id": "n30", "mesh": "m12", "scale": 357.0, "wide": 1.46, "site": Vector2(-3602.9, -30097.6), "yaw": 3.40}, # ~577 m G
	{"id": "n31", "mesh": "m07", "scale": 497.0, "wide": 1.42, "site": Vector2(-4356.7, -10033.7), "yaw": 3.45}, # ~896 m R
	{"id": "n32", "mesh": "m06", "scale": 308.0, "wide": 1.57, "site": Vector2(-3020.1, -27928.7), "yaw": 4.67}, # ~597 m G
	{"id": "n33", "mesh": "m03", "scale": 512.0, "wide": 1.15, "site": Vector2(-3023.3, -25098.1), "yaw": 3.03, "snow": 0.26}, # ~1424 m S+
	{"id": "n34", "mesh": "m03", "scale": 385.0, "wide": 1.36, "site": Vector2(-2669.6, -16106.1), "yaw": 0.20, "snow": 0.17}, # ~1069 m S
	{"id": "n35", "mesh": "m03", "scale": 514.0, "wide": 1.38, "site": Vector2(-2610.1, -19762.6), "yaw": 6.26, "snow": 0.26}, # ~1429 m S+
	{"id": "n36", "mesh": "m03", "scale": 314.0, "wide": 1.50, "site": Vector2(-2311.6, -29811.3), "yaw": 5.00}, # ~874 m R
	{"id": "n37", "mesh": "m05", "scale": 317.0, "wide": 1.53, "site": Vector2(-2020.2, -14486.0), "yaw": 1.57}, # ~571 m G
	{"id": "n38", "mesh": "m03", "scale": 366.0, "wide": 1.32, "site": Vector2(-1163.7, -25088.1), "yaw": 4.39, "mirror": true, "snow": 0.20}, # ~1019 m S
	{"id": "n39", "mesh": "m02", "scale": 425.0, "wide": 1.41, "site": Vector2(-835.3, -30992.0), "yaw": 1.81, "mirror": true, "snow": 0.16}, # ~1080 m S
	{"id": "n40", "mesh": "m12", "scale": 304.0, "wide": 1.55, "site": Vector2(-560.0, -15474.0), "yaw": 4.77, "mirror": true}, # ~492 m G
	{"id": "n41", "mesh": "m02", "scale": 340.0, "wide": 1.15, "site": Vector2(-839.8, -10351.1), "yaw": 4.41, "mirror": true}, # ~863 m R
	{"id": "n42", "mesh": "m08", "scale": 695.0, "wide": 1.32, "site": Vector2(-449.6, -20819.1), "yaw": 1.79, "snow": 0.25}, # ~1370 m S+
	{"id": "n43", "mesh": "m05", "scale": 300.0, "wide": 1.51, "site": Vector2(339.3, -17728.2), "yaw": 0.29}, # ~540 m G
	{"id": "n44", "mesh": "m10", "scale": 411.0, "wide": 1.50, "site": Vector2(-24.5, -27793.5), "yaw": 2.88}, # ~530 m G
	{"id": "n45", "mesh": "m06", "scale": 300.0, "wide": 1.46, "site": Vector2(599.2, -11972.8), "yaw": 5.00}, # ~581 m G
	{"id": "n46", "mesh": "m02", "scale": 552.0, "wide": 1.30, "site": Vector2(834.5, -25519.1), "yaw": 1.53, "mirror": true, "snow": 0.30}, # ~1404 m S+
	{"id": "n47", "mesh": "m02", "scale": 539.0, "wide": 1.36, "site": Vector2(1295.3, -30317.4), "yaw": 1.53, "mirror": true, "snow": 0.25}, # ~1369 m S+
	{"id": "n48", "mesh": "m12", "scale": 372.0, "wide": 1.49, "site": Vector2(1281.4, -16169.8), "yaw": 1.19, "mirror": true}, # ~602 m G
	{"id": "n49", "mesh": "m03", "scale": 496.0, "wide": 1.36, "site": Vector2(2049.9, -21029.8), "yaw": 0.25, "snow": 0.29}, # ~1378 m S+
	{"id": "n50", "mesh": "m10", "scale": 418.0, "wide": 1.15, "site": Vector2(1942.8, -10804.8), "yaw": 2.87}, # ~541 m G
	{"id": "n51", "mesh": "m03", "scale": 499.0, "wide": 1.33, "site": Vector2(2955.0, -25973.0), "yaw": 3.41, "snow": 0.27}, # ~1388 m S+
	{"id": "n52", "mesh": "m02", "scale": 434.0, "wide": 1.32, "site": Vector2(3196.6, -29228.2), "yaw": 2.75, "snow": 0.15}, # ~1103 m S
	{"id": "n53", "mesh": "m11", "scale": 412.0, "wide": 1.34, "site": Vector2(3632.9, -15913.0), "yaw": 2.82, "snow": 0.18}, # ~1096 m S
	{"id": "n54", "mesh": "m07", "scale": 494.0, "wide": 1.15, "site": Vector2(2932.5, -10108.2), "yaw": 3.46}, # ~891 m R
	{"id": "n55", "mesh": "m02", "scale": 548.0, "wide": 1.30, "site": Vector2(4151.0, -20917.7), "yaw": 4.81, "mirror": true, "snow": 0.24}, # ~1392 m S+
	{"id": "n56", "mesh": "m07", "scale": 489.0, "wide": 1.15, "site": Vector2(3361.4, -19001.8), "yaw": 2.76}, # ~881 m R
	{"id": "n57", "mesh": "m03", "scale": 516.0, "wide": 1.31, "site": Vector2(4921.2, -27907.2), "yaw": 4.56, "snow": 0.25}, # ~1436 m S+
	{"id": "n58", "mesh": "m10", "scale": 419.0, "wide": 1.54, "site": Vector2(5283.5, -25072.7), "yaw": 0.27, "mirror": true}, # ~542 m G
	{"id": "n59", "mesh": "m02", "scale": 375.0, "wide": 1.00, "site": Vector2(5591.5, -15230.0), "yaw": 0.06, "mirror": true, "snow": 0.20}, # ~954 m S
	{"id": "n60", "mesh": "m06", "scale": 317.0, "wide": 1.46, "site": Vector2(5627.2, -9735.4), "yaw": 4.55}, # ~614 m G
	{"id": "n61", "mesh": "m09", "scale": 408.0, "wide": 1.00, "site": Vector2(5944.7, -29915.3), "yaw": 0.01, "snow": 0.20}, # ~712 m S
	{"id": "n62", "mesh": "m06", "scale": 316.0, "wide": 1.15, "site": Vector2(6264.1, -22397.3), "yaw": 2.81}, # ~611 m G
	{"id": "n63", "mesh": "m04", "scale": 398.0, "wide": 1.20, "site": Vector2(7090.4, -14571.1), "yaw": 3.13}, # ~771 m R
	{"id": "n64", "mesh": "m02", "scale": 336.0, "wide": 1.41, "site": Vector2(8011.2, -9107.1), "yaw": 4.31, "mirror": true}, # ~854 m R
	{"id": "n65", "mesh": "m10", "scale": 490.0, "wide": 1.15, "site": Vector2(7949.1, -30972.4), "yaw": 2.87}, # ~633 m G
	{"id": "n66", "mesh": "m10", "scale": 343.0, "wide": 1.00, "site": Vector2(8094.8, -21901.5), "yaw": 2.95}, # ~444 m G
	{"id": "n67", "mesh": "m10", "scale": 301.0, "wide": 1.10, "site": Vector2(8638.9, -25515.1), "yaw": 3.09}, # ~389 m G
	{"id": "n68", "mesh": "m08", "scale": 438.0, "wide": 1.20, "site": Vector2(9361.6, -13424.6), "yaw": 1.80, "snow": 0.17}, # ~862 m S
	{"id": "n69", "mesh": "m05", "scale": 313.0, "wide": 1.50, "site": Vector2(9259.9, -8621.6), "yaw": 3.36}, # ~563 m G
	{"id": "n70", "mesh": "m12", "scale": 326.0, "wide": 1.51, "site": Vector2(10254.9, -27702.0), "yaw": 4.63, "mirror": true}, # ~528 m G
	{"id": "n71", "mesh": "m12", "scale": 340.0, "wide": 1.60, "site": Vector2(10465.0, -24155.9), "yaw": 4.34, "mirror": true}, # ~550 m G
	{"id": "n72", "mesh": "m05", "scale": 300.0, "wide": 1.47, "site": Vector2(11164.4, -7136.4), "yaw": 4.71}, # ~540 m G
	{"id": "n73", "mesh": "m07", "scale": 479.0, "wide": 1.42, "site": Vector2(9754.9, -18152.6), "yaw": 3.49}, # ~864 m R
	{"id": "n74", "mesh": "m08", "scale": 560.0, "wide": 1.31, "site": Vector2(11098.9, -31001.5), "yaw": 1.91, "snow": 0.18}, # ~1103 m S
	{"id": "n75", "mesh": "m04", "scale": 471.0, "wide": 1.41, "site": Vector2(11597.4, -12649.3), "yaw": 6.24}, # ~914 m R
	{"id": "n76", "mesh": "m02", "scale": 367.0, "wide": 1.55, "site": Vector2(11567.3, -15693.6), "yaw": 4.55, "mirror": true}, # ~933 m R
	{"id": "n77", "mesh": "m05", "scale": 342.0, "wide": 1.50, "site": Vector2(11348.8, -28082.1), "yaw": 2.99}, # ~616 m G
	{"id": "n78", "mesh": "m05", "scale": 315.0, "wide": 1.15, "site": Vector2(11894.5, -8601.0), "yaw": 4.69}, # ~567 m G
	{"id": "n79", "mesh": "m06", "scale": 300.0, "wide": 1.55, "site": Vector2(11894.9, -23437.1), "yaw": 5.11, "mirror": true}, # ~581 m G
	{"id": "n80", "mesh": "m08", "scale": 740.0, "wide": 1.38, "site": Vector2(12249.1, -20593.4), "yaw": 4.64, "snow": 0.23}, # ~1457 m S+
	{"id": "n81", "mesh": "m06", "scale": 303.0, "wide": 1.56, "site": Vector2(12627.9, -26333.0), "yaw": 3.16}, # ~587 m G
	{"id": "n82", "mesh": "m12", "scale": 312.0, "wide": 1.57, "site": Vector2(13617.6, -28453.6), "yaw": 3.11}, # ~505 m G
	{"id": "n83", "mesh": "m10", "scale": 450.0, "wide": 1.57, "site": Vector2(13333.8, -6149.5), "yaw": 0.26, "mirror": true}, # ~582 m G
	{"id": "n84", "mesh": "m04", "scale": 441.0, "wide": 1.40, "site": Vector2(13989.3, -12231.9), "yaw": 5.94}, # ~855 m R
	{"id": "n85", "mesh": "m11", "scale": 426.0, "wide": 1.35, "site": Vector2(14173.1, -24770.7), "yaw": 1.24, "snow": 0.18}, # ~1134 m S
	{"id": "n86", "mesh": "m02", "scale": 588.0, "wide": 1.35, "site": Vector2(14372.9, -16033.9), "yaw": 0.06, "mirror": true, "snow": 0.25}, # ~1494 m S+
	{"id": "n87", "mesh": "m02", "scale": 425.0, "wide": 1.37, "site": Vector2(14703.6, -27582.1), "yaw": 6.23, "mirror": true, "snow": 0.19}, # ~1081 m S
	{"id": "n88", "mesh": "m03", "scale": 527.0, "wide": 1.33, "site": Vector2(14865.4, -30821.8), "yaw": 2.91, "snow": 0.22}, # ~1466 m S+
	{"id": "n89", "mesh": "m11", "scale": 551.0, "wide": 1.36, "site": Vector2(15463.2, -22217.3), "yaw": 0.30, "snow": 0.24}, # ~1466 m S+
	{"id": "n90", "mesh": "m09", "scale": 507.0, "wide": 1.55, "site": Vector2(15375.8, -6546.0), "yaw": 0.12}, # ~886 m R
	{"id": "n91", "mesh": "m02", "scale": 404.0, "wide": 1.38, "site": Vector2(15800.9, -25329.6), "yaw": 4.53, "mirror": true, "snow": 0.18}, # ~1026 m S
	{"id": "n92", "mesh": "m08", "scale": 540.0, "wide": 1.31, "site": Vector2(16090.0, -12495.0), "yaw": 4.40, "snow": 0.18}, # ~1064 m S
	{"id": "n93", "mesh": "m03", "scale": 368.0, "wide": 1.41, "site": Vector2(16609.3, -16239.9), "yaw": 6.07, "snow": 0.20}, # ~1022 m S
	{"id": "n94", "mesh": "m08", "scale": 701.0, "wide": 1.32, "site": Vector2(16761.2, -18768.5), "yaw": 1.48, "snow": 0.26}, # ~1381 m S+
	{"id": "n95", "mesh": "m06", "scale": 300.0, "wide": 1.45, "site": Vector2(16656.3, -8859.0), "yaw": 4.41}, # ~581 m G
	{"id": "n96", "mesh": "m03", "scale": 365.0, "wide": 1.34, "site": Vector2(17524.8, -26494.7), "yaw": 4.76, "mirror": true, "snow": 0.15}, # ~1016 m S
	{"id": "n97", "mesh": "m12", "scale": 335.0, "wide": 1.51, "site": Vector2(18033.9, -6051.4), "yaw": 4.86, "mirror": true}, # ~543 m G
	{"id": "n98", "mesh": "m09", "scale": 521.0, "wide": 1.45, "site": Vector2(17726.1, -31018.7), "yaw": 6.13}, # ~911 m R
	{"id": "n99", "mesh": "m09", "scale": 841.0, "wide": 1.38, "site": Vector2(17645.4, -23779.2), "yaw": 0.23, "snow": 0.27}, # ~1471 m S+
	{"id": "n100", "mesh": "m11", "scale": 412.0, "wide": 1.34, "site": Vector2(18974.6, -13884.5), "yaw": 3.00, "snow": 0.19}, # ~1095 m S
	{"id": "n101", "mesh": "m11", "scale": 559.0, "wide": 1.38, "site": Vector2(19088.9, -16852.7), "yaw": 3.53, "snow": 0.28}, # ~1488 m S+
	{"id": "n102", "mesh": "m12", "scale": 364.0, "wide": 1.48, "site": Vector2(19526.3, -5788.2), "yaw": 2.77}, # ~590 m G
	{"id": "n103", "mesh": "m03", "scale": 403.0, "wide": 1.41, "site": Vector2(19668.3, -20354.6), "yaw": 0.29, "snow": 0.17}, # ~1120 m S
	{"id": "n104", "mesh": "m03", "scale": 408.0, "wide": 1.31, "site": Vector2(19979.6, -27956.9), "yaw": 4.74, "mirror": true, "snow": 0.16}, # ~1133 m S
	{"id": "n105", "mesh": "m05", "scale": 359.0, "wide": 1.54, "site": Vector2(19928.9, -9197.8), "yaw": 1.18}, # ~646 m G
	{"id": "n106", "mesh": "m08", "scale": 550.0, "wide": 1.31, "site": Vector2(21208.9, -16156.0), "yaw": 1.65, "snow": 0.17}, # ~1083 m S
	{"id": "n107", "mesh": "m08", "scale": 537.0, "wide": 1.39, "site": Vector2(21228.4, -25496.0), "yaw": 1.66, "snow": 0.16}, # ~1058 m S
	{"id": "n108", "mesh": "m02", "scale": 425.0, "wide": 1.35, "site": Vector2(21402.5, -18349.3), "yaw": 6.10, "mirror": true, "snow": 0.17}, # ~1079 m S
	{"id": "n109", "mesh": "m06", "scale": 302.0, "wide": 1.49, "site": Vector2(21671.1, -8495.0), "yaw": 5.10}, # ~585 m G
	{"id": "n110", "mesh": "m05", "scale": 300.0, "wide": 1.54, "site": Vector2(22014.6, -13641.9), "yaw": 6.05}, # ~540 m G
	{"id": "n111", "mesh": "m08", "scale": 570.0, "wide": 1.44, "site": Vector2(21881.7, -21047.1), "yaw": 1.57, "snow": 0.19}, # ~1124 m S
	{"id": "n112", "mesh": "m09", "scale": 786.0, "wide": 1.40, "site": Vector2(21638.2, -29522.7), "yaw": 5.97, "snow": 0.28}, # ~1374 m S+
	{"id": "n113", "mesh": "m05", "scale": 300.0, "wide": 1.58, "site": Vector2(22679.7, -17785.4), "yaw": 1.35}, # ~540 m G
	{"id": "n114", "mesh": "m10", "scale": 381.0, "wide": 1.55, "site": Vector2(22870.8, -24502.5), "yaw": 2.96}, # ~492 m G
	{"id": "n115", "mesh": "m05", "scale": 300.0, "wide": 1.51, "site": Vector2(23431.8, -26285.2), "yaw": 0.05}, # ~540 m G
	{"id": "n116", "mesh": "m07", "scale": 517.0, "wide": 1.40, "site": Vector2(22192.2, -8951.7), "yaw": 3.27}, # ~932 m R
	{"id": "n117", "mesh": "m11", "scale": 548.0, "wide": 1.39, "site": Vector2(24160.0, -20273.3), "yaw": 2.98, "snow": 0.25}, # ~1457 m S+
	{"id": "n118", "mesh": "m06", "scale": 309.0, "wide": 1.52, "site": Vector2(24222.0, -15840.8), "yaw": 6.24, "mirror": true}, # ~598 m G
	{"id": "n119", "mesh": "m08", "scale": 452.0, "wide": 1.50, "site": Vector2(24563.1, -23205.8), "yaw": 1.79}, # ~891 m R
	{"id": "n120", "mesh": "m06", "scale": 333.0, "wide": 1.48, "site": Vector2(24807.5, -27503.0), "yaw": 2.97}, # ~644 m G
	{"id": "n121", "mesh": "m12", "scale": 377.0, "wide": 1.55, "site": Vector2(26115.6, -30977.1), "yaw": 3.44}, # ~610 m G
	{"id": "n122", "mesh": "m10", "scale": 470.0, "wide": 1.59, "site": Vector2(25550.6, -10306.0), "yaw": 3.20}, # ~607 m G
	{"id": "n123", "mesh": "m12", "scale": 300.0, "wide": 1.49, "site": Vector2(26325.6, -24798.8), "yaw": 4.90, "mirror": true}, # ~486 m G
	{"id": "n124", "mesh": "m10", "scale": 405.0, "wide": 1.53, "site": Vector2(25906.6, -16519.7), "yaw": 6.12, "mirror": true}, # ~523 m G
	{"id": "n125", "mesh": "m09", "scale": 592.0, "wide": 1.32, "site": Vector2(25865.1, -19354.5), "yaw": 0.07, "snow": 0.20}, # ~1035 m S
	{"id": "n126", "mesh": "m03", "scale": 364.0, "wide": 1.37, "site": Vector2(26704.9, -22876.8), "yaw": 4.40, "snow": 0.18}, # ~1013 m S
	{"id": "n127", "mesh": "m05", "scale": 312.0, "wide": 1.52, "site": Vector2(26830.7, -27361.7), "yaw": 1.74}, # ~562 m G
	{"id": "n128", "mesh": "m02", "scale": 443.0, "wide": 1.37, "site": Vector2(27538.4, -11619.1), "yaw": 0.13, "mirror": true, "snow": 0.18}, # ~1125 m S
	{"id": "n129", "mesh": "m12", "scale": 306.0, "wide": 1.57, "site": Vector2(28893.5, -31412.8), "yaw": 6.02, "mirror": true}, # ~495 m G
	{"id": "n130", "mesh": "m02", "scale": 401.0, "wide": 1.44, "site": Vector2(28514.6, -24347.7), "yaw": 4.61, "mirror": true, "snow": 0.18}, # ~1019 m S
	{"id": "n131", "mesh": "m08", "scale": 687.0, "wide": 1.32, "site": Vector2(28598.6, -21719.4), "yaw": 4.75, "snow": 0.27}, # ~1353 m S+
	{"id": "n132", "mesh": "m07", "scale": 546.0, "wide": 1.44, "site": Vector2(27515.9, -27918.3), "yaw": 3.05}, # ~985 m R
	{"id": "n133", "mesh": "m02", "scale": 439.0, "wide": 1.30, "site": Vector2(29367.1, -18202.2), "yaw": 1.35, "mirror": true, "snow": 0.17}, # ~1116 m S
	{"id": "n134", "mesh": "m02", "scale": 546.0, "wide": 1.32, "site": Vector2(30463.2, -25010.6), "yaw": 4.64, "mirror": true, "snow": 0.29}, # ~1386 m S+
	{"id": "n135", "mesh": "m06", "scale": 300.0, "wide": 1.52, "site": Vector2(30620.0, -31268.0), "yaw": 5.97, "mirror": true}, # ~581 m G
	{"id": "n136", "mesh": "m12", "scale": 350.0, "wide": 1.46, "site": Vector2(31011.5, -20328.9), "yaw": 1.30, "mirror": true}, # ~566 m G
	# the east ridge (19)
	{"id": "e1", "mesh": "m10", "scale": 321.0, "wide": 1.00, "site": Vector2(26976.1, -999.2), "yaw": 1.32}, # ~414 m G
	{"id": "e2", "mesh": "m05", "scale": 432.0, "wide": 1.45, "site": Vector2(27109.6, 9326.6), "yaw": 1.48}, # ~778 m G
	{"id": "e3", "mesh": "m06", "scale": 431.0, "wide": 1.45, "site": Vector2(27309.1, 14829.2), "yaw": 4.94, "mirror": true}, # ~834 m G
	{"id": "e4", "mesh": "m04", "scale": 461.0, "wide": 1.42, "site": Vector2(27730.8, -14163.4), "yaw": 4.74}, # ~894 m R
	{"id": "e5", "mesh": "m11", "scale": 486.0, "wide": 1.42, "site": Vector2(27975.0, 5975.1), "yaw": 1.71, "snow": 0.20}, # ~1292 m S
	{"id": "e6", "mesh": "m05", "scale": 324.0, "wide": 1.15, "site": Vector2(28754.1, 3036.9), "yaw": 4.63}, # ~583 m G
	{"id": "e7", "mesh": "m05", "scale": 319.0, "wide": 1.56, "site": Vector2(29067.9, -8186.9), "yaw": 6.03}, # ~573 m G
	{"id": "e8", "mesh": "m05", "scale": 345.0, "wide": 1.53, "site": Vector2(28956.3, -1988.3), "yaw": 3.50}, # ~621 m G
	{"id": "e9", "mesh": "m12", "scale": 310.0, "wide": 1.49, "site": Vector2(29646.1, -15012.6), "yaw": 4.98, "mirror": true}, # ~502 m G
	{"id": "e10", "mesh": "m06", "scale": 400.0, "wide": 1.54, "site": Vector2(30016.6, 12029.4), "yaw": 3.01, "mirror": true}, # ~774 m G
	{"id": "e11", "mesh": "m03", "scale": 500.0, "wide": 1.31, "site": Vector2(29616.2, -13413.2), "yaw": 1.29, "snow": 0.24}, # ~1390 m S+
	{"id": "e12", "mesh": "m10", "scale": 394.0, "wide": 1.00, "site": Vector2(29868.8, -1238.7), "yaw": 4.92, "mirror": true}, # ~509 m G
	{"id": "e13", "mesh": "m02", "scale": 637.0, "wide": 1.39, "site": Vector2(29804.4, 14208.8), "yaw": 3.06, "mirror": true, "snow": 0.30}, # ~1620 m S+
	{"id": "e14", "mesh": "m08", "scale": 772.0, "wide": 1.40, "site": Vector2(30024.4, 4567.2), "yaw": 3.22, "snow": 0.26}, # ~1521 m S+
	{"id": "e15", "mesh": "m02", "scale": 361.0, "wide": 1.42, "site": Vector2(30242.4, -10969.7), "yaw": 0.04, "mirror": true}, # ~918 m R
	{"id": "e16", "mesh": "m02", "scale": 341.0, "wide": 1.58, "site": Vector2(30441.3, -3491.0), "yaw": 2.80, "mirror": true}, # ~866 m R
	{"id": "e17", "mesh": "m03", "scale": 478.0, "wide": 1.49, "site": Vector2(30648.8, 8175.1), "yaw": 4.88}, # ~1330 m R
	{"id": "e18", "mesh": "m03", "scale": 359.0, "wide": 1.51, "site": Vector2(30952.3, -8522.4), "yaw": 3.04, "mirror": true}, # ~997 m R
	{"id": "e19", "mesh": "m12", "scale": 327.0, "wide": 1.58, "site": Vector2(31049.0, -15253.2), "yaw": 1.74}, # ~529 m G
	# LAYOUT END
]
## the places kept clear (written with the layout): the ground's lift
## under the mountains (the bake) fades out round them; circles (x, z, r),
## boxes, metres
const KEEP_CIRCLES := [
	Vector3(7680.0, 21760.0, 1024.0), # airfield
	Vector3(23040.0, 16640.0, 1280.0), # transport airfield
	Vector3(3200.0, 10240.0, 1024.0), # capital
	Vector3(-10240.0, 5120.0, 512.0), # harbour
	Vector3(26240.0, -13440.0, 320.0), # Stone Tooth
	Vector3(-6400.0, -24320.0, 320.0), # Citadel
	Vector3(21760.0, -5120.0, 1920.0), # Wolf Ravine
	Vector3(7680.0, -13440.0, 320.0), # factory
	Vector3(1280.0, -8960.0, 1280.0), # Krota
	Vector3(14080.0, -8960.0, 1280.0), # Vels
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
	Rect2(24960.0, 256.0, 7680.0, 1408.0), # river gorge
	Rect2(6720.0, -21120.0, 1920.0, 5120.0), # viaduct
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
