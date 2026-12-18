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
	# the south (115)
	{"id": "s1", "mesh": "m11", "scale": 702.0, "site": Vector2(-12831.0, 34728.9), "yaw": 5.89, "mirror": true}, # ~1868 m
	{"id": "s2", "mesh": "m03", "scale": 438.0, "site": Vector2(-12726.6, 23036.7), "yaw": 4.46, "mirror": true}, # ~1217 m
	{"id": "s3", "mesh": "m07", "scale": 873.0, "site": Vector2(-13776.4, 25286.5), "yaw": 5.91, "mirror": true}, # ~1575 m
	{"id": "s4", "mesh": "m12", "scale": 410.0, "site": Vector2(-11835.4, 18594.5), "yaw": 3.13}, # ~663 m
	{"id": "s5", "mesh": "m08", "scale": 950.0, "site": Vector2(-11960.6, 28885.8), "yaw": 4.88, "mirror": true}, # ~1872 m
	{"id": "s6", "mesh": "m12", "scale": 300.0, "site": Vector2(-11651.6, 13513.8), "yaw": 4.78}, # ~486 m
	{"id": "s7", "mesh": "m12", "scale": 356.0, "site": Vector2(-11561.1, 15644.7), "yaw": 5.11}, # ~576 m
	{"id": "s8", "mesh": "m08", "scale": 950.0, "site": Vector2(-10986.3, 32648.8), "yaw": 1.21, "mirror": true}, # ~1872 m
	{"id": "s9", "mesh": "m03", "scale": 424.0, "site": Vector2(-10854.8, 22312.7), "yaw": 4.66, "mirror": true}, # ~1178 m
	{"id": "s10", "mesh": "m07", "scale": 491.0, "site": Vector2(-11385.1, 20006.3), "yaw": 6.12, "mirror": true}, # ~885 m
	{"id": "s11", "mesh": "m06", "scale": 357.0, "site": Vector2(-10027.7, 17545.7), "yaw": 4.87, "mirror": true}, # ~692 m
	{"id": "s12", "mesh": "m09", "scale": 720.0, "site": Vector2(-10015.7, 24200.1), "yaw": 2.80, "mirror": true}, # ~1259 m
	{"id": "s13", "mesh": "m06", "scale": 300.0, "site": Vector2(-8872.2, 14751.6), "yaw": 4.36, "mirror": true}, # ~581 m
	{"id": "s14", "mesh": "m08", "scale": 484.0, "site": Vector2(-8725.3, 21724.9), "yaw": 1.42, "mirror": true}, # ~954 m
	{"id": "s15", "mesh": "m08", "scale": 798.0, "site": Vector2(-8582.0, 27949.3), "yaw": 1.43, "mirror": true}, # ~1573 m
	{"id": "s16", "mesh": "m04", "scale": 310.0, "site": Vector2(-8342.5, 16862.5), "yaw": 0.01, "mirror": true}, # ~600 m
	{"id": "s17", "mesh": "m03", "scale": 729.0, "site": Vector2(-8266.6, 34016.1), "yaw": 0.29, "mirror": true}, # ~2028 m
	{"id": "s18", "mesh": "m07", "scale": 445.0, "site": Vector2(-8530.6, 19092.1), "yaw": 6.09, "mirror": true}, # ~803 m
	{"id": "s19", "mesh": "m02", "scale": 724.0, "site": Vector2(-7388.3, 30486.9), "yaw": 3.48}, # ~1840 m
	{"id": "s20", "mesh": "m03", "scale": 460.0, "site": Vector2(-6924.5, 22731.2), "yaw": 4.49, "mirror": true}, # ~1279 m
	{"id": "s21", "mesh": "m03", "scale": 510.0, "site": Vector2(-6909.5, 25969.9), "yaw": 4.86, "mirror": true}, # ~1418 m
	{"id": "s22", "mesh": "m10", "scale": 393.0, "site": Vector2(-7043.4, 15170.4), "yaw": 0.17, "mirror": true}, # ~507 m
	{"id": "s23", "mesh": "m02", "scale": 486.0, "site": Vector2(-5933.7, 24246.4), "yaw": 4.50}, # ~1236 m
	{"id": "s24", "mesh": "m05", "scale": 370.0, "site": Vector2(-5886.7, 17799.5), "yaw": 1.79, "mirror": true}, # ~666 m
	{"id": "s25", "mesh": "m07", "scale": 540.0, "site": Vector2(-6444.0, 20784.2), "yaw": 6.12, "mirror": true}, # ~973 m
	{"id": "s26", "mesh": "m08", "scale": 935.0, "site": Vector2(-5202.6, 28614.9), "yaw": 4.59, "mirror": true}, # ~1843 m
	{"id": "s27", "mesh": "m07", "scale": 950.0, "site": Vector2(-6778.1, 34755.9), "yaw": 0.15, "mirror": true}, # ~1713 m
	{"id": "s28", "mesh": "m10", "scale": 412.0, "site": Vector2(-4874.6, 14532.9), "yaw": 6.06, "mirror": true}, # ~532 m
	{"id": "s29", "mesh": "m11", "scale": 417.0, "site": Vector2(-4629.9, 22779.8), "yaw": 6.03, "mirror": true}, # ~1108 m
	{"id": "s30", "mesh": "m03", "scale": 602.0, "site": Vector2(-4321.8, 25846.0), "yaw": 0.24, "mirror": true}, # ~1673 m
	{"id": "s31", "mesh": "m05", "scale": 352.0, "site": Vector2(-4295.3, 16369.1), "yaw": 6.04, "mirror": true}, # ~633 m
	{"id": "s32", "mesh": "m06", "scale": 389.0, "site": Vector2(-4139.9, 18489.5), "yaw": 2.93}, # ~753 m
	{"id": "s33", "mesh": "m04", "scale": 536.0, "site": Vector2(-2970.1, 21156.3), "yaw": 6.15, "mirror": true}, # ~1039 m
	{"id": "s34", "mesh": "m12", "scale": 353.0, "site": Vector2(-2414.9, 14409.8), "yaw": 4.78}, # ~571 m
	{"id": "s35", "mesh": "m12", "scale": 387.0, "site": Vector2(-1436.5, 17361.4), "yaw": 3.19}, # ~626 m
	{"id": "s36", "mesh": "m12", "scale": 340.0, "site": Vector2(-294.2, 15167.1), "yaw": 3.09}, # ~550 m
	{"id": "s37", "mesh": "m07", "scale": 417.0, "site": Vector2(-738.6, 18909.6), "yaw": 6.06, "mirror": true}, # ~753 m
	{"id": "s38", "mesh": "m06", "scale": 339.0, "site": Vector2(236.6, 16673.2), "yaw": 4.87, "mirror": true}, # ~657 m
	{"id": "s39", "mesh": "m02", "scale": 535.0, "site": Vector2(840.5, 24780.2), "yaw": 3.21}, # ~1360 m
	{"id": "s40", "mesh": "m02", "scale": 672.0, "site": Vector2(1545.3, 27649.3), "yaw": 0.35, "mirror": true}, # ~1708 m
	{"id": "s41", "mesh": "m06", "scale": 300.0, "site": Vector2(2014.1, 16828.5), "yaw": 5.07, "mirror": true}, # ~581 m
	{"id": "s42", "mesh": "m09", "scale": 950.0, "site": Vector2(2625.2, 30471.0), "yaw": 0.32, "mirror": true}, # ~1661 m
	{"id": "s43", "mesh": "m05", "scale": 404.0, "site": Vector2(2671.6, 19087.2), "yaw": 3.26, "mirror": true}, # ~728 m
	{"id": "s44", "mesh": "m09", "scale": 950.0, "site": Vector2(2318.6, 34406.9), "yaw": 2.90, "mirror": true}, # ~1661 m
	{"id": "s45", "mesh": "m02", "scale": 551.0, "site": Vector2(3170.5, 25324.9), "yaw": 3.36}, # ~1401 m
	{"id": "s46", "mesh": "m06", "scale": 300.0, "site": Vector2(3541.7, 16228.0), "yaw": 0.30, "mirror": true}, # ~581 m
	{"id": "s47", "mesh": "m12", "scale": 391.0, "site": Vector2(4475.9, 18129.4), "yaw": 3.39}, # ~632 m
	{"id": "s48", "mesh": "m03", "scale": 619.0, "site": Vector2(4747.9, 29152.6), "yaw": 5.95, "mirror": true}, # ~1722 m
	{"id": "s49", "mesh": "m03", "scale": 576.0, "site": Vector2(5072.6, 26808.6), "yaw": 6.11, "mirror": true}, # ~1602 m
	{"id": "s50", "mesh": "m06", "scale": 300.0, "site": Vector2(5256.5, 15660.3), "yaw": 2.92}, # ~581 m
	{"id": "s51", "mesh": "m05", "scale": 340.0, "site": Vector2(6029.7, 17582.3), "yaw": 1.74, "mirror": true}, # ~612 m
	{"id": "s52", "mesh": "m12", "scale": 341.0, "site": Vector2(7346.4, 14902.5), "yaw": 6.17, "mirror": true}, # ~553 m
	{"id": "s53", "mesh": "m07", "scale": 362.0, "site": Vector2(7557.5, 17390.7), "yaw": 0.14, "mirror": true}, # ~653 m
	{"id": "s54", "mesh": "m12", "scale": 327.0, "site": Vector2(8842.9, 13664.6), "yaw": 3.49}, # ~530 m
	{"id": "s55", "mesh": "m12", "scale": 370.0, "site": Vector2(10256.4, 15953.5), "yaw": 4.98}, # ~599 m
	{"id": "s56", "mesh": "m04", "scale": 330.0, "site": Vector2(10721.1, 18256.8), "yaw": 3.36, "mirror": true}, # ~640 m
	{"id": "s57", "mesh": "m08", "scale": 950.0, "site": Vector2(10928.0, 33893.3), "yaw": 4.95, "mirror": true}, # ~1872 m
	{"id": "s58", "mesh": "m02", "scale": 637.0, "site": Vector2(11352.2, 28590.3), "yaw": 1.54}, # ~1618 m
	{"id": "s59", "mesh": "m08", "scale": 812.0, "site": Vector2(11515.8, 25373.9), "yaw": 4.38, "mirror": true}, # ~1600 m
	{"id": "s60", "mesh": "m05", "scale": 300.0, "site": Vector2(11414.8, 14333.8), "yaw": 1.43, "mirror": true}, # ~540 m
	{"id": "s61", "mesh": "m06", "scale": 323.0, "site": Vector2(12173.9, 16864.2), "yaw": 6.21, "mirror": true}, # ~626 m
	{"id": "s62", "mesh": "m11", "scale": 661.0, "site": Vector2(12471.2, 31328.4), "yaw": 1.45, "mirror": true}, # ~1758 m
	{"id": "s63", "mesh": "m05", "scale": 417.0, "site": Vector2(12455.1, 18858.3), "yaw": 0.39, "mirror": true}, # ~751 m
	{"id": "s64", "mesh": "m05", "scale": 300.0, "site": Vector2(13363.6, 13612.7), "yaw": 3.21, "mirror": true}, # ~540 m
	{"id": "s65", "mesh": "m05", "scale": 309.0, "site": Vector2(14040.5, 15196.6), "yaw": 3.39, "mirror": true}, # ~555 m
	{"id": "s66", "mesh": "m03", "scale": 586.0, "site": Vector2(14032.0, 25796.1), "yaw": 5.98, "mirror": true}, # ~1630 m
	{"id": "s67", "mesh": "m06", "scale": 351.0, "site": Vector2(15195.8, 18773.2), "yaw": 3.51}, # ~679 m
	{"id": "s68", "mesh": "m03", "scale": 726.0, "site": Vector2(15461.3, 31258.9), "yaw": 4.61, "mirror": true}, # ~2017 m
	{"id": "s69", "mesh": "m12", "scale": 349.0, "site": Vector2(15684.4, 13458.3), "yaw": 4.48}, # ~565 m
	{"id": "s70", "mesh": "m02", "scale": 753.0, "site": Vector2(15849.5, 34748.3), "yaw": 1.68}, # ~1914 m
	{"id": "s71", "mesh": "m05", "scale": 325.0, "site": Vector2(15898.0, 16443.7), "yaw": 4.67, "mirror": true}, # ~585 m
	{"id": "s72", "mesh": "m03", "scale": 669.0, "site": Vector2(16304.5, 28472.2), "yaw": 5.99, "mirror": true}, # ~1861 m
	{"id": "s73", "mesh": "m08", "scale": 756.0, "site": Vector2(17062.4, 25154.6), "yaw": 4.63, "mirror": true}, # ~1490 m
	{"id": "s74", "mesh": "m06", "scale": 300.0, "site": Vector2(16914.8, 15436.9), "yaw": 3.20}, # ~581 m
	{"id": "s75", "mesh": "m08", "scale": 417.0, "site": Vector2(17304.3, 20205.9), "yaw": 4.76, "mirror": true}, # ~821 m
	{"id": "s76", "mesh": "m05", "scale": 300.0, "site": Vector2(17527.8, 13800.4), "yaw": 3.22, "mirror": true}, # ~540 m
	{"id": "s77", "mesh": "m04", "scale": 330.0, "site": Vector2(17352.5, 17753.1), "yaw": 0.12, "mirror": true}, # ~640 m
	{"id": "s78", "mesh": "m11", "scale": 437.0, "site": Vector2(17439.7, 22638.1), "yaw": 3.30, "mirror": true}, # ~1162 m
	{"id": "s79", "mesh": "m12", "scale": 446.0, "site": Vector2(19480.3, 19032.4), "yaw": 6.24, "mirror": true}, # ~722 m
	{"id": "s80", "mesh": "m04", "scale": 506.0, "site": Vector2(19357.5, 21699.9), "yaw": 3.20, "mirror": true}, # ~982 m
	{"id": "s81", "mesh": "m06", "scale": 300.0, "site": Vector2(19229.2, 16550.4), "yaw": 0.30, "mirror": true}, # ~581 m
	{"id": "s82", "mesh": "m06", "scale": 300.0, "site": Vector2(19857.8, 14255.7), "yaw": 4.59}, # ~581 m
	{"id": "s83", "mesh": "m02", "scale": 348.0, "site": Vector2(20889.0, 20480.3), "yaw": 1.86}, # ~884 m
	{"id": "s84", "mesh": "m03", "scale": 529.0, "site": Vector2(22281.0, 25712.7), "yaw": 6.06, "mirror": true}, # ~1472 m
	{"id": "s85", "mesh": "m03", "scale": 605.0, "site": Vector2(22594.3, 28169.4), "yaw": 5.06, "mirror": true}, # ~1683 m
	{"id": "s86", "mesh": "m08", "scale": 950.0, "site": Vector2(23222.5, 30839.0), "yaw": 4.67, "mirror": true}, # ~1872 m
	{"id": "s87", "mesh": "m09", "scale": 950.0, "site": Vector2(23127.6, 34967.7), "yaw": 3.38, "mirror": true}, # ~1661 m
	{"id": "s88", "mesh": "m08", "scale": 834.0, "site": Vector2(24764.1, 26383.0), "yaw": 4.55, "mirror": true}, # ~1643 m
	{"id": "s89", "mesh": "m09", "scale": 568.0, "site": Vector2(25255.6, 21906.7), "yaw": 2.99, "mirror": true}, # ~994 m
	{"id": "s90", "mesh": "m06", "scale": 413.0, "site": Vector2(25680.7, 19593.6), "yaw": 4.65}, # ~800 m
	{"id": "s91", "mesh": "m03", "scale": 704.0, "site": Vector2(26077.5, 28966.7), "yaw": 4.47, "mirror": true}, # ~1957 m
	{"id": "s92", "mesh": "m02", "scale": 771.0, "site": Vector2(26776.0, 33727.6), "yaw": 0.35, "mirror": true}, # ~1958 m
	{"id": "s93", "mesh": "m12", "scale": 358.0, "site": Vector2(27219.5, 17225.8), "yaw": 2.85}, # ~579 m
	{"id": "s94", "mesh": "m04", "scale": 589.0, "site": Vector2(27137.8, 23415.2), "yaw": 0.07, "mirror": true}, # ~1141 m
	{"id": "s95", "mesh": "m03", "scale": 496.0, "site": Vector2(27409.6, 25898.3), "yaw": 5.91, "mirror": true}, # ~1378 m
	{"id": "s96", "mesh": "m12", "scale": 331.0, "site": Vector2(28093.9, 14768.8), "yaw": 0.10, "mirror": true}, # ~536 m
	{"id": "s97", "mesh": "m05", "scale": 420.0, "site": Vector2(28021.4, 18544.8), "yaw": 5.99, "mirror": true}, # ~755 m
	{"id": "s98", "mesh": "m04", "scale": 554.0, "site": Vector2(28569.6, 21448.2), "yaw": 6.10, "mirror": true}, # ~1074 m
	{"id": "s99", "mesh": "m11", "scale": 664.0, "site": Vector2(29301.9, 30476.8), "yaw": 1.76, "mirror": true}, # ~1767 m
	{"id": "s100", "mesh": "m11", "scale": 651.0, "site": Vector2(29405.7, 27787.5), "yaw": 3.30, "mirror": true}, # ~1731 m
	{"id": "s101", "mesh": "m08", "scale": 661.0, "site": Vector2(29793.2, 25110.7), "yaw": 1.91, "mirror": true}, # ~1303 m
	{"id": "s102", "mesh": "m07", "scale": 950.0, "site": Vector2(28047.5, 34908.7), "yaw": 0.03, "mirror": true}, # ~1713 m
	{"id": "s103", "mesh": "m04", "scale": 349.0, "site": Vector2(30022.5, 17334.4), "yaw": 3.36, "mirror": true}, # ~677 m
	{"id": "s104", "mesh": "m02", "scale": 512.0, "site": Vector2(30714.9, 22942.2), "yaw": 3.36}, # ~1301 m
	{"id": "s105", "mesh": "m04", "scale": 468.0, "site": Vector2(31688.8, 20681.1), "yaw": 2.78, "mirror": true}, # ~907 m
	{"id": "s106", "mesh": "m02", "scale": 648.0, "site": Vector2(31741.7, 29083.8), "yaw": 1.86}, # ~1647 m
	{"id": "s107", "mesh": "m03", "scale": 616.0, "site": Vector2(31770.7, 26526.6), "yaw": 0.20, "mirror": true}, # ~1713 m
	{"id": "s108", "mesh": "m07", "scale": 412.0, "site": Vector2(31431.1, 17883.7), "yaw": 5.99, "mirror": true}, # ~742 m
	{"id": "s109", "mesh": "m07", "scale": 950.0, "site": Vector2(30983.2, 31608.3), "yaw": 5.93, "mirror": true}, # ~1713 m
	{"id": "s110", "mesh": "m04", "scale": 538.0, "site": Vector2(33750.9, 21853.7), "yaw": 3.39, "mirror": true}, # ~1044 m
	{"id": "s111", "mesh": "m08", "scale": 727.0, "site": Vector2(33894.0, 24164.5), "yaw": 5.03, "mirror": true}, # ~1433 m
	{"id": "s112", "mesh": "m06", "scale": 301.0, "site": Vector2(34056.0, 17112.7), "yaw": 5.94, "mirror": true}, # ~582 m
	{"id": "s113", "mesh": "m02", "scale": 569.0, "site": Vector2(34416.0, 26562.0), "yaw": 1.76}, # ~1446 m
	{"id": "s114", "mesh": "m02", "scale": 726.0, "site": Vector2(34498.5, 29175.8), "yaw": 2.89}, # ~1844 m
	{"id": "s115", "mesh": "m05", "scale": 462.0, "site": Vector2(34159.8, 19237.9), "yaw": 0.13, "mirror": true}, # ~832 m
	# the north (115)
	{"id": "n1", "mesh": "m09", "scale": 950.0, "site": Vector2(-13281.7, -31420.5), "yaw": 6.00}, # ~1661 m
	{"id": "n2", "mesh": "m06", "scale": 314.0, "site": Vector2(-12911.0, -16216.2), "yaw": 6.15, "mirror": true}, # ~608 m
	{"id": "n3", "mesh": "m06", "scale": 376.0, "site": Vector2(-12798.9, -18266.1), "yaw": 0.12, "mirror": true}, # ~728 m
	{"id": "n4", "mesh": "m03", "scale": 665.0, "site": Vector2(-11596.3, -28297.3), "yaw": 4.54}, # ~1850 m
	{"id": "n5", "mesh": "m04", "scale": 429.0, "site": Vector2(-11679.7, -20429.5), "yaw": 2.97}, # ~832 m
	{"id": "n6", "mesh": "m04", "scale": 896.0, "site": Vector2(-10691.8, -34312.4), "yaw": 2.88}, # ~1738 m
	{"id": "n7", "mesh": "m04", "scale": 303.0, "site": Vector2(-9910.9, -16959.7), "yaw": 0.08}, # ~586 m
	{"id": "n8", "mesh": "m03", "scale": 704.0, "site": Vector2(-9711.8, -30871.3), "yaw": 4.62}, # ~1956 m
	{"id": "n9", "mesh": "m11", "scale": 393.0, "site": Vector2(-9486.9, -21405.0), "yaw": 6.25}, # ~1045 m
	{"id": "n10", "mesh": "m06", "scale": 361.0, "site": Vector2(-9618.6, -18837.9), "yaw": 3.14}, # ~699 m
	{"id": "n11", "mesh": "m03", "scale": 302.0, "site": Vector2(-8160.9, -20227.7), "yaw": 4.68, "mirror": true}, # ~840 m
	{"id": "n12", "mesh": "m08", "scale": 797.0, "site": Vector2(-8008.5, -28352.2), "yaw": 1.28}, # ~1571 m
	{"id": "n13", "mesh": "m12", "scale": 366.0, "site": Vector2(-7455.2, -16415.8), "yaw": 3.29}, # ~592 m
	{"id": "n14", "mesh": "m06", "scale": 356.0, "site": Vector2(-6601.4, -18585.1), "yaw": 4.40, "mirror": true}, # ~690 m
	{"id": "n15", "mesh": "m04", "scale": 950.0, "site": Vector2(-6534.2, -33843.5), "yaw": 3.29}, # ~1843 m
	{"id": "n16", "mesh": "m08", "scale": 950.0, "site": Vector2(-6048.2, -30329.1), "yaw": 4.89}, # ~1872 m
	{"id": "n17", "mesh": "m12", "scale": 326.0, "site": Vector2(-5979.3, -16535.2), "yaw": 1.53, "mirror": true}, # ~528 m
	{"id": "n18", "mesh": "m07", "scale": 501.0, "site": Vector2(-6280.0, -21328.9), "yaw": 2.75}, # ~903 m
	{"id": "n19", "mesh": "m05", "scale": 431.0, "site": Vector2(-4846.9, -18404.7), "yaw": 3.28}, # ~775 m
	{"id": "n20", "mesh": "m06", "scale": 316.0, "site": Vector2(-4299.0, -16489.5), "yaw": 0.04, "mirror": true}, # ~612 m
	{"id": "n21", "mesh": "m08", "scale": 950.0, "site": Vector2(-3070.0, -31479.1), "yaw": 4.42}, # ~1872 m
	{"id": "n22", "mesh": "m08", "scale": 660.0, "site": Vector2(-2521.4, -23092.8), "yaw": 1.82}, # ~1300 m
	{"id": "n23", "mesh": "m07", "scale": 509.0, "site": Vector2(-3180.4, -20395.8), "yaw": 3.28}, # ~918 m
	{"id": "n24", "mesh": "m12", "scale": 432.0, "site": Vector2(-1465.7, -17756.1), "yaw": 5.90, "mirror": true}, # ~700 m
	{"id": "n25", "mesh": "m08", "scale": 696.0, "site": Vector2(-1717.6, -25181.9), "yaw": 4.98}, # ~1371 m
	{"id": "n26", "mesh": "m04", "scale": 858.0, "site": Vector2(-1631.7, -28151.2), "yaw": 3.25}, # ~1664 m
	{"id": "n27", "mesh": "m05", "scale": 311.0, "site": Vector2(-160.6, -15856.5), "yaw": 5.04}, # ~560 m
	{"id": "n28", "mesh": "m11", "scale": 733.0, "site": Vector2(-231.1, -33604.0), "yaw": 3.53}, # ~1950 m
	{"id": "n29", "mesh": "m06", "scale": 397.0, "site": Vector2(197.9, -19325.6), "yaw": 4.32}, # ~770 m
	{"id": "n30", "mesh": "m08", "scale": 759.0, "site": Vector2(632.1, -24480.5), "yaw": 1.33}, # ~1495 m
	{"id": "n31", "mesh": "m09", "scale": 581.0, "site": Vector2(977.0, -22003.8), "yaw": 3.18}, # ~1016 m
	{"id": "n32", "mesh": "m03", "scale": 688.0, "site": Vector2(1061.4, -31198.6), "yaw": 0.25}, # ~1912 m
	{"id": "n33", "mesh": "m06", "scale": 355.0, "site": Vector2(1185.6, -17272.0), "yaw": 4.54}, # ~688 m
	{"id": "n34", "mesh": "m02", "scale": 640.0, "site": Vector2(2085.4, -28709.7), "yaw": 5.91, "mirror": true}, # ~1626 m
	{"id": "n35", "mesh": "m11", "scale": 585.0, "site": Vector2(2414.2, -26329.9), "yaw": 1.74}, # ~1556 m
	{"id": "n36", "mesh": "m07", "scale": 515.0, "site": Vector2(1604.1, -20439.6), "yaw": 3.35}, # ~928 m
	{"id": "n37", "mesh": "m08", "scale": 625.0, "site": Vector2(3263.5, -23762.7), "yaw": 4.32}, # ~1232 m
	{"id": "n38", "mesh": "m12", "scale": 366.0, "site": Vector2(3876.9, -16984.8), "yaw": 0.31, "mirror": true}, # ~592 m
	{"id": "n39", "mesh": "m02", "scale": 738.0, "site": Vector2(3875.6, -33433.7), "yaw": 4.43, "mirror": true}, # ~1876 m
	{"id": "n40", "mesh": "m03", "scale": 541.0, "site": Vector2(4386.7, -25673.2), "yaw": 3.44}, # ~1505 m
	{"id": "n41", "mesh": "m04", "scale": 378.0, "site": Vector2(4540.4, -18933.4), "yaw": 0.32}, # ~732 m
	{"id": "n42", "mesh": "m02", "scale": 692.0, "site": Vector2(4483.1, -30573.3), "yaw": 4.36, "mirror": true}, # ~1758 m
	{"id": "n43", "mesh": "m11", "scale": 673.0, "site": Vector2(4638.6, -28036.7), "yaw": 0.15}, # ~1790 m
	{"id": "n44", "mesh": "m09", "scale": 560.0, "site": Vector2(4615.8, -22008.8), "yaw": 6.15}, # ~980 m
	{"id": "n45", "mesh": "m06", "scale": 300.0, "site": Vector2(5274.1, -17150.4), "yaw": 2.76}, # ~581 m
	{"id": "n46", "mesh": "m12", "scale": 434.0, "site": Vector2(9806.4, -19025.8), "yaw": 1.69, "mirror": true}, # ~702 m
	{"id": "n47", "mesh": "m11", "scale": 332.0, "site": Vector2(10415.5, -20843.4), "yaw": 1.88}, # ~884 m
	{"id": "n48", "mesh": "m05", "scale": 331.0, "site": Vector2(10371.3, -16748.1), "yaw": 3.09}, # ~596 m
	{"id": "n49", "mesh": "m03", "scale": 456.0, "site": Vector2(10789.7, -24234.6), "yaw": 4.76}, # ~1268 m
	{"id": "n50", "mesh": "m02", "scale": 713.0, "site": Vector2(10900.9, -31615.9), "yaw": 1.95, "mirror": true}, # ~1812 m
	{"id": "n51", "mesh": "m04", "scale": 528.0, "site": Vector2(11621.7, -22318.1), "yaw": 3.25}, # ~1024 m
	{"id": "n52", "mesh": "m03", "scale": 659.0, "site": Vector2(11858.2, -28594.2), "yaw": 4.44}, # ~1833 m
	{"id": "n53", "mesh": "m08", "scale": 721.0, "site": Vector2(12298.6, -25745.0), "yaw": 4.60}, # ~1421 m
	{"id": "n54", "mesh": "m12", "scale": 366.0, "site": Vector2(12588.8, -16287.3), "yaw": 0.36, "mirror": true}, # ~593 m
	{"id": "n55", "mesh": "m07", "scale": 380.0, "site": Vector2(11922.1, -18393.7), "yaw": 3.12}, # ~685 m
	{"id": "n56", "mesh": "m03", "scale": 361.0, "site": Vector2(12849.4, -20443.2), "yaw": 0.18}, # ~1003 m
	{"id": "n57", "mesh": "m03", "scale": 649.0, "site": Vector2(13505.1, -33995.7), "yaw": 4.54}, # ~1803 m
	{"id": "n58", "mesh": "m08", "scale": 640.0, "site": Vector2(13904.9, -23525.4), "yaw": 4.74}, # ~1260 m
	{"id": "n59", "mesh": "m11", "scale": 747.0, "site": Vector2(14450.6, -29808.3), "yaw": 6.15}, # ~1986 m
	{"id": "n60", "mesh": "m05", "scale": 339.0, "site": Vector2(14492.5, -17084.2), "yaw": 3.16}, # ~610 m
	{"id": "n61", "mesh": "m04", "scale": 497.0, "site": Vector2(14827.6, -20777.6), "yaw": 3.45}, # ~964 m
	{"id": "n62", "mesh": "m03", "scale": 608.0, "site": Vector2(15581.4, -27130.4), "yaw": 3.44}, # ~1692 m
	{"id": "n63", "mesh": "m08", "scale": 658.0, "site": Vector2(16212.5, -25011.4), "yaw": 1.42}, # ~1296 m
	{"id": "n64", "mesh": "m06", "scale": 300.0, "site": Vector2(16071.3, -16250.5), "yaw": 0.33, "mirror": true}, # ~581 m
	{"id": "n65", "mesh": "m08", "scale": 950.0, "site": Vector2(16493.5, -31750.8), "yaw": 4.81}, # ~1872 m
	{"id": "n66", "mesh": "m05", "scale": 401.0, "site": Vector2(16278.8, -18788.9), "yaw": 3.35}, # ~722 m
	{"id": "n67", "mesh": "m09", "scale": 654.0, "site": Vector2(17469.7, -22693.1), "yaw": 2.82}, # ~1144 m
	{"id": "n68", "mesh": "m02", "scale": 659.0, "site": Vector2(17865.5, -29237.2), "yaw": 6.09, "mirror": true}, # ~1675 m
	{"id": "n69", "mesh": "m04", "scale": 348.0, "site": Vector2(18667.8, -17418.5), "yaw": 0.09}, # ~675 m
	{"id": "n70", "mesh": "m02", "scale": 634.0, "site": Vector2(18670.4, -26959.9), "yaw": 3.33}, # ~1612 m
	{"id": "n71", "mesh": "m02", "scale": 388.0, "site": Vector2(18852.0, -20427.0), "yaw": 2.94}, # ~986 m
	{"id": "n72", "mesh": "m03", "scale": 658.0, "site": Vector2(19389.7, -33401.6), "yaw": 6.28}, # ~1830 m
	{"id": "n73", "mesh": "m11", "scale": 501.0, "site": Vector2(19538.8, -24164.0), "yaw": 1.51}, # ~1334 m
	{"id": "n74", "mesh": "m11", "scale": 600.0, "site": Vector2(20133.2, -28601.9), "yaw": 1.56}, # ~1595 m
	{"id": "n75", "mesh": "m12", "scale": 485.0, "site": Vector2(20909.5, -18689.1), "yaw": 3.52}, # ~784 m
	{"id": "n76", "mesh": "m03", "scale": 418.0, "site": Vector2(20556.1, -22116.4), "yaw": 4.75}, # ~1161 m
	{"id": "n77", "mesh": "m05", "scale": 308.0, "site": Vector2(20728.2, -16316.9), "yaw": 4.61}, # ~554 m
	{"id": "n78", "mesh": "m03", "scale": 615.0, "site": Vector2(20788.4, -31300.3), "yaw": 4.72}, # ~1709 m
	{"id": "n79", "mesh": "m07", "scale": 775.0, "site": Vector2(19670.0, -25645.8), "yaw": 3.31}, # ~1397 m
	{"id": "n80", "mesh": "m11", "scale": 367.0, "site": Vector2(21722.7, -20922.4), "yaw": 2.84}, # ~975 m
	{"id": "n81", "mesh": "m03", "scale": 423.0, "site": Vector2(22155.5, -22727.6), "yaw": 4.98, "mirror": true}, # ~1175 m
	{"id": "n82", "mesh": "m05", "scale": 319.0, "site": Vector2(22562.0, -15984.7), "yaw": 4.39}, # ~574 m
	{"id": "n83", "mesh": "m08", "scale": 943.0, "site": Vector2(22566.8, -34283.6), "yaw": 1.28}, # ~1857 m
	{"id": "n84", "mesh": "m02", "scale": 628.0, "site": Vector2(22682.9, -27910.8), "yaw": 4.85, "mirror": true}, # ~1596 m
	{"id": "n85", "mesh": "m03", "scale": 473.0, "site": Vector2(23142.8, -24618.0), "yaw": 2.93}, # ~1316 m
	{"id": "n86", "mesh": "m05", "scale": 364.0, "site": Vector2(23639.1, -17707.1), "yaw": 4.48}, # ~654 m
	{"id": "n87", "mesh": "m02", "scale": 321.0, "site": Vector2(23733.0, -20010.1), "yaw": 0.30, "mirror": true}, # ~815 m
	{"id": "n88", "mesh": "m05", "scale": 619.0, "site": Vector2(24749.6, -22088.9), "yaw": 4.77}, # ~1115 m
	{"id": "n89", "mesh": "m02", "scale": 718.0, "site": Vector2(24842.3, -30454.3), "yaw": 3.53}, # ~1825 m
	{"id": "n90", "mesh": "m08", "scale": 768.0, "site": Vector2(25108.8, -26355.2), "yaw": 1.46}, # ~1513 m
	{"id": "n91", "mesh": "m12", "scale": 392.0, "site": Vector2(25433.0, -18427.1), "yaw": 1.57, "mirror": true}, # ~635 m
	{"id": "n92", "mesh": "m02", "scale": 365.0, "site": Vector2(25684.5, -20302.1), "yaw": 5.09, "mirror": true}, # ~928 m
	{"id": "n93", "mesh": "m11", "scale": 731.0, "site": Vector2(25940.2, -34380.1), "yaw": 3.34}, # ~1946 m
	{"id": "n94", "mesh": "m03", "scale": 444.0, "site": Vector2(26137.5, -23878.0), "yaw": 2.81}, # ~1236 m
	{"id": "n95", "mesh": "m03", "scale": 590.0, "site": Vector2(26612.1, -28424.7), "yaw": 4.86}, # ~1641 m
	{"id": "n96", "mesh": "m04", "scale": 530.0, "site": Vector2(27187.1, -22058.7), "yaw": 3.50}, # ~1027 m
	{"id": "n97", "mesh": "m02", "scale": 706.0, "site": Vector2(27387.7, -31732.7), "yaw": 5.98, "mirror": true}, # ~1795 m
	{"id": "n98", "mesh": "m12", "scale": 508.0, "site": Vector2(28484.1, -19417.9), "yaw": 4.74, "mirror": true}, # ~822 m
	{"id": "n99", "mesh": "m02", "scale": 533.0, "site": Vector2(28381.7, -25546.5), "yaw": 3.04}, # ~1354 m
	{"id": "n100", "mesh": "m06", "scale": 343.0, "site": Vector2(28307.9, -17281.4), "yaw": 2.90}, # ~664 m
	{"id": "n101", "mesh": "m03", "scale": 567.0, "site": Vector2(29188.7, -27728.5), "yaw": 3.38}, # ~1575 m
	{"id": "n102", "mesh": "m07", "scale": 719.0, "site": Vector2(28111.3, -22964.5), "yaw": 3.49}, # ~1296 m
	{"id": "n103", "mesh": "m02", "scale": 699.0, "site": Vector2(29701.4, -30458.7), "yaw": 1.50, "mirror": true}, # ~1776 m
	{"id": "n104", "mesh": "m05", "scale": 371.0, "site": Vector2(30411.8, -18260.3), "yaw": 4.63}, # ~668 m
	{"id": "n105", "mesh": "m11", "scale": 557.0, "site": Vector2(30693.9, -26180.5), "yaw": 6.03}, # ~1481 m
	{"id": "n106", "mesh": "m08", "scale": 519.0, "site": Vector2(30958.5, -20562.9), "yaw": 5.08}, # ~1022 m
	{"id": "n107", "mesh": "m09", "scale": 950.0, "site": Vector2(30689.1, -33485.5), "yaw": 6.20}, # ~1661 m
	{"id": "n108", "mesh": "m03", "scale": 398.0, "site": Vector2(31981.3, -22669.7), "yaw": 4.32, "mirror": true}, # ~1106 m
	{"id": "n109", "mesh": "m08", "scale": 931.0, "site": Vector2(31963.0, -28548.9), "yaw": 4.64}, # ~1834 m
	{"id": "n110", "mesh": "m11", "scale": 515.0, "site": Vector2(32010.1, -24480.1), "yaw": 1.78}, # ~1370 m
	{"id": "n111", "mesh": "m06", "scale": 384.0, "site": Vector2(32837.9, -18829.0), "yaw": 0.30, "mirror": true}, # ~743 m
	{"id": "n112", "mesh": "m08", "scale": 529.0, "site": Vector2(33715.4, -21598.7), "yaw": 1.92}, # ~1042 m
	{"id": "n113", "mesh": "m08", "scale": 594.0, "site": Vector2(33996.5, -23414.8), "yaw": 4.32}, # ~1170 m
	{"id": "n114", "mesh": "m08", "scale": 950.0, "site": Vector2(34071.7, -31476.0), "yaw": 1.61}, # ~1872 m
	{"id": "n115", "mesh": "m02", "scale": 665.0, "site": Vector2(34318.1, -26083.2), "yaw": 4.94, "mirror": true}, # ~1690 m
	# the east ridge (39)
	{"id": "e1", "mesh": "m05", "scale": 317.0, "site": Vector2(24677.1, 8124.5), "yaw": 0.22}, # ~570 m
	{"id": "e2", "mesh": "m12", "scale": 300.0, "site": Vector2(24966.0, -3418.1), "yaw": 4.71, "mirror": true}, # ~486 m
	{"id": "e3", "mesh": "m05", "scale": 300.0, "site": Vector2(25279.2, -6193.2), "yaw": 5.97}, # ~540 m
	{"id": "e4", "mesh": "m06", "scale": 376.0, "site": Vector2(25403.0, 10689.9), "yaw": 4.82, "mirror": true}, # ~729 m
	{"id": "e5", "mesh": "m05", "scale": 382.0, "site": Vector2(25796.8, -8083.6), "yaw": 6.02}, # ~687 m
	{"id": "e6", "mesh": "m10", "scale": 410.0, "site": Vector2(25617.2, 4014.0), "yaw": 1.67}, # ~529 m
	{"id": "e7", "mesh": "m10", "scale": 542.0, "site": Vector2(25788.6, 13204.1), "yaw": 5.01, "mirror": true}, # ~701 m
	{"id": "e8", "mesh": "m12", "scale": 364.0, "site": Vector2(26222.1, 6416.4), "yaw": 4.78, "mirror": true}, # ~590 m
	{"id": "e9", "mesh": "m05", "scale": 387.0, "site": Vector2(26267.3, 8525.6), "yaw": 3.32}, # ~696 m
	{"id": "e10", "mesh": "m05", "scale": 353.0, "site": Vector2(26506.5, -5138.8), "yaw": 1.25}, # ~636 m
	{"id": "e11", "mesh": "m11", "scale": 322.0, "site": Vector2(27089.2, -9422.8), "yaw": 6.04}, # ~857 m
	{"id": "e12", "mesh": "m12", "scale": 491.0, "site": Vector2(27581.8, -6474.7), "yaw": 3.46, "mirror": true}, # ~795 m
	{"id": "e13", "mesh": "m05", "scale": 392.0, "site": Vector2(28011.6, 5157.2), "yaw": 4.63}, # ~706 m
	{"id": "e14", "mesh": "m06", "scale": 555.0, "site": Vector2(28141.8, 9931.3), "yaw": 4.83, "mirror": true}, # ~1076 m
	{"id": "e15", "mesh": "m02", "scale": 456.0, "site": Vector2(28553.6, 12471.9), "yaw": 4.60, "mirror": true}, # ~1158 m
	{"id": "e16", "mesh": "m05", "scale": 425.0, "site": Vector2(29052.2, -4308.8), "yaw": 6.14}, # ~764 m
	{"id": "e17", "mesh": "m02", "scale": 455.0, "site": Vector2(28928.0, -8781.1), "yaw": 4.98, "mirror": true}, # ~1156 m
	{"id": "e18", "mesh": "m09", "scale": 636.0, "site": Vector2(29107.5, 7934.4), "yaw": 5.00}, # ~1112 m
	{"id": "e19", "mesh": "m03", "scale": 355.0, "site": Vector2(29415.7, 6342.7), "yaw": 4.53}, # ~987 m
	{"id": "e20", "mesh": "m11", "scale": 311.0, "site": Vector2(29648.4, 4242.3), "yaw": 4.43}, # ~828 m
	{"id": "e21", "mesh": "m03", "scale": 381.0, "site": Vector2(30116.6, -6401.0), "yaw": 4.80}, # ~1060 m
	{"id": "e22", "mesh": "m03", "scale": 484.0, "site": Vector2(30249.8, 10346.6), "yaw": 1.91}, # ~1345 m
	{"id": "e23", "mesh": "m11", "scale": 580.0, "site": Vector2(30339.0, -10888.0), "yaw": 6.08}, # ~1542 m
	{"id": "e24", "mesh": "m02", "scale": 418.0, "site": Vector2(30994.6, -4574.6), "yaw": 6.02, "mirror": true}, # ~1062 m
	{"id": "e25", "mesh": "m09", "scale": 949.0, "site": Vector2(31283.8, 12683.8), "yaw": 4.75}, # ~1659 m
	{"id": "e26", "mesh": "m07", "scale": 618.0, "site": Vector2(31615.1, 4607.4), "yaw": 1.35}, # ~1115 m
	{"id": "e27", "mesh": "m02", "scale": 622.0, "site": Vector2(31276.8, -8378.4), "yaw": 2.96, "mirror": true}, # ~1581 m
	{"id": "e28", "mesh": "m02", "scale": 557.0, "site": Vector2(31618.2, -15512.2), "yaw": 6.02, "mirror": true}, # ~1416 m
	{"id": "e29", "mesh": "m04", "scale": 790.0, "site": Vector2(31940.3, 8287.4), "yaw": 1.26}, # ~1533 m
	{"id": "e30", "mesh": "m03", "scale": 613.0, "site": Vector2(31978.3, -12853.9), "yaw": 3.11}, # ~1704 m
	{"id": "e31", "mesh": "m03", "scale": 482.0, "site": Vector2(32351.0, -5742.2), "yaw": 3.38}, # ~1340 m
	{"id": "e32", "mesh": "m02", "scale": 672.0, "site": Vector2(32695.6, -10519.8), "yaw": 2.84, "mirror": true}, # ~1708 m
	{"id": "e33", "mesh": "m02", "scale": 442.0, "site": Vector2(33235.1, 4909.7), "yaw": 2.75, "mirror": true}, # ~1124 m
	{"id": "e34", "mesh": "m11", "scale": 556.0, "site": Vector2(34024.6, 10131.1), "yaw": 1.19}, # ~1478 m
	{"id": "e35", "mesh": "m02", "scale": 561.0, "site": Vector2(34271.6, 6750.8), "yaw": 2.79, "mirror": true}, # ~1426 m
	{"id": "e36", "mesh": "m03", "scale": 386.0, "site": Vector2(34381.1, -3960.2), "yaw": 3.35, "mirror": true}, # ~1073 m
	{"id": "e37", "mesh": "m07", "scale": 870.0, "site": Vector2(34115.9, -9359.5), "yaw": 1.75}, # ~1570 m
	{"id": "e38", "mesh": "m09", "scale": 862.0, "site": Vector2(34318.4, -13777.7), "yaw": 1.58}, # ~1507 m
	{"id": "e39", "mesh": "m04", "scale": 757.0, "site": Vector2(34510.2, 13532.8), "yaw": 4.34}, # ~1467 m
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
