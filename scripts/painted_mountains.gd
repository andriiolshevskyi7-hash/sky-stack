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
	# the south (165)
	{"id": "s1", "mesh": "m04", "scale": 460.0, "site": Vector2(-14465.5, 27075.5), "yaw": 0.21, "mirror": true}, # ~892 m R
	{"id": "s2", "mesh": "m08", "scale": 544.0, "site": Vector2(-13407.3, 24194.1), "yaw": 1.51, "mirror": true, "snow": 0.16}, # ~1072 m S
	{"id": "s3", "mesh": "m08", "scale": 741.0, "site": Vector2(-13142.5, 29518.0), "yaw": 1.59, "mirror": true, "snow": 0.30}, # ~1461 m S+
	{"id": "s4", "mesh": "m08", "scale": 525.0, "site": Vector2(-12378.1, 14318.9), "yaw": 1.95, "mirror": true}, # ~1034 m R
	{"id": "s5", "mesh": "m04", "scale": 520.0, "site": Vector2(-12223.8, 18655.5), "yaw": 2.84, "mirror": true}, # ~1007 m R
	{"id": "s6", "mesh": "m05", "scale": 300.0, "site": Vector2(-11935.9, 22860.0), "yaw": 3.04, "mirror": true}, # ~540 m G
	{"id": "s7", "mesh": "m10", "scale": 406.0, "site": Vector2(-11584.6, 9272.0), "yaw": 3.29}, # ~524 m G
	{"id": "s8", "mesh": "m09", "scale": 596.0, "site": Vector2(-11117.1, 26234.2), "yaw": 0.34, "mirror": true, "snow": 0.19}, # ~1042 m S
	{"id": "s9", "mesh": "m05", "scale": 354.0, "site": Vector2(-11324.9, 12335.1), "yaw": 0.20, "mirror": true}, # ~637 m G
	{"id": "s10", "mesh": "m05", "scale": 337.0, "site": Vector2(-11220.9, 21721.9), "yaw": 0.33, "mirror": true}, # ~606 m G
	{"id": "s11", "mesh": "m02", "scale": 356.0, "site": Vector2(-10656.1, 20003.0), "yaw": 3.42}, # ~904 m R
	{"id": "s12", "mesh": "m07", "scale": 540.0, "site": Vector2(-11479.1, 16742.4), "yaw": 6.25, "mirror": true}, # ~973 m R
	{"id": "s13", "mesh": "m05", "scale": 300.0, "site": Vector2(-10252.2, 10195.1), "yaw": 0.28, "mirror": true}, # ~540 m G
	{"id": "s14", "mesh": "m09", "scale": 623.0, "site": Vector2(-9638.2, 23714.6), "yaw": 6.26, "mirror": true, "snow": 0.19}, # ~1089 m S
	{"id": "s15", "mesh": "m04", "scale": 477.0, "site": Vector2(-9630.3, 14246.1), "yaw": 2.85, "mirror": true}, # ~925 m R
	{"id": "s16", "mesh": "m03", "scale": 531.0, "site": Vector2(-9535.1, 30219.0), "yaw": 5.06, "mirror": true, "snow": 0.24}, # ~1477 m S+
	{"id": "s17", "mesh": "m10", "scale": 398.0, "site": Vector2(-9588.5, 12188.2), "yaw": 5.89, "mirror": true}, # ~514 m G
	{"id": "s18", "mesh": "m02", "scale": 412.0, "site": Vector2(-9317.7, 27593.0), "yaw": 1.41, "snow": 0.18}, # ~1048 m S
	{"id": "s19", "mesh": "m05", "scale": 333.0, "site": Vector2(-9050.7, 18806.8), "yaw": 1.29, "mirror": true}, # ~600 m G
	{"id": "s20", "mesh": "m06", "scale": 300.0, "site": Vector2(-8932.6, 9546.5), "yaw": 3.39}, # ~581 m G
	{"id": "s21", "mesh": "m03", "scale": 367.0, "site": Vector2(-8580.7, 25562.7), "yaw": 5.08, "mirror": true, "snow": 0.16}, # ~1020 m S
	{"id": "s22", "mesh": "m12", "scale": 331.0, "site": Vector2(-8223.3, 11228.4), "yaw": 2.94}, # ~535 m G
	{"id": "s23", "mesh": "m07", "scale": 556.0, "site": Vector2(-9096.8, 21911.6), "yaw": 0.33, "mirror": true}, # ~1003 m R
	{"id": "s24", "mesh": "m04", "scale": 503.0, "site": Vector2(-8095.9, 16264.8), "yaw": 0.12, "mirror": true}, # ~976 m R
	{"id": "s25", "mesh": "m06", "scale": 300.0, "site": Vector2(-7696.6, 13286.8), "yaw": 4.52}, # ~581 m G
	{"id": "s26", "mesh": "m02", "scale": 400.0, "site": Vector2(-7309.2, 27915.7), "yaw": 2.74, "snow": 0.19}, # ~1017 m S
	{"id": "s27", "mesh": "m06", "scale": 305.0, "site": Vector2(-7340.6, 7842.2), "yaw": 3.41}, # ~590 m G
	{"id": "s28", "mesh": "m11", "scale": 390.0, "site": Vector2(-7059.4, 23480.0), "yaw": 3.03, "mirror": true, "snow": 0.20}, # ~1037 m S
	{"id": "s29", "mesh": "m09", "scale": 525.0, "site": Vector2(-6551.1, 18894.3), "yaw": 0.17, "mirror": true}, # ~917 m R
	{"id": "s30", "mesh": "m12", "scale": 370.0, "site": Vector2(-6439.3, 10050.4), "yaw": 1.94}, # ~599 m G
	{"id": "s31", "mesh": "m08", "scale": 727.0, "site": Vector2(-6233.5, 30218.9), "yaw": 1.45, "mirror": true, "snow": 0.27}, # ~1432 m S+
	{"id": "s32", "mesh": "m04", "scale": 462.0, "site": Vector2(-6303.6, 14085.5), "yaw": 6.07, "mirror": true}, # ~895 m R
	{"id": "s33", "mesh": "m02", "scale": 402.0, "site": Vector2(-5779.7, 25665.5), "yaw": 1.52, "snow": 0.18}, # ~1022 m S
	{"id": "s34", "mesh": "m10", "scale": 391.0, "site": Vector2(-5976.9, 11707.1), "yaw": 3.35}, # ~505 m G
	{"id": "s35", "mesh": "m12", "scale": 355.0, "site": Vector2(-5386.2, 7944.1), "yaw": 5.99, "mirror": true}, # ~575 m G
	{"id": "s36", "mesh": "m07", "scale": 523.0, "site": Vector2(-6375.3, 20883.2), "yaw": 6.15, "mirror": true}, # ~944 m R
	{"id": "s37", "mesh": "m07", "scale": 525.0, "site": Vector2(-5586.3, 16660.8), "yaw": 6.24, "mirror": true}, # ~946 m R
	{"id": "s38", "mesh": "m03", "scale": 408.0, "site": Vector2(-4603.7, 27710.4), "yaw": 0.27, "mirror": true, "snow": 0.16}, # ~1135 m S
	{"id": "s39", "mesh": "m11", "scale": 412.0, "site": Vector2(-4453.4, 23100.9), "yaw": 3.14, "mirror": true, "snow": 0.16}, # ~1095 m S
	{"id": "s40", "mesh": "m06", "scale": 300.0, "site": Vector2(-4503.5, 10099.8), "yaw": 6.18, "mirror": true}, # ~581 m G
	{"id": "s41", "mesh": "m05", "scale": 355.0, "site": Vector2(-3868.1, 19542.3), "yaw": 3.33, "mirror": true}, # ~639 m G
	{"id": "s42", "mesh": "m10", "scale": 411.0, "site": Vector2(-3785.5, 7908.6), "yaw": 2.86}, # ~531 m G
	{"id": "s43", "mesh": "m02", "scale": 435.0, "site": Vector2(-3501.4, 29505.0), "yaw": 6.12, "mirror": true, "snow": 0.18}, # ~1105 m S
	{"id": "s44", "mesh": "m10", "scale": 476.0, "site": Vector2(-3641.8, 12417.7), "yaw": 2.97}, # ~615 m G
	{"id": "s45", "mesh": "m11", "scale": 398.0, "site": Vector2(-3139.6, 25102.9), "yaw": 1.63, "mirror": true, "snow": 0.18}, # ~1060 m S
	{"id": "s46", "mesh": "m10", "scale": 487.0, "site": Vector2(-3255.8, 21144.9), "yaw": 2.85}, # ~630 m G
	{"id": "s47", "mesh": "m06", "scale": 302.0, "site": Vector2(-3231.3, 10535.3), "yaw": 6.27, "mirror": true}, # ~585 m G
	{"id": "s48", "mesh": "m02", "scale": 376.0, "site": Vector2(-2554.9, 19062.3), "yaw": 4.56}, # ~956 m R
	{"id": "s49", "mesh": "m07", "scale": 573.0, "site": Vector2(-3281.2, 15243.7), "yaw": 5.95, "mirror": true}, # ~1033 m R
	{"id": "s50", "mesh": "m10", "scale": 469.0, "site": Vector2(-1804.9, 8085.9), "yaw": 0.03, "mirror": true}, # ~606 m G
	{"id": "s51", "mesh": "m05", "scale": 300.0, "site": Vector2(-1673.1, 17798.9), "yaw": 1.84, "mirror": true}, # ~540 m G
	{"id": "s52", "mesh": "m05", "scale": 336.0, "site": Vector2(-1416.2, 13341.3), "yaw": 0.18, "mirror": true}, # ~604 m G
	{"id": "s53", "mesh": "m12", "scale": 390.0, "site": Vector2(-901.8, 21763.5), "yaw": 3.25}, # ~631 m G
	{"id": "s54", "mesh": "m06", "scale": 300.0, "site": Vector2(-560.6, 11681.9), "yaw": 4.51}, # ~581 m G
	{"id": "s55", "mesh": "m06", "scale": 300.0, "site": Vector2(-71.7, 9050.7), "yaw": 6.18, "mirror": true}, # ~581 m G
	{"id": "s56", "mesh": "m07", "scale": 532.0, "site": Vector2(-748.4, 19162.6), "yaw": 0.16, "mirror": true}, # ~959 m R
	{"id": "s57", "mesh": "m05", "scale": 300.0, "site": Vector2(132.3, 12952.4), "yaw": 0.22, "mirror": true}, # ~540 m G
	{"id": "s58", "mesh": "m08", "scale": 516.0, "site": Vector2(439.2, 27647.6), "yaw": 1.48, "mirror": true, "snow": 0.18}, # ~1017 m S
	{"id": "s59", "mesh": "m03", "scale": 517.0, "site": Vector2(781.1, 29886.4), "yaw": 4.99, "mirror": true, "snow": 0.28}, # ~1438 m S+
	{"id": "s60", "mesh": "m07", "scale": 578.0, "site": Vector2(-106.0, 15276.2), "yaw": 5.94, "mirror": true}, # ~1043 m R
	{"id": "s61", "mesh": "m08", "scale": 520.0, "site": Vector2(1318.9, 25092.0), "yaw": 1.40, "mirror": true, "snow": 0.16}, # ~1024 m S
	{"id": "s62", "mesh": "m12", "scale": 363.0, "site": Vector2(1843.0, 13336.7), "yaw": 0.09, "mirror": true}, # ~588 m G
	{"id": "s63", "mesh": "m03", "scale": 311.0, "site": Vector2(1864.8, 20054.7), "yaw": 4.76}, # ~865 m R
	{"id": "s64", "mesh": "m03", "scale": 388.0, "site": Vector2(2996.0, 28438.2), "yaw": 4.60, "snow": 0.17}, # ~1078 m S
	{"id": "s65", "mesh": "m09", "scale": 626.0, "site": Vector2(2860.0, 31151.2), "yaw": 3.29, "mirror": true, "snow": 0.20}, # ~1094 m S
	{"id": "s66", "mesh": "m02", "scale": 429.0, "site": Vector2(3950.2, 23354.8), "yaw": 3.49, "snow": 0.16}, # ~1089 m S
	{"id": "s67", "mesh": "m02", "scale": 401.0, "site": Vector2(4134.7, 26513.5), "yaw": 6.07, "mirror": true, "snow": 0.20}, # ~1018 m S
	{"id": "s68", "mesh": "m12", "scale": 331.0, "site": Vector2(5136.4, 17708.9), "yaw": 4.88}, # ~536 m G
	{"id": "s69", "mesh": "m05", "scale": 354.0, "site": Vector2(5385.3, 19500.7), "yaw": 4.85, "mirror": true}, # ~636 m G
	{"id": "s70", "mesh": "m06", "scale": 300.0, "site": Vector2(5245.7, 16077.6), "yaw": 6.27, "mirror": true}, # ~581 m G
	{"id": "s71", "mesh": "m02", "scale": 439.0, "site": Vector2(5599.5, 28974.9), "yaw": 6.09, "mirror": true, "snow": 0.16}, # ~1115 m S
	{"id": "s72", "mesh": "m11", "scale": 387.0, "site": Vector2(5872.2, 24959.8), "yaw": 3.52, "mirror": true, "snow": 0.20}, # ~1030 m S
	{"id": "s73", "mesh": "m02", "scale": 439.0, "site": Vector2(5841.8, 31043.2), "yaw": 4.33, "snow": 0.17}, # ~1116 m S
	{"id": "s74", "mesh": "m08", "scale": 506.0, "site": Vector2(5959.6, 14184.4), "yaw": 4.46, "mirror": true}, # ~997 m R
	{"id": "s75", "mesh": "m10", "scale": 489.0, "site": Vector2(5793.2, 8190.7), "yaw": 0.26, "mirror": true}, # ~632 m G
	{"id": "s76", "mesh": "m12", "scale": 346.0, "site": Vector2(6388.0, 10226.1), "yaw": 1.60}, # ~560 m G
	{"id": "s77", "mesh": "m10", "scale": 485.0, "site": Vector2(6431.0, 12254.5), "yaw": 2.96}, # ~626 m G
	{"id": "s78", "mesh": "m12", "scale": 313.0, "site": Vector2(7025.6, 15572.6), "yaw": 4.54}, # ~506 m G
	{"id": "s79", "mesh": "m04", "scale": 534.0, "site": Vector2(7433.3, 17984.4), "yaw": 3.51, "mirror": true}, # ~1036 m R
	{"id": "s80", "mesh": "m10", "scale": 405.0, "site": Vector2(7772.3, 8751.1), "yaw": 2.97}, # ~523 m G
	{"id": "s81", "mesh": "m05", "scale": 361.0, "site": Vector2(8450.6, 13892.8), "yaw": 4.44, "mirror": true}, # ~649 m G
	{"id": "s82", "mesh": "m03", "scale": 356.0, "site": Vector2(8354.8, 16093.5), "yaw": 3.08, "mirror": true}, # ~990 m R
	{"id": "s83", "mesh": "m10", "scale": 472.0, "site": Vector2(8906.5, 10778.6), "yaw": 0.36, "mirror": true}, # ~610 m G
	{"id": "s84", "mesh": "m05", "scale": 332.0, "site": Vector2(9545.7, 12523.3), "yaw": 3.50, "mirror": true}, # ~597 m G
	{"id": "s85", "mesh": "m03", "scale": 365.0, "site": Vector2(9451.1, 31122.7), "yaw": 0.00, "mirror": true, "snow": 0.16}, # ~1015 m S
	{"id": "s86", "mesh": "m03", "scale": 376.0, "site": Vector2(9544.8, 28419.6), "yaw": 4.77, "mirror": true, "snow": 0.19}, # ~1046 m S
	{"id": "s87", "mesh": "m12", "scale": 305.0, "site": Vector2(10088.6, 19620.8), "yaw": 6.03, "mirror": true}, # ~493 m G
	{"id": "s88", "mesh": "m06", "scale": 335.0, "site": Vector2(9660.7, 8505.5), "yaw": 6.17, "mirror": true}, # ~649 m G
	{"id": "s89", "mesh": "m09", "scale": 496.0, "site": Vector2(10489.6, 14156.5), "yaw": 6.21, "mirror": true}, # ~868 m R
	{"id": "s90", "mesh": "m11", "scale": 399.0, "site": Vector2(10446.9, 26156.6), "yaw": 0.32, "mirror": true, "snow": 0.20}, # ~1061 m S
	{"id": "s91", "mesh": "m04", "scale": 470.0, "site": Vector2(10583.0, 17147.4), "yaw": 3.16, "mirror": true}, # ~911 m R
	{"id": "s92", "mesh": "m12", "scale": 352.0, "site": Vector2(11416.7, 9793.2), "yaw": 4.42}, # ~570 m G
	{"id": "s93", "mesh": "m03", "scale": 392.0, "site": Vector2(11260.9, 27973.6), "yaw": 5.89, "mirror": true, "snow": 0.17}, # ~1089 m S
	{"id": "s94", "mesh": "m05", "scale": 351.0, "site": Vector2(11231.4, 11466.4), "yaw": 0.32, "mirror": true}, # ~632 m G
	{"id": "s95", "mesh": "m11", "scale": 402.0, "site": Vector2(11858.0, 24549.2), "yaw": 0.35, "mirror": true, "snow": 0.16}, # ~1069 m S
	{"id": "s96", "mesh": "m05", "scale": 347.0, "site": Vector2(12503.5, 17045.7), "yaw": 4.58, "mirror": true}, # ~624 m G
	{"id": "s97", "mesh": "m04", "scale": 454.0, "site": Vector2(12542.4, 19517.2), "yaw": 2.87, "mirror": true}, # ~881 m R
	{"id": "s98", "mesh": "m07", "scale": 560.0, "site": Vector2(11613.1, 15078.7), "yaw": 0.32, "mirror": true}, # ~1009 m R
	{"id": "s99", "mesh": "m02", "scale": 588.0, "site": Vector2(12804.1, 30140.7), "yaw": 6.04, "mirror": true, "snow": 0.27}, # ~1494 m S+
	{"id": "s100", "mesh": "m10", "scale": 420.0, "site": Vector2(12609.2, 8597.3), "yaw": 0.21, "mirror": true}, # ~543 m G
	{"id": "s101", "mesh": "m12", "scale": 354.0, "site": Vector2(13242.4, 12406.1), "yaw": 2.94}, # ~573 m G
	{"id": "s102", "mesh": "m12", "scale": 347.0, "site": Vector2(14120.7, 9957.7), "yaw": 6.22, "mirror": true}, # ~562 m G
	{"id": "s103", "mesh": "m03", "scale": 372.0, "site": Vector2(13957.0, 25689.2), "yaw": 3.17, "mirror": true, "snow": 0.16}, # ~1034 m S
	{"id": "s104", "mesh": "m08", "scale": 556.0, "site": Vector2(14171.6, 28058.6), "yaw": 1.55, "mirror": true, "snow": 0.17}, # ~1095 m S
	{"id": "s105", "mesh": "m06", "scale": 316.0, "site": Vector2(13981.4, 7696.2), "yaw": 6.27, "mirror": true}, # ~612 m G
	{"id": "s106", "mesh": "m08", "scale": 472.0, "site": Vector2(14457.6, 16370.3), "yaw": 4.66, "mirror": true}, # ~930 m R
	{"id": "s107", "mesh": "m06", "scale": 308.0, "site": Vector2(14521.2, 20243.5), "yaw": 4.87}, # ~597 m G
	{"id": "s108", "mesh": "m02", "scale": 406.0, "site": Vector2(15122.4, 24114.4), "yaw": 6.16, "mirror": true, "snow": 0.20}, # ~1033 m S
	{"id": "s109", "mesh": "m09", "scale": 510.0, "site": Vector2(14797.6, 14167.2), "yaw": 3.10, "mirror": true}, # ~891 m R
	{"id": "s110", "mesh": "m06", "scale": 300.0, "site": Vector2(15139.7, 11859.9), "yaw": 5.99, "mirror": true}, # ~581 m G
	{"id": "s111", "mesh": "m12", "scale": 311.0, "site": Vector2(16249.7, 22621.9), "yaw": 6.19, "mirror": true}, # ~503 m G
	{"id": "s112", "mesh": "m02", "scale": 400.0, "site": Vector2(16243.2, 25716.2), "yaw": 2.94, "snow": 0.18}, # ~1016 m S
	{"id": "s113", "mesh": "m12", "scale": 357.0, "site": Vector2(16008.8, 10287.9), "yaw": 1.31}, # ~578 m G
	{"id": "s114", "mesh": "m10", "scale": 421.0, "site": Vector2(16081.5, 8424.6), "yaw": 6.10, "mirror": true}, # ~544 m G
	{"id": "s115", "mesh": "m04", "scale": 538.0, "site": Vector2(16178.1, 19244.1), "yaw": 0.08, "mirror": true}, # ~1043 m R
	{"id": "s116", "mesh": "m03", "scale": 512.0, "site": Vector2(16415.9, 30446.5), "yaw": 0.12, "mirror": true, "snow": 0.23}, # ~1424 m S+
	{"id": "s117", "mesh": "m05", "scale": 344.0, "site": Vector2(16555.8, 15296.6), "yaw": 5.93, "mirror": true}, # ~619 m G
	{"id": "s118", "mesh": "m08", "scale": 576.0, "site": Vector2(17093.2, 27565.0), "yaw": 4.96, "mirror": true, "snow": 0.19}, # ~1134 m S
	{"id": "s119", "mesh": "m06", "scale": 300.0, "site": Vector2(17152.3, 12570.4), "yaw": 5.04, "mirror": true}, # ~581 m G
	{"id": "s120", "mesh": "m10", "scale": 374.0, "site": Vector2(17508.9, 17125.1), "yaw": 6.13, "mirror": true}, # ~483 m G
	{"id": "s121", "mesh": "m08", "scale": 452.0, "site": Vector2(17635.3, 22143.9), "yaw": 5.02, "mirror": true}, # ~890 m R
	{"id": "s122", "mesh": "m10", "scale": 374.0, "site": Vector2(17618.7, 10827.6), "yaw": 0.32, "mirror": true}, # ~484 m G
	{"id": "s123", "mesh": "m05", "scale": 300.0, "site": Vector2(17939.4, 14240.9), "yaw": 4.86, "mirror": true}, # ~540 m G
	{"id": "s124", "mesh": "m02", "scale": 445.0, "site": Vector2(18068.9, 24292.5), "yaw": 0.00, "mirror": true, "snow": 0.15}, # ~1130 m S
	{"id": "s125", "mesh": "m10", "scale": 472.0, "site": Vector2(18657.4, 8045.9), "yaw": 2.90}, # ~610 m G
	{"id": "s126", "mesh": "m08", "scale": 465.0, "site": Vector2(18935.2, 15626.6), "yaw": 1.83, "mirror": true}, # ~916 m R
	{"id": "s127", "mesh": "m12", "scale": 347.0, "site": Vector2(19256.9, 12560.1), "yaw": 3.34}, # ~562 m G
	{"id": "s128", "mesh": "m05", "scale": 342.0, "site": Vector2(19428.8, 18723.8), "yaw": 4.97, "mirror": true}, # ~616 m G
	{"id": "s129", "mesh": "m07", "scale": 495.0, "site": Vector2(19154.9, 20539.7), "yaw": 6.12, "mirror": true}, # ~893 m R
	{"id": "s130", "mesh": "m06", "scale": 300.0, "site": Vector2(20129.4, 14160.7), "yaw": 3.40}, # ~581 m G
	{"id": "s131", "mesh": "m10", "scale": 428.0, "site": Vector2(20268.8, 9996.7), "yaw": 3.14}, # ~553 m G
	{"id": "s132", "mesh": "m06", "scale": 300.0, "site": Vector2(20621.4, 16448.1), "yaw": 4.95}, # ~581 m G
	{"id": "s133", "mesh": "m12", "scale": 336.0, "site": Vector2(21001.8, 7818.3), "yaw": 5.04}, # ~544 m G
	{"id": "s134", "mesh": "m10", "scale": 408.0, "site": Vector2(21047.3, 22402.7), "yaw": 5.91, "mirror": true}, # ~527 m G
	{"id": "s135", "mesh": "m03", "scale": 322.0, "site": Vector2(21228.0, 18533.2), "yaw": 2.87, "mirror": true}, # ~896 m R
	{"id": "s136", "mesh": "m12", "scale": 316.0, "site": Vector2(21617.5, 12479.4), "yaw": 2.97}, # ~512 m G
	{"id": "s137", "mesh": "m06", "scale": 300.0, "site": Vector2(21745.0, 13872.5), "yaw": 4.58, "mirror": true}, # ~581 m G
	{"id": "s138", "mesh": "m02", "scale": 428.0, "site": Vector2(22267.0, 25499.4), "yaw": 4.62, "snow": 0.17}, # ~1087 m S
	{"id": "s139", "mesh": "m05", "scale": 300.0, "site": Vector2(22669.7, 8331.5), "yaw": 1.81, "mirror": true}, # ~540 m G
	{"id": "s140", "mesh": "m03", "scale": 494.0, "site": Vector2(22977.1, 30665.6), "yaw": 3.28, "mirror": true, "snow": 0.28}, # ~1374 m S+
	{"id": "s141", "mesh": "m02", "scale": 565.0, "site": Vector2(23601.9, 27704.6), "yaw": 1.60, "snow": 0.29}, # ~1436 m S+
	{"id": "s142", "mesh": "m05", "scale": 332.0, "site": Vector2(24159.2, 13073.5), "yaw": 6.15, "mirror": true}, # ~597 m G
	{"id": "s143", "mesh": "m06", "scale": 300.0, "site": Vector2(24556.9, 19829.6), "yaw": 4.58, "mirror": true}, # ~581 m G
	{"id": "s144", "mesh": "m02", "scale": 335.0, "site": Vector2(24649.8, 14732.8), "yaw": 1.92}, # ~852 m R
	{"id": "s145", "mesh": "m05", "scale": 300.0, "site": Vector2(24798.2, 9835.2), "yaw": 3.06, "mirror": true}, # ~540 m G
	{"id": "s146", "mesh": "m12", "scale": 354.0, "site": Vector2(25075.9, 22303.7), "yaw": 5.98, "mirror": true}, # ~573 m G
	{"id": "s147", "mesh": "m12", "scale": 354.0, "site": Vector2(25098.2, 10905.1), "yaw": 0.03, "mirror": true}, # ~573 m G
	{"id": "s148", "mesh": "m08", "scale": 572.0, "site": Vector2(25108.9, 24484.4), "yaw": 1.37, "mirror": true, "snow": 0.18}, # ~1127 m S
	{"id": "s149", "mesh": "m02", "scale": 556.0, "site": Vector2(25570.6, 30028.3), "yaw": 1.74, "snow": 0.25}, # ~1412 m S+
	{"id": "s150", "mesh": "m07", "scale": 494.0, "site": Vector2(24908.1, 18421.4), "yaw": 6.08, "mirror": true}, # ~891 m R
	{"id": "s151", "mesh": "m08", "scale": 507.0, "site": Vector2(26965.6, 21568.5), "yaw": 4.56, "mirror": true}, # ~999 m R
	{"id": "s152", "mesh": "m02", "scale": 546.0, "site": Vector2(27158.2, 27681.3), "yaw": 1.25, "snow": 0.26}, # ~1387 m S+
	{"id": "s153", "mesh": "m05", "scale": 353.0, "site": Vector2(27895.3, 16767.1), "yaw": 4.42, "mirror": true}, # ~634 m G
	{"id": "s154", "mesh": "m09", "scale": 608.0, "site": Vector2(27882.6, 23567.4), "yaw": 2.75, "mirror": true, "snow": 0.19}, # ~1063 m S
	{"id": "s155", "mesh": "m02", "scale": 553.0, "site": Vector2(28549.4, 31154.8), "yaw": 1.84, "snow": 0.23}, # ~1406 m S+
	{"id": "s156", "mesh": "m12", "scale": 301.0, "site": Vector2(28325.4, 19208.0), "yaw": 1.23}, # ~487 m G
	{"id": "s157", "mesh": "m06", "scale": 301.0, "site": Vector2(28364.7, 21021.5), "yaw": 6.26, "mirror": true}, # ~582 m G
	{"id": "s158", "mesh": "m06", "scale": 307.0, "site": Vector2(29211.7, 17355.4), "yaw": 4.82}, # ~595 m G
	{"id": "s159", "mesh": "m03", "scale": 364.0, "site": Vector2(29385.6, 26403.4), "yaw": 0.27, "mirror": true, "snow": 0.17}, # ~1013 m S
	{"id": "s160", "mesh": "m06", "scale": 300.0, "site": Vector2(29768.0, 22717.7), "yaw": 3.50}, # ~581 m G
	{"id": "s161", "mesh": "m03", "scale": 376.0, "site": Vector2(30298.8, 24717.0), "yaw": 4.74, "mirror": true, "snow": 0.20}, # ~1045 m S
	{"id": "s162", "mesh": "m07", "scale": 513.0, "site": Vector2(29373.1, 20426.3), "yaw": 0.24, "mirror": true}, # ~925 m R
	{"id": "s163", "mesh": "m06", "scale": 300.0, "site": Vector2(30486.8, 17243.3), "yaw": 4.87, "mirror": true}, # ~581 m G
	{"id": "s164", "mesh": "m08", "scale": 748.0, "site": Vector2(30952.0, 28559.9), "yaw": 4.54, "mirror": true, "snow": 0.24}, # ~1475 m S+
	{"id": "s165", "mesh": "m11", "scale": 410.0, "site": Vector2(31302.6, 31068.5), "yaw": 2.87, "mirror": true, "snow": 0.18}, # ~1090 m S
	# the north (202)
	{"id": "n1", "mesh": "m12", "scale": 390.0, "site": Vector2(-12602.2, -18262.7), "yaw": 5.00, "mirror": true}, # ~632 m G
	{"id": "n2", "mesh": "m09", "scale": 493.0, "site": Vector2(-12566.7, -13518.1), "yaw": 5.98}, # ~861 m R
	{"id": "n3", "mesh": "m05", "scale": 311.0, "site": Vector2(-12164.3, -5905.6), "yaw": 3.06}, # ~560 m G
	{"id": "n4", "mesh": "m04", "scale": 500.0, "site": Vector2(-11752.7, -16527.4), "yaw": 2.75}, # ~969 m R
	{"id": "n5", "mesh": "m09", "scale": 814.0, "site": Vector2(-12052.9, -29516.3), "yaw": 6.24, "snow": 0.23}, # ~1424 m S+
	{"id": "n6", "mesh": "m12", "scale": 349.0, "site": Vector2(-11035.6, -10739.4), "yaw": 3.07}, # ~565 m G
	{"id": "n7", "mesh": "m02", "scale": 423.0, "site": Vector2(-11130.1, -21092.5), "yaw": 4.88, "mirror": true, "snow": 0.16}, # ~1074 m S
	{"id": "n8", "mesh": "m10", "scale": 399.0, "site": Vector2(-11085.0, -9340.3), "yaw": 0.30, "mirror": true}, # ~516 m G
	{"id": "n9", "mesh": "m12", "scale": 302.0, "site": Vector2(-10784.4, -18465.8), "yaw": 0.37, "mirror": true}, # ~488 m G
	{"id": "n10", "mesh": "m12", "scale": 305.0, "site": Vector2(-10433.9, -13613.8), "yaw": 4.84, "mirror": true}, # ~493 m G
	{"id": "n11", "mesh": "m05", "scale": 323.0, "site": Vector2(-10286.7, -11973.8), "yaw": 4.88}, # ~580 m G
	{"id": "n12", "mesh": "m05", "scale": 300.0, "site": Vector2(-10025.0, -6535.2), "yaw": 4.68}, # ~540 m G
	{"id": "n13", "mesh": "m06", "scale": 300.0, "site": Vector2(-10029.0, -5438.9), "yaw": 4.79, "mirror": true}, # ~581 m G
	{"id": "n14", "mesh": "m05", "scale": 338.0, "site": Vector2(-9947.7, -16616.3), "yaw": 3.14}, # ~609 m G
	{"id": "n15", "mesh": "m10", "scale": 393.0, "site": Vector2(-9754.1, -20022.1), "yaw": 6.11, "mirror": true}, # ~507 m G
	{"id": "n16", "mesh": "m06", "scale": 300.0, "site": Vector2(-9485.0, -10541.9), "yaw": 4.96, "mirror": true}, # ~581 m G
	{"id": "n17", "mesh": "m11", "scale": 380.0, "site": Vector2(-8961.2, -21661.9), "yaw": 3.43, "snow": 0.21}, # ~1010 m S
	{"id": "n18", "mesh": "m10", "scale": 496.0, "site": Vector2(-9126.5, -7973.4), "yaw": 3.36}, # ~641 m G
	{"id": "n19", "mesh": "m06", "scale": 328.0, "site": Vector2(-9087.4, -6131.2), "yaw": 2.76}, # ~636 m G
	{"id": "n20", "mesh": "m03", "scale": 375.0, "site": Vector2(-8837.4, -18163.4), "yaw": 4.97}, # ~1042 m R
	{"id": "n21", "mesh": "m06", "scale": 300.0, "site": Vector2(-8797.1, -15106.5), "yaw": 4.60, "mirror": true}, # ~581 m G
	{"id": "n22", "mesh": "m09", "scale": 519.0, "site": Vector2(-8901.0, -12983.2), "yaw": 0.23}, # ~907 m R
	{"id": "n23", "mesh": "m03", "scale": 383.0, "site": Vector2(-8548.4, -27872.0), "yaw": 4.40, "snow": 0.19}, # ~1065 m S
	{"id": "n24", "mesh": "m05", "scale": 315.0, "site": Vector2(-7846.5, -10621.9), "yaw": 0.24}, # ~567 m G
	{"id": "n25", "mesh": "m03", "scale": 498.0, "site": Vector2(-7422.3, -29936.6), "yaw": 4.64, "snow": 0.26}, # ~1384 m S+
	{"id": "n26", "mesh": "m06", "scale": 300.0, "site": Vector2(-7221.1, -8406.9), "yaw": 5.10, "mirror": true}, # ~581 m G
	{"id": "n27", "mesh": "m06", "scale": 300.0, "site": Vector2(-7296.3, -5363.8), "yaw": 0.33, "mirror": true}, # ~581 m G
	{"id": "n28", "mesh": "m12", "scale": 395.0, "site": Vector2(-7145.9, -11551.5), "yaw": 1.97, "mirror": true}, # ~640 m G
	{"id": "n29", "mesh": "m07", "scale": 511.0, "site": Vector2(-7680.5, -15249.6), "yaw": 2.85}, # ~922 m R
	{"id": "n30", "mesh": "m02", "scale": 437.0, "site": Vector2(-6810.4, -20695.7), "yaw": 4.50, "mirror": true, "snow": 0.19}, # ~1110 m S
	{"id": "n31", "mesh": "m03", "scale": 337.0, "site": Vector2(-6298.0, -17449.3), "yaw": 4.57}, # ~937 m R
	{"id": "n32", "mesh": "m06", "scale": 304.0, "site": Vector2(-6172.9, -9981.5), "yaw": 3.34}, # ~588 m G
	{"id": "n33", "mesh": "m10", "scale": 405.0, "site": Vector2(-5883.0, -6408.5), "yaw": 2.82}, # ~523 m G
	{"id": "n34", "mesh": "m03", "scale": 493.0, "site": Vector2(-5663.3, -28385.1), "yaw": 6.21, "snow": 0.29}, # ~1370 m S+
	{"id": "n35", "mesh": "m05", "scale": 300.0, "site": Vector2(-5115.0, -8156.0), "yaw": 4.76}, # ~540 m G
	{"id": "n36", "mesh": "m12", "scale": 336.0, "site": Vector2(-4915.6, -19706.5), "yaw": 3.22}, # ~544 m G
	{"id": "n37", "mesh": "m05", "scale": 316.0, "site": Vector2(-5005.4, -16255.7), "yaw": 4.73}, # ~569 m G
	{"id": "n38", "mesh": "m02", "scale": 389.0, "site": Vector2(-4859.6, -12908.6), "yaw": 3.34}, # ~988 m R
	{"id": "n39", "mesh": "m06", "scale": 300.0, "site": Vector2(-5002.6, -18343.8), "yaw": 6.06, "mirror": true}, # ~581 m G
	{"id": "n40", "mesh": "m06", "scale": 328.0, "site": Vector2(-4322.6, -9439.2), "yaw": 3.17}, # ~635 m G
	{"id": "n41", "mesh": "m08", "scale": 725.0, "site": Vector2(-3842.7, -30823.0), "yaw": 5.09, "snow": 0.23}, # ~1428 m S+
	{"id": "n42", "mesh": "m05", "scale": 335.0, "site": Vector2(-3594.7, -11084.3), "yaw": 4.57}, # ~603 m G
	{"id": "n43", "mesh": "m10", "scale": 467.0, "site": Vector2(-3713.4, -7390.7), "yaw": 3.41}, # ~603 m G
	{"id": "n44", "mesh": "m02", "scale": 403.0, "site": Vector2(-3179.3, -21393.8), "yaw": 4.80, "mirror": true, "snow": 0.20}, # ~1023 m S
	{"id": "n45", "mesh": "m09", "scale": 600.0, "site": Vector2(-2493.8, -14954.2), "yaw": 3.27}, # ~1049 m R
	{"id": "n46", "mesh": "m06", "scale": 329.0, "site": Vector2(-2904.0, -17504.0), "yaw": 5.01, "mirror": true}, # ~637 m G
	{"id": "n47", "mesh": "m02", "scale": 421.0, "site": Vector2(-2892.8, -28647.8), "yaw": 4.61, "mirror": true, "snow": 0.19}, # ~1069 m S
	{"id": "n48", "mesh": "m12", "scale": 326.0, "site": Vector2(-2949.1, -5401.4), "yaw": 1.44, "mirror": true}, # ~527 m G
	{"id": "n49", "mesh": "m05", "scale": 342.0, "site": Vector2(-2563.0, -12844.0), "yaw": 6.20}, # ~615 m G
	{"id": "n50", "mesh": "m05", "scale": 304.0, "site": Vector2(-2837.3, -8829.0), "yaw": 3.41}, # ~547 m G
	{"id": "n51", "mesh": "m03", "scale": 367.0, "site": Vector2(-2649.5, -26837.2), "yaw": 4.33, "mirror": true, "snow": 0.19}, # ~1021 m S
	{"id": "n52", "mesh": "m03", "scale": 385.0, "site": Vector2(-2102.7, -23862.0), "yaw": 2.82, "snow": 0.17}, # ~1069 m S
	{"id": "n53", "mesh": "m04", "scale": 454.0, "site": Vector2(-1811.4, -18888.3), "yaw": 0.09}, # ~880 m R
	{"id": "n54", "mesh": "m06", "scale": 300.0, "site": Vector2(-1362.4, -10099.2), "yaw": 4.80, "mirror": true}, # ~581 m G
	{"id": "n55", "mesh": "m05", "scale": 344.0, "site": Vector2(-1090.2, -7298.7), "yaw": 5.10}, # ~619 m G
	{"id": "n56", "mesh": "m10", "scale": 468.0, "site": Vector2(-1462.3, -11588.2), "yaw": 2.80}, # ~604 m G
	{"id": "n57", "mesh": "m03", "scale": 404.0, "site": Vector2(-1066.0, -21811.7), "yaw": 5.91, "snow": 0.16}, # ~1123 m S
	{"id": "n58", "mesh": "m10", "scale": 373.0, "site": Vector2(-1199.9, -13835.9), "yaw": 0.22, "mirror": true}, # ~481 m G
	{"id": "n59", "mesh": "m05", "scale": 313.0, "site": Vector2(-1101.4, -17141.5), "yaw": 1.29}, # ~563 m G
	{"id": "n60", "mesh": "m03", "scale": 405.0, "site": Vector2(-992.3, -31299.2), "yaw": 0.39, "snow": 0.16}, # ~1125 m S
	{"id": "n61", "mesh": "m05", "scale": 346.0, "site": Vector2(-731.4, -6197.6), "yaw": 0.27}, # ~622 m G
	{"id": "n62", "mesh": "m11", "scale": 509.0, "site": Vector2(-380.3, -26980.5), "yaw": 0.15, "snow": 0.25}, # ~1354 m S+
	{"id": "n63", "mesh": "m05", "scale": 300.0, "site": Vector2(40.2, -18163.4), "yaw": 1.26}, # ~540 m G
	{"id": "n64", "mesh": "m04", "scale": 440.0, "site": Vector2(47.8, -19766.8), "yaw": 3.26}, # ~853 m R
	{"id": "n65", "mesh": "m10", "scale": 384.0, "site": Vector2(119.2, -15987.7), "yaw": 0.38, "mirror": true}, # ~496 m G
	{"id": "n66", "mesh": "m09", "scale": 597.0, "site": Vector2(676.7, -24223.5), "yaw": 3.33, "snow": 0.19}, # ~1044 m S
	{"id": "n67", "mesh": "m06", "scale": 328.0, "site": Vector2(681.6, -11789.9), "yaw": 4.58}, # ~635 m G
	{"id": "n68", "mesh": "m06", "scale": 311.0, "site": Vector2(686.0, -5255.0), "yaw": 3.27}, # ~603 m G
	{"id": "n69", "mesh": "m04", "scale": 518.0, "site": Vector2(1774.8, -14223.2), "yaw": 6.25}, # ~1004 m R
	{"id": "n70", "mesh": "m06", "scale": 300.0, "site": Vector2(1663.3, -19807.0), "yaw": 2.90}, # ~581 m G
	{"id": "n71", "mesh": "m08", "scale": 524.0, "site": Vector2(1902.7, -21941.1), "yaw": 1.45, "snow": 0.16}, # ~1031 m S
	{"id": "n72", "mesh": "m08", "scale": 721.0, "site": Vector2(1905.2, -30736.7), "yaw": 4.57, "snow": 0.23}, # ~1421 m S+
	{"id": "n73", "mesh": "m11", "scale": 424.0, "site": Vector2(1987.5, -27672.1), "yaw": 0.28, "snow": 0.16}, # ~1128 m S
	{"id": "n74", "mesh": "m05", "scale": 300.0, "site": Vector2(2351.0, -12177.4), "yaw": 4.91}, # ~540 m G
	{"id": "n75", "mesh": "m08", "scale": 509.0, "site": Vector2(2366.4, -17542.2), "yaw": 1.78}, # ~1003 m R
	{"id": "n76", "mesh": "m10", "scale": 387.0, "site": Vector2(2675.7, -5464.6), "yaw": 6.19, "mirror": true}, # ~500 m G
	{"id": "n77", "mesh": "m08", "scale": 549.0, "site": Vector2(2966.7, -25072.9), "yaw": 4.62, "snow": 0.20}, # ~1081 m S
	{"id": "n78", "mesh": "m05", "scale": 300.0, "site": Vector2(2822.6, -10842.9), "yaw": 3.16}, # ~540 m G
	{"id": "n79", "mesh": "m06", "scale": 323.0, "site": Vector2(4081.8, -6149.8), "yaw": 4.46}, # ~626 m G
	{"id": "n80", "mesh": "m10", "scale": 425.0, "site": Vector2(3976.3, -8078.3), "yaw": 2.76}, # ~549 m G
	{"id": "n81", "mesh": "m06", "scale": 300.0, "site": Vector2(3930.5, -16322.5), "yaw": 3.43}, # ~581 m G
	{"id": "n82", "mesh": "m03", "scale": 373.0, "site": Vector2(4155.8, -19969.8), "yaw": 4.95}, # ~1037 m R
	{"id": "n83", "mesh": "m08", "scale": 547.0, "site": Vector2(4166.5, -29722.1), "yaw": 1.62, "snow": 0.17}, # ~1077 m S
	{"id": "n84", "mesh": "m02", "scale": 359.0, "site": Vector2(4197.2, -12993.7), "yaw": 3.48}, # ~912 m R
	{"id": "n85", "mesh": "m03", "scale": 387.0, "site": Vector2(4307.0, -22652.6), "yaw": 3.38, "snow": 0.17}, # ~1076 m S
	{"id": "n86", "mesh": "m02", "scale": 348.0, "site": Vector2(4854.5, -14843.1), "yaw": 4.67, "mirror": true}, # ~884 m R
	{"id": "n87", "mesh": "m05", "scale": 300.0, "site": Vector2(4929.9, -5497.5), "yaw": 1.90}, # ~540 m G
	{"id": "n88", "mesh": "m05", "scale": 338.0, "site": Vector2(5367.2, -11547.8), "yaw": 0.11}, # ~608 m G
	{"id": "n89", "mesh": "m08", "scale": 520.0, "site": Vector2(5313.0, -24461.5), "yaw": 1.41, "snow": 0.19}, # ~1024 m S
	{"id": "n90", "mesh": "m05", "scale": 337.0, "site": Vector2(5139.9, -9401.8), "yaw": 1.74}, # ~607 m G
	{"id": "n91", "mesh": "m08", "scale": 520.0, "site": Vector2(5590.6, -27636.8), "yaw": 4.78, "snow": 0.20}, # ~1025 m S
	{"id": "n92", "mesh": "m08", "scale": 449.0, "site": Vector2(5638.9, -17380.6), "yaw": 4.99}, # ~884 m R
	{"id": "n93", "mesh": "m03", "scale": 384.0, "site": Vector2(5612.3, -21197.3), "yaw": 2.75, "snow": 0.17}, # ~1066 m S
	{"id": "n94", "mesh": "m05", "scale": 324.0, "site": Vector2(5503.8, -19244.4), "yaw": 3.22}, # ~583 m G
	{"id": "n95", "mesh": "m03", "scale": 366.0, "site": Vector2(5788.5, -31371.2), "yaw": 4.57, "mirror": true, "snow": 0.19}, # ~1017 m S
	{"id": "n96", "mesh": "m12", "scale": 314.0, "site": Vector2(5994.7, -6228.3), "yaw": 2.87}, # ~508 m G
	{"id": "n97", "mesh": "m12", "scale": 308.0, "site": Vector2(6181.1, -7471.3), "yaw": 4.40, "mirror": true}, # ~499 m G
	{"id": "n98", "mesh": "m06", "scale": 304.0, "site": Vector2(6111.5, -15485.0), "yaw": 0.12, "mirror": true}, # ~590 m G
	{"id": "n99", "mesh": "m12", "scale": 378.0, "site": Vector2(6396.9, -11105.5), "yaw": 1.63, "mirror": true}, # ~611 m G
	{"id": "n100", "mesh": "m05", "scale": 354.0, "site": Vector2(7209.5, -5282.8), "yaw": 5.96}, # ~637 m G
	{"id": "n101", "mesh": "m05", "scale": 342.0, "site": Vector2(7370.4, -6964.1), "yaw": 1.69}, # ~616 m G
	{"id": "n102", "mesh": "m12", "scale": 325.0, "site": Vector2(8096.6, -8150.2), "yaw": 4.67, "mirror": true}, # ~526 m G
	{"id": "n103", "mesh": "m10", "scale": 388.0, "site": Vector2(8122.5, -10993.9), "yaw": 6.22, "mirror": true}, # ~501 m G
	{"id": "n104", "mesh": "m11", "scale": 393.0, "site": Vector2(9136.7, -29311.1), "yaw": 3.05, "snow": 0.19}, # ~1045 m S
	{"id": "n105", "mesh": "m12", "scale": 340.0, "site": Vector2(9357.7, -5720.4), "yaw": 4.43, "mirror": true}, # ~551 m G
	{"id": "n106", "mesh": "m10", "scale": 450.0, "site": Vector2(9146.5, -17245.7), "yaw": 3.14}, # ~582 m G
	{"id": "n107", "mesh": "m08", "scale": 515.0, "site": Vector2(9530.3, -25787.2), "yaw": 5.03, "snow": 0.18}, # ~1014 m S
	{"id": "n108", "mesh": "m05", "scale": 314.0, "site": Vector2(9896.5, -8048.8), "yaw": 4.94}, # ~564 m G
	{"id": "n109", "mesh": "m02", "scale": 416.0, "site": Vector2(10012.4, -20801.2), "yaw": 3.31, "snow": 0.16}, # ~1056 m S
	{"id": "n110", "mesh": "m12", "scale": 327.0, "site": Vector2(10224.2, -18629.7), "yaw": 2.98}, # ~530 m G
	{"id": "n111", "mesh": "m10", "scale": 397.0, "site": Vector2(9900.4, -11744.6), "yaw": 6.16, "mirror": true}, # ~513 m G
	{"id": "n112", "mesh": "m12", "scale": 382.0, "site": Vector2(10339.8, -9964.3), "yaw": 6.02, "mirror": true}, # ~618 m G
	{"id": "n113", "mesh": "m02", "scale": 412.0, "site": Vector2(10156.8, -30891.0), "yaw": 3.03, "snow": 0.20}, # ~1046 m S
	{"id": "n114", "mesh": "m05", "scale": 300.0, "site": Vector2(10410.8, -13530.9), "yaw": 1.28}, # ~540 m G
	{"id": "n115", "mesh": "m03", "scale": 382.0, "site": Vector2(10692.7, -23851.1), "yaw": 5.07, "mirror": true, "snow": 0.19}, # ~1061 m S
	{"id": "n116", "mesh": "m06", "scale": 300.0, "site": Vector2(10517.7, -15013.9), "yaw": 0.07, "mirror": true}, # ~581 m G
	{"id": "n117", "mesh": "m11", "scale": 398.0, "site": Vector2(10792.1, -28481.9), "yaw": 3.07, "snow": 0.16}, # ~1058 m S
	{"id": "n118", "mesh": "m05", "scale": 348.0, "site": Vector2(10890.1, -6312.6), "yaw": 3.45}, # ~627 m G
	{"id": "n119", "mesh": "m05", "scale": 335.0, "site": Vector2(11575.6, -8595.1), "yaw": 5.94}, # ~602 m G
	{"id": "n120", "mesh": "m12", "scale": 305.0, "site": Vector2(11824.3, -10137.2), "yaw": 3.43}, # ~493 m G
	{"id": "n121", "mesh": "m10", "scale": 390.0, "site": Vector2(11683.3, -12800.6), "yaw": 0.09, "mirror": true}, # ~504 m G
	{"id": "n122", "mesh": "m02", "scale": 422.0, "site": Vector2(12272.7, -26348.1), "yaw": 0.35, "mirror": true, "snow": 0.17}, # ~1072 m S
	{"id": "n123", "mesh": "m12", "scale": 319.0, "site": Vector2(12418.2, -14192.0), "yaw": 5.02, "mirror": true}, # ~517 m G
	{"id": "n124", "mesh": "m04", "scale": 451.0, "site": Vector2(12246.5, -18901.9), "yaw": 3.37}, # ~874 m R
	{"id": "n125", "mesh": "m06", "scale": 300.0, "site": Vector2(12253.0, -5823.6), "yaw": 3.53}, # ~581 m G
	{"id": "n126", "mesh": "m08", "scale": 573.0, "site": Vector2(12497.8, -22352.4), "yaw": 4.54, "snow": 0.17}, # ~1129 m S
	{"id": "n127", "mesh": "m02", "scale": 442.0, "site": Vector2(12815.5, -31066.0), "yaw": 6.16, "mirror": true, "snow": 0.16}, # ~1124 m S
	{"id": "n128", "mesh": "m06", "scale": 300.0, "site": Vector2(12863.0, -11931.9), "yaw": 5.10, "mirror": true}, # ~581 m G
	{"id": "n129", "mesh": "m07", "scale": 576.0, "site": Vector2(12021.8, -16637.2), "yaw": 3.08}, # ~1039 m R
	{"id": "n130", "mesh": "m02", "scale": 392.0, "site": Vector2(14297.3, -13492.0), "yaw": 2.83}, # ~997 m R
	{"id": "n131", "mesh": "m09", "scale": 823.0, "site": Vector2(14767.9, -28376.3), "yaw": 3.38, "snow": 0.25}, # ~1438 m S+
	{"id": "n132", "mesh": "m11", "scale": 384.0, "site": Vector2(14380.3, -25353.3), "yaw": 1.96, "snow": 0.16}, # ~1021 m S
	{"id": "n133", "mesh": "m09", "scale": 625.0, "site": Vector2(14916.3, -21009.4), "yaw": 3.32, "snow": 0.18}, # ~1092 m S
	{"id": "n134", "mesh": "m10", "scale": 501.0, "site": Vector2(14509.9, -5742.4), "yaw": 0.11, "mirror": true}, # ~647 m G
	{"id": "n135", "mesh": "m06", "scale": 300.0, "site": Vector2(14697.2, -19079.5), "yaw": 4.88, "mirror": true}, # ~581 m G
	{"id": "n136", "mesh": "m03", "scale": 311.0, "site": Vector2(15204.8, -14806.6), "yaw": 4.82}, # ~864 m R
	{"id": "n137", "mesh": "m08", "scale": 522.0, "site": Vector2(15277.9, -23719.4), "yaw": 1.57, "snow": 0.17}, # ~1028 m S
	{"id": "n138", "mesh": "m05", "scale": 300.0, "site": Vector2(15597.4, -11237.0), "yaw": 4.54}, # ~540 m G
	{"id": "n139", "mesh": "m04", "scale": 489.0, "site": Vector2(15471.1, -17216.7), "yaw": 3.35}, # ~948 m R
	{"id": "n140", "mesh": "m11", "scale": 402.0, "site": Vector2(16312.2, -30644.3), "yaw": 2.76, "snow": 0.15}, # ~1069 m S
	{"id": "n141", "mesh": "m08", "scale": 548.0, "site": Vector2(16591.9, -26108.8), "yaw": 5.08, "snow": 0.20}, # ~1080 m S
	{"id": "n142", "mesh": "m10", "scale": 453.0, "site": Vector2(16575.0, -10455.8), "yaw": 5.91, "mirror": true}, # ~585 m G
	{"id": "n143", "mesh": "m05", "scale": 342.0, "site": Vector2(16614.5, -5318.8), "yaw": 3.26}, # ~615 m G
	{"id": "n144", "mesh": "m11", "scale": 399.0, "site": Vector2(16866.1, -20873.3), "yaw": 1.46, "snow": 0.19}, # ~1061 m S
	{"id": "n145", "mesh": "m05", "scale": 328.0, "site": Vector2(17408.6, -7287.6), "yaw": 5.93}, # ~591 m G
	{"id": "n146", "mesh": "m05", "scale": 301.0, "site": Vector2(17034.9, -19290.7), "yaw": 2.77}, # ~542 m G
	{"id": "n147", "mesh": "m04", "scale": 516.0, "site": Vector2(17207.6, -12919.6), "yaw": 3.03}, # ~1000 m R
	{"id": "n148", "mesh": "m08", "scale": 559.0, "site": Vector2(17370.8, -22778.8), "yaw": 4.92, "snow": 0.17}, # ~1102 m S
	{"id": "n149", "mesh": "m05", "scale": 342.0, "site": Vector2(17702.9, -18085.4), "yaw": 0.03}, # ~616 m G
	{"id": "n150", "mesh": "m03", "scale": 403.0, "site": Vector2(17637.7, -27975.5), "yaw": 6.24, "snow": 0.20}, # ~1122 m S
	{"id": "n151", "mesh": "m04", "scale": 507.0, "site": Vector2(17497.6, -15732.7), "yaw": 3.24}, # ~983 m R
	{"id": "n152", "mesh": "m12", "scale": 383.0, "site": Vector2(17942.5, -8644.5), "yaw": 3.51}, # ~619 m G
	{"id": "n153", "mesh": "m03", "scale": 390.0, "site": Vector2(18291.0, -25230.4), "yaw": 5.06, "mirror": true, "snow": 0.18}, # ~1085 m S
	{"id": "n154", "mesh": "m06", "scale": 304.0, "site": Vector2(18439.2, -6971.4), "yaw": 6.01, "mirror": true}, # ~588 m G
	{"id": "n155", "mesh": "m03", "scale": 393.0, "site": Vector2(18761.2, -30388.3), "yaw": 2.86, "snow": 0.19}, # ~1093 m S
	{"id": "n156", "mesh": "m12", "scale": 361.0, "site": Vector2(19068.9, -10217.0), "yaw": 4.69, "mirror": true}, # ~584 m G
	{"id": "n157", "mesh": "m05", "scale": 305.0, "site": Vector2(18918.7, -17203.2), "yaw": 1.60}, # ~549 m G
	{"id": "n158", "mesh": "m09", "scale": 621.0, "site": Vector2(19492.2, -20812.1), "yaw": 3.36, "snow": 0.16}, # ~1086 m S
	{"id": "n159", "mesh": "m05", "scale": 300.0, "site": Vector2(19284.4, -12513.4), "yaw": 1.31}, # ~540 m G
	{"id": "n160", "mesh": "m03", "scale": 371.0, "site": Vector2(19371.8, -26845.1), "yaw": 4.82, "mirror": true, "snow": 0.16}, # ~1030 m S
	{"id": "n161", "mesh": "m05", "scale": 300.0, "site": Vector2(19833.3, -9332.6), "yaw": 6.10}, # ~540 m G
	{"id": "n162", "mesh": "m07", "scale": 556.0, "site": Vector2(19465.7, -13982.8), "yaw": 3.10}, # ~1003 m R
	{"id": "n163", "mesh": "m06", "scale": 304.0, "site": Vector2(20501.8, -19176.6), "yaw": 4.39}, # ~588 m G
	{"id": "n164", "mesh": "m06", "scale": 305.0, "site": Vector2(20617.6, -7418.2), "yaw": 2.79}, # ~590 m G
	{"id": "n165", "mesh": "m10", "scale": 372.0, "site": Vector2(20707.8, -10008.7), "yaw": 0.07, "mirror": true}, # ~481 m G
	{"id": "n166", "mesh": "m07", "scale": 526.0, "site": Vector2(19845.2, -17420.4), "yaw": 3.25}, # ~948 m R
	{"id": "n167", "mesh": "m09", "scale": 851.0, "site": Vector2(20986.0, -28981.9), "yaw": 6.10, "snow": 0.28}, # ~1487 m S+
	{"id": "n168", "mesh": "m09", "scale": 599.0, "site": Vector2(21952.9, -24677.8), "yaw": 3.10, "snow": 0.18}, # ~1047 m S
	{"id": "n169", "mesh": "m12", "scale": 314.0, "site": Vector2(21989.6, -11190.5), "yaw": 3.46}, # ~507 m G
	{"id": "n170", "mesh": "m03", "scale": 406.0, "site": Vector2(21942.8, -20918.6), "yaw": 4.62, "mirror": true, "snow": 0.17}, # ~1129 m S
	{"id": "n171", "mesh": "m06", "scale": 300.0, "site": Vector2(22129.7, -19228.2), "yaw": 0.38, "mirror": true}, # ~581 m G
	{"id": "n172", "mesh": "m05", "scale": 329.0, "site": Vector2(22272.1, -9483.3), "yaw": 1.48}, # ~593 m G
	{"id": "n173", "mesh": "m03", "scale": 374.0, "site": Vector2(23092.9, -12869.1), "yaw": 3.44}, # ~1040 m R
	{"id": "n174", "mesh": "m12", "scale": 327.0, "site": Vector2(23036.8, -16034.8), "yaw": 1.33, "mirror": true}, # ~529 m G
	{"id": "n175", "mesh": "m03", "scale": 368.0, "site": Vector2(23302.9, -26878.0), "yaw": 2.92, "snow": 0.20}, # ~1022 m S
	{"id": "n176", "mesh": "m10", "scale": 387.0, "site": Vector2(23274.4, -10730.8), "yaw": 0.07, "mirror": true}, # ~500 m G
	{"id": "n177", "mesh": "m05", "scale": 359.0, "site": Vector2(23655.2, -7160.3), "yaw": 4.33}, # ~646 m G
	{"id": "n178", "mesh": "m07", "scale": 495.0, "site": Vector2(22765.9, -17933.8), "yaw": 2.88}, # ~893 m R
	{"id": "n179", "mesh": "m11", "scale": 541.0, "site": Vector2(24093.7, -31144.8), "yaw": 0.15, "snow": 0.25}, # ~1440 m S+
	{"id": "n180", "mesh": "m10", "scale": 388.0, "site": Vector2(24085.2, -19944.5), "yaw": 0.16, "mirror": true}, # ~501 m G
	{"id": "n181", "mesh": "m12", "scale": 305.0, "site": Vector2(24678.4, -5086.2), "yaw": 2.88}, # ~493 m G
	{"id": "n182", "mesh": "m09", "scale": 638.0, "site": Vector2(24432.1, -22598.9), "yaw": 5.95, "snow": 0.17}, # ~1115 m S
	{"id": "n183", "mesh": "m10", "scale": 414.0, "site": Vector2(24673.2, -16071.6), "yaw": 6.07, "mirror": true}, # ~535 m G
	{"id": "n184", "mesh": "m03", "scale": 518.0, "site": Vector2(24892.8, -28520.2), "yaw": 0.39, "snow": 0.25}, # ~1440 m S+
	{"id": "n185", "mesh": "m06", "scale": 300.0, "site": Vector2(24662.5, -8849.7), "yaw": 3.08}, # ~581 m G
	{"id": "n186", "mesh": "m03", "scale": 365.0, "site": Vector2(25094.6, -25191.8), "yaw": 4.65, "mirror": true, "snow": 0.18}, # ~1015 m S
	{"id": "n187", "mesh": "m06", "scale": 300.0, "site": Vector2(25730.0, -17123.8), "yaw": 0.16, "mirror": true}, # ~581 m G
	{"id": "n188", "mesh": "m04", "scale": 446.0, "site": Vector2(26099.5, -18892.1), "yaw": 5.90}, # ~865 m R
	{"id": "n189", "mesh": "m11", "scale": 515.0, "site": Vector2(26768.3, -27005.2), "yaw": 1.28, "snow": 0.29}, # ~1371 m S+
	{"id": "n190", "mesh": "m02", "scale": 398.0, "site": Vector2(27278.8, -23915.0), "yaw": 3.03, "snow": 0.16}, # ~1012 m S
	{"id": "n191", "mesh": "m08", "scale": 742.0, "site": Vector2(27339.3, -30853.7), "yaw": 4.52, "snow": 0.27}, # ~1462 m S+
	{"id": "n192", "mesh": "m12", "scale": 322.0, "site": Vector2(27910.2, -19869.9), "yaw": 0.22, "mirror": true}, # ~521 m G
	{"id": "n193", "mesh": "m06", "scale": 300.0, "site": Vector2(27847.4, -17514.0), "yaw": 0.06, "mirror": true}, # ~581 m G
	{"id": "n194", "mesh": "m02", "scale": 403.0, "site": Vector2(28159.0, -21469.8), "yaw": 1.38, "mirror": true, "snow": 0.17}, # ~1023 m S
	{"id": "n195", "mesh": "m12", "scale": 345.0, "site": Vector2(29452.2, -18306.1), "yaw": 2.93}, # ~558 m G
	{"id": "n196", "mesh": "m11", "scale": 385.0, "site": Vector2(29546.5, -27015.0), "yaw": 1.39, "snow": 0.19}, # ~1024 m S
	{"id": "n197", "mesh": "m08", "scale": 521.0, "site": Vector2(29756.5, -22434.7), "yaw": 4.72, "snow": 0.19}, # ~1026 m S
	{"id": "n198", "mesh": "m03", "scale": 385.0, "site": Vector2(30637.4, -24707.6), "yaw": 4.70, "mirror": true, "snow": 0.16}, # ~1070 m S
	{"id": "n199", "mesh": "m02", "scale": 573.0, "site": Vector2(30577.7, -28899.4), "yaw": 4.64, "mirror": true, "snow": 0.23}, # ~1456 m S+
	{"id": "n200", "mesh": "m11", "scale": 381.0, "site": Vector2(30704.4, -20689.4), "yaw": 6.06, "snow": 0.20}, # ~1014 m S
	{"id": "n201", "mesh": "m03", "scale": 404.0, "site": Vector2(31126.3, -31248.8), "yaw": 0.14, "snow": 0.19}, # ~1122 m S
	{"id": "n202", "mesh": "m08", "scale": 449.0, "site": Vector2(31279.5, -16873.8), "yaw": 1.89}, # ~884 m R
	# the east ridge (27)
	{"id": "e1", "mesh": "m03", "scale": 330.0, "site": Vector2(25160.6, 7617.6), "yaw": 2.99}, # ~918 m R
	{"id": "e2", "mesh": "m07", "scale": 511.0, "site": Vector2(25485.2, 3854.5), "yaw": 1.34}, # ~921 m R
	{"id": "e3", "mesh": "m07", "scale": 551.0, "site": Vector2(25992.9, -8042.3), "yaw": 1.31}, # ~993 m R
	{"id": "e4", "mesh": "m08", "scale": 481.0, "site": Vector2(25976.7, -10032.9), "yaw": 2.90}, # ~947 m R
	{"id": "e5", "mesh": "m05", "scale": 300.0, "site": Vector2(26433.3, -3800.6), "yaw": 4.86}, # ~540 m G
	{"id": "e6", "mesh": "m06", "scale": 300.0, "site": Vector2(26556.7, 16428.5), "yaw": 3.44, "mirror": true}, # ~581 m G
	{"id": "e7", "mesh": "m07", "scale": 488.0, "site": Vector2(26670.4, 8828.3), "yaw": 1.26}, # ~880 m R
	{"id": "e8", "mesh": "m02", "scale": 366.0, "site": Vector2(26579.6, 6738.0), "yaw": 0.16, "mirror": true}, # ~930 m R
	{"id": "e9", "mesh": "m04", "scale": 514.0, "site": Vector2(26544.1, 12785.5), "yaw": 4.45}, # ~997 m R
	{"id": "e10", "mesh": "m06", "scale": 300.0, "site": Vector2(27424.9, -16025.5), "yaw": 4.72, "mirror": true}, # ~581 m G
	{"id": "e11", "mesh": "m12", "scale": 326.0, "site": Vector2(27342.2, -6115.0), "yaw": 3.50, "mirror": true}, # ~527 m G
	{"id": "e12", "mesh": "m12", "scale": 331.0, "site": Vector2(27673.2, 15324.3), "yaw": 4.88, "mirror": true}, # ~536 m G
	{"id": "e13", "mesh": "m10", "scale": 444.0, "site": Vector2(27611.2, -8385.2), "yaw": 4.94, "mirror": true}, # ~573 m G
	{"id": "e14", "mesh": "m12", "scale": 325.0, "site": Vector2(27987.1, 8195.9), "yaw": 1.97}, # ~525 m G
	{"id": "e15", "mesh": "m02", "scale": 398.0, "site": Vector2(28585.0, -4655.4), "yaw": 1.95, "snow": 0.16}, # ~1012 m S
	{"id": "e16", "mesh": "m11", "scale": 402.0, "site": Vector2(28512.4, -12011.4), "yaw": 4.45, "snow": 0.21}, # ~1069 m S
	{"id": "e17", "mesh": "m08", "scale": 522.0, "site": Vector2(28679.3, 10645.7), "yaw": 2.74, "snow": 0.18}, # ~1028 m S
	{"id": "e18", "mesh": "m02", "scale": 585.0, "site": Vector2(28907.4, 5609.0), "yaw": 0.20, "mirror": true, "snow": 0.25}, # ~1487 m S+
	{"id": "e19", "mesh": "m03", "scale": 408.0, "site": Vector2(29326.1, -6413.6), "yaw": 3.24, "mirror": true, "snow": 0.20}, # ~1134 m S
	{"id": "e20", "mesh": "m11", "scale": 548.0, "site": Vector2(29328.6, -15416.8), "yaw": 6.16, "snow": 0.26}, # ~1457 m S+
	{"id": "e21", "mesh": "m11", "scale": 549.0, "site": Vector2(29857.6, -8476.7), "yaw": 1.70, "snow": 0.29}, # ~1462 m S+
	{"id": "e22", "mesh": "m09", "scale": 814.0, "site": Vector2(29878.5, 15220.0), "yaw": 1.52, "snow": 0.29}, # ~1423 m S+
	{"id": "e23", "mesh": "m02", "scale": 411.0, "site": Vector2(30489.8, -4205.7), "yaw": 1.19, "snow": 0.19}, # ~1044 m S
	{"id": "e24", "mesh": "m09", "scale": 817.0, "site": Vector2(30367.9, 8712.4), "yaw": 1.28, "snow": 0.27}, # ~1429 m S+
	{"id": "e25", "mesh": "m02", "scale": 566.0, "site": Vector2(30808.6, -11924.1), "yaw": 6.17, "mirror": true, "snow": 0.28}, # ~1439 m S+
	{"id": "e26", "mesh": "m09", "scale": 623.0, "site": Vector2(31135.8, 11298.7), "yaw": 4.34, "snow": 0.19}, # ~1089 m S
	{"id": "e27", "mesh": "m03", "scale": 406.0, "site": Vector2(31246.2, 4992.7), "yaw": 2.97, "snow": 0.18}, # ~1129 m S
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
