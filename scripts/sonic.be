# Sonic-style Green Hill Zone clockface in Berry.
#
# A 64x64 HUB75 retro runner scene: vivid blue sky with drifting pixel clouds,
# green checkered hills with a brown checkerboard cliff and animated waterfall,
# blue sea horizon, scrolling brown/green checkered ground, drifting palm trees
# and sunflowers, classic spinning golden rings, and a blue hedgehog runner
# (swept-back quills, tan muzzle/belly, white gloves, red shoes with white
# straps) in a four-frame run cycle with alternating arm/leg swing. He curls
# into a spin-ball jump to collect high ring arcs, bumping the ring counter.
#
# The clock is a tiny game-style HUD in the top-left/top-right corner: a small
# gold ring icon plus size-1 HH:MM (blinking colon) and an "xNN" ring counter,
# all above y=8 and well clear of the y=54..63 notification strip. The bottom
# strip is just scrolling checker ground.

import string

# --- Palette (RGB565) -------------------------------------------------------
var SKY_TOP = 0x145F
var SKY_MID = 0x3D5F
var SKY_LOW = 0x869F
var CLOUD_W = 0xFFFE       # near-white (pure white reserved for preview lock)
var CLOUD_S = 0xC73F
var SEA_LIGHT = 0x6E5F
var SEA_MID = 0x2D1F
var SEA_DARK = 0x1C1C
var HILL_LIGHT = 0x4E49
var HILL_DARK = 0x1CC7
var SOIL_LIGHT = 0xD406
var SOIL_DARK = 0x9A83
var SOIL_EDGE = 0x5942
var GRASS_LIGHT = 0x6708
var GRASS_DARK = 0x1CC5
var WATER_MID = 0x459F
var WATER_LIGHT = 0xBF9F
var WATER_DARK = 0x245D
var GOLD = 0xFD00           # ring body (orange-gold)
var GOLD_HI = 0xFFC0        # bright yellow highlight
var GOLD_DK = 0xC300        # shadow side
var GOLD_OUT = 0x79C0       # dark outline
var HUD_SHADOW = 0x08C9
var HUD_WHITE = 0xFFFE
var HUD_TIME = 0xFFD8
var HUD_COUNT = 0xFEC8
var SONIC_D = 0x18F0        # navy outline / darkest blue
var SONIC_M = 0x39F5        # classic medium blue body
var SONIC_L = 0x631A        # light blue shading
var SONIC_H = 0x845F        # brightest blue highlight
var SONIC_T = 0xFD70        # peach muzzle, belly, arms
var SONIC_TD = 0xAB07       # brown-tan shading
var SONIC_K = 0x0000        # black pupil, nose, shoe outlines
var SONIC_G = 0x83F2        # grey gloves, cuffs, nose highlight
var SONIC_W = 0xFFFE        # white eye, gloves, piping
var SONIC_R = 0xF800        # red shoes
var SONIC_RD = 0x8000       # dark red shoe heels
var TRUNK_L = 0xB345
var TRUNK_D = 0x7203
var LEAF_L = 0x8749
var LEAF_D = 0x2D08
var SUN_Y = 0xFEC4
var SUN_O = 0xD302
var STEM_G = 0x24C5

# --- Layout / motion --------------------------------------------------------
var SONIC_X = 13
var SONIC_TOP_Y = 12          # 32px tall sprite, soles resting on y=44 ground
var RUN_SPEED = 84.0          # world scroll px/s (ground and rings share it)
var JUMP_DUR = 0.64
var JUMP_MAX = 6
var RING_GAP = 24.0           # world gap between ring formations (px)
var RING_SPAWN_X = 64.0
var RING_SPIN_MS = 80
var SPARKLE_DUR = 0.26

var CLOUD_Y = [9, 15, 12]
var WAVE_X = [4, 20, 36, 52]
var WAVE_Y = [39, 42, 40, 41]
var WAVE_W = [6, 5, 7, 4]

# --- Precomputed rectangle-run sprites [x, y, w, h, ...] --------------------
var CLOUD_RLE = [
  7, 0, 4, 1, CLOUD_W, 5, 1, 8, 1, CLOUD_W, 3, 2, 12, 1, CLOUD_W, 2, 3, 15, 1, CLOUD_W,
  1, 4, 17, 1, CLOUD_W, 0, 5, 20, 1, CLOUD_W, 1, 6, 18, 1, CLOUD_S, 2, 7, 16, 1, CLOUD_S
]

var PALM_RLE = [
  7, 0, 2, 1, LEAF_L, 4, 1, 8, 1, LEAF_L, 2, 2, 12, 1, LEAF_L, 1, 3, 6, 1, LEAF_L,
  7, 3, 2, 4, LEAF_D, 9, 3, 6, 1, LEAF_L, 0, 4, 4, 1, LEAF_L, 4, 4, 1, 1, LEAF_D,
  11, 4, 1, 1, LEAF_D, 12, 4, 4, 1, LEAF_L, 1, 5, 3, 1, LEAF_L, 12, 5, 3, 1, LEAF_L,
  2, 6, 2, 1, LEAF_L, 12, 6, 2, 1, LEAF_L, 6, 7, 1, 4, TRUNK_D, 7, 7, 2, 4, TRUNK_L,
  9, 7, 1, 4, TRUNK_D, 5, 11, 1, 4, TRUNK_D, 6, 11, 2, 4, TRUNK_L, 8, 11, 1, 4, TRUNK_D,
  4, 15, 1, 4, TRUNK_D, 5, 15, 2, 4, TRUNK_L, 7, 15, 1, 4, TRUNK_D, 3, 19, 1, 3, TRUNK_D,
  4, 19, 2, 3, TRUNK_L, 6, 19, 1, 3, TRUNK_D
]

var SUNFLOWER_RLE = [
  3, 0, 2, 1, SUN_Y, 2, 1, 4, 1, SUN_Y, 1, 2, 2, 2, SUN_Y, 3, 2, 2, 2, SUN_O,
  5, 2, 2, 2, SUN_Y, 2, 4, 4, 1, SUN_Y, 3, 5, 2, 1, SUN_Y, 3, 6, 2, 1, STEM_G,
  1, 7, 6, 1, STEM_G, 3, 8, 2, 5, STEM_G
]

var RING_0_RLE = [
  2, 0, 3, 2, GOLD_HI, 5, 0, 1, 3, GOLD, 1, 1, 1, 3, GOLD_HI, 6, 1, 1, 3, GOLD, 0, 2, 1, 2,
  GOLD_HI, 2, 2, 1, 1, GOLD_HI, 7, 2, 1, 2, GOLD, 0, 4, 2, 2, GOLD, 6, 4, 2, 1, GOLD_DK, 2, 5, 1,
  2, GOLD, 5, 5, 2, 2, GOLD_DK, 7, 5, 1, 1, GOLD_OUT, 1, 6, 1, 1, GOLD, 3, 6, 2, 1, GOLD_DK, 2, 7,
  4, 1, GOLD_OUT,
]

var RING_1_RLE = [
  3, 0, 2, 2, GOLD_HI, 2, 1, 1, 2, GOLD_HI, 5, 1, 1, 4, GOLD, 1, 2, 1, 2, GOLD_HI, 6, 2, 1, 2,
  GOLD, 2, 3, 1, 4, GOLD, 1, 4, 1, 2, GOLD, 6, 4, 1, 2, GOLD_DK, 5, 5, 1, 2, GOLD_DK, 3, 6, 2, 1,
  GOLD_DK, 3, 7, 2, 1, GOLD_OUT,
]

var RING_2_RLE = [
  3, 0, 2, 3, GOLD_HI, 3, 3, 2, 2, GOLD, 3, 5, 2, 2, GOLD_DK, 3, 7, 2, 1, GOLD_OUT,
]

var RING_3_RLE = [
  3, 0, 2, 2, GOLD_HI, 2, 1, 1, 2, GOLD_HI, 5, 1, 1, 4, GOLD, 1, 2, 1, 2, GOLD_HI, 6, 2, 1, 2,
  GOLD, 2, 3, 1, 4, GOLD, 1, 4, 1, 2, GOLD, 6, 4, 1, 2, GOLD_DK, 5, 5, 1, 2, GOLD_DK, 3, 6, 2, 1,
  GOLD_DK, 3, 7, 2, 1, GOLD_OUT,
]


var SONIC_RUN_A_RLE = [
  4104, 2083, 2101286, 43, 5242924, 2093, 2112, 1049667, 2134085, 32842, 5308491, 4227148,
  5275725, 5198, 2145, 2162788, 1048686, 111, 3181680, 2097268, 117, 2131074, 2099333, 1081480,
  137, 1048714, 5243020, 1048717, 32910, 3145871, 3212436, 150, 161, 2097317, 1049766, 1048745,
  3242, 2097327, 2224, 3145907, 3178678, 183, 2243, 1048774, 3271, 1212619, 2099404, 1231,
  8585425, 1234, 2097367, 5348, 1147114, 2131180, 1262, 8519920, 8388850, 1267, 3145973, 100598,
  2305, 2133252, 1288, 98574, 8454415, 6456594, 98580, 2130197, 33056, 2099489, 1081640, 98601,
  1114412, 2130221, 321, 2101570, 1048903, 1081685, 33123, 1050980, 66919, 33130, 5243245, 33135,
  374, 7374199, 388, 1048965, 33158, 5244299, 4261261, 33168, 4260244, 5243285, 6324630, 421,
  1049001, 5276074, 4228523, 4227503, 433, 4227509, 6292919, 452, 2101701, 4197840, 4194774,
  6291927, 1506, 2101732, 34281, 5250539, 10488307, 5243382, 513, 2102786, 520, 523, 1049100,
  5250573, 1570, 2097700, 2597, 5245480, 4227627, 2097708, 5247533, 1604, 5276230, 4197959,
  5244492, 4229710, 5244497, 1634, 6293092, 4195943, 5245545, 4194924, 5374573, 4260465, 5310066,
  6324852, 6292099, 8455812, 6292102, 4194951, 5276296, 2098825, 5244555, 5341838, 4228751,
  6390421, 6324898, 8389283, 7406246, 6324903, 1050281, 5243563, 4194988, 7340724, 7373507,
  6292168, 713, 1050314, 5243596, 5276367, 4195024, 10487505, 5243603, 6324948, 10584802,
  7341796, 9438951, 6357737, 2794, 5244656, 6293234, 10519297, 6294275, 9437958, 7341831, 33551,
  1050384, 33554, 10486563, 9439012, 6294310, 816, 1049393, 6292289, 6294339, 9438022, 6293319,
  8391503, 7407442, 6294372, 8391534, 7373681, 6292368, 6292372, 10520493, 9470895, 8389552,
  9443249, 9443280, 6325206, 6300653,
]

var SONIC_RUN_B_RLE = [
  4136, 2115, 2101318, 75, 5242956, 2125, 2144, 1049699, 2134117, 32874, 5308523, 4227180,
  5275757, 5230, 2177, 2162820, 1048718, 143, 3181712, 2097300, 149, 2131106, 2099365, 1081512,
  169, 1048746, 5243052, 1048749, 32942, 3145903, 3212468, 182, 193, 2097349, 1049798, 1048777,
  3274, 2097359, 2256, 3145939, 3178710, 215, 2275, 1048806, 3303, 1212651, 2099436, 1263,
  8585457, 1266, 2097399, 5380, 1147146, 2131212, 1294, 8519952, 8388882, 1299, 3146005, 100630,
  2337, 2133284, 1320, 98606, 8454447, 6456626, 98612, 2130229, 33088, 2099521, 1081672, 98633,
  1114444, 2130253, 353, 2101602, 1048935, 1081717, 33155, 1051012, 66951, 33162, 5243277, 33167,
  406, 7374231, 420, 1048997, 33190, 5244331, 4261293, 33200, 4260276, 5243317, 6324662, 453,
  1049033, 5276106, 4228555, 4227535, 465, 4227541, 6292951, 484, 2101733, 4197872, 4194806,
  6291959, 1538, 2101764, 34313, 5250571, 10488339, 5243414, 545, 2102818, 552, 555, 1049132,
  5250605, 1602, 2097732, 35397, 2165320, 5243467, 2097740, 5280333, 612, 4227691, 5243500,
  5276274, 6293108, 1666, 1051268, 66183, 4198028, 5244560, 6292115, 8455828, 6292118, 1699,
  1050277, 1049256, 2098857, 5246635, 4197039, 6324914, 8389299, 7406262, 6324919, 10584770,
  6292163, 9503428, 1733, 712, 1050313, 5243595, 4195020, 5247693, 7373523, 10519265, 9437923,
  9438949, 7341799, 745, 1050346, 5246700, 4195056, 10486513, 5243634, 7341812, 10486531,
  9437957, 6295302, 2826, 5247757, 6295314, 6292257, 6294307, 9437990, 6293287, 33581, 1083182,
  33584, 6294340, 8391533, 7407472, 8391564, 7373711, 6292398, 6292402, 10520523, 9470925,
  8389582, 9443279, 9443310, 6292468,
]

var SONIC_RUN_C_RLE = [
  4104, 2083, 2101286, 43, 5242924, 2093, 2112, 1049667, 2134085, 32842, 5308491, 4227148,
  5275725, 5198, 2145, 2162788, 1048686, 111, 3181680, 2097268, 117, 2131074, 2099333, 1081480,
  137, 1048714, 5243020, 1048717, 32910, 3145871, 3212436, 150, 161, 2097317, 1049766, 1048745,
  3242, 2097327, 2224, 3145907, 3178678, 183, 2243, 1048774, 3271, 1212619, 2099404, 1231,
  8585425, 1234, 2097367, 5348, 1147114, 2131180, 1262, 8519920, 8388850, 1267, 3145973, 100598,
  2305, 2133252, 1288, 98574, 8454415, 6456594, 98580, 2130197, 33056, 2099489, 1081640, 98601,
  1114412, 2130221, 321, 2101570, 1048903, 1081685, 33123, 1050980, 66919, 33130, 5243245, 33135,
  374, 7374199, 388, 1048965, 33158, 5244299, 4261261, 33168, 4260244, 5243285, 6324630, 421,
  1049001, 5276074, 4228523, 4227503, 433, 4227509, 6292919, 452, 2101701, 4197840, 4194774,
  6291927, 1506, 2101732, 34281, 5250539, 10488307, 5243382, 513, 2102786, 520, 523, 1049100,
  5250573, 1570, 2097700, 35365, 2165288, 5243435, 2097708, 5280301, 580, 4227659, 5243468,
  5276242, 6293076, 1634, 1051236, 66151, 4197996, 5244528, 6292083, 8455796, 6292086, 1667,
  1050245, 1049224, 2098825, 5246603, 4197007, 6324882, 8389267, 7406230, 6324887, 6324899,
  7340708, 1701, 680, 1050281, 5243563, 4194988, 5247661, 7373491, 6357700, 7340741, 6325958,
  7340744, 713, 1050314, 5246668, 4195024, 10486481, 5243602, 7341780, 6292197, 6293224, 2794,
  5247725, 6294259, 10584835, 9503493, 7341830, 9438984, 6357770, 6924, 10519330, 9437988,
  9439014, 7341864, 4910, 10486596, 9438022, 6294343, 8391503, 7407442, 6292322, 6294372,
  9438055, 6293352, 8391534, 7373681, 6294405, 6292368, 6292372, 10520493, 9470895, 8389552,
  9443249, 9443280, 6325206, 6300653,
]

var SONIC_RUN_D_RLE = [
  4136, 2115, 2101318, 75, 5242956, 2125, 2144, 1049699, 2134117, 32874, 5308523, 4227180,
  5275757, 5230, 2177, 2162820, 1048718, 143, 3181712, 2097300, 149, 2131106, 2099365, 1081512,
  169, 1048746, 5243052, 1048749, 32942, 3145903, 3212468, 182, 193, 2097349, 1049798, 1048777,
  3274, 2097359, 2256, 3145939, 3178710, 215, 2275, 1048806, 3303, 1212651, 2099436, 1263,
  8585457, 1266, 2097399, 5380, 1147146, 2131212, 1294, 8519952, 8388882, 1299, 3146005, 100630,
  2337, 2133284, 1320, 98606, 8454447, 6456626, 98612, 2130229, 33088, 2099521, 1081672, 98633,
  1114444, 2130253, 353, 2101602, 1048935, 1081717, 33155, 1051012, 66951, 33162, 5243277, 33167,
  406, 7374231, 420, 1048997, 33190, 5244331, 4261293, 33200, 4260276, 5243317, 6324662, 453,
  1049033, 5276106, 4228555, 4227535, 465, 4227541, 6292951, 484, 2101733, 4197872, 4194806,
  6291959, 1538, 2101764, 34313, 5250571, 10488339, 5243414, 545, 2102818, 552, 555, 1049132,
  5250605, 1602, 2097732, 2629, 5245512, 4227659, 2097740, 5247565, 1636, 5276262, 4197991,
  5244524, 4229742, 5244529, 1666, 6293124, 4195975, 5245577, 4194956, 5374605, 4260497, 5310098,
  6292131, 8455844, 6292134, 4194983, 5276328, 2098857, 5244587, 5341870, 4228783, 6324930,
  8389315, 7406278, 6390471, 1050313, 5243595, 4195020, 7373539, 9437928, 745, 1050346, 5243628,
  5276399, 4195056, 10487537, 5243635, 10519298, 7341828, 7341832, 2826, 5244688, 6294307,
  9437990, 6294312, 36652, 6292290, 10486595, 6294340, 9438023, 6293320, 6294373, 8391532,
  7407471, 8391563, 7373710, 6292397, 6292401, 10520522, 9470924, 8389581, 9443278, 9443309,
  6292467,
]

var SONIC_BALL_A_RLE = [
  65712, 2100489, 2317, 1048848, 33041, 2341, 2097448, 3148073, 2229548, 1049902, 304, 326,
  2163015, 3180872, 2228555, 2130254, 8423759, 5243218, 4194674, 5243251, 6293892, 2132360,
  5341582, 4295055, 6325650, 5341588, 6324643, 7409060, 6422978, 6422984, 2098633, 2097612,
  1278413, 4228562, 9503203, 1183209, 2549, 9473540, 1212942, 5243407, 4196880, 5243411, 2580,
  1180207, 5245488, 1049139, 564, 6357571, 9439812, 6357575, 1051216, 33363, 6326884, 33384,
  1050224, 33394, 33417, 1051274, 1049232, 33425, 677, 682, 1050283, 688, 6300360, 750, 1049327,
  66288, 783,
]

var SONIC_BALL_B_RLE = [
  65706, 203, 1048811, 236, 2100489, 2317, 2097448, 3148073, 2164012, 1049902, 1328, 33077,
  2097479, 5243208, 8423753, 2163022, 1377615, 3409, 5243239, 4358504, 1311089, 2418, 6325638,
  4295049, 5341580, 2130317, 1081746, 403, 6293908, 1311150, 7409075, 6324663, 34244, 5276102,
  4227527, 1278413, 6422994, 6423000, 483, 9503223, 33286, 5243399, 4195849, 5243403, 1212940,
  9473555, 1049127, 5245480, 1180203, 33351, 1051208, 6357587, 9439828, 6357591, 33384, 1050217,
  33394, 6326900, 33417, 1049226, 33425, 682, 1049263, 688, 2739, 6300360, 66282,
]


# Static mid-ground: green checkered hills + brown cliff checker + waterfall
# base strip. Absolute screen coords, drawn at (0, 0).
var HILLS_RLE = [
  10, 23, 6, 1, HILL_LIGHT, 16, 23, 8, 1, HILL_DARK, 24, 23, 1, 1, HILL_LIGHT,
  8, 24, 8, 5, HILL_DARK, 16, 24, 8, 5, HILL_LIGHT, 24, 24, 3, 1, HILL_DARK,
  6, 25, 2, 1, HILL_LIGHT, 24, 25, 5, 1, HILL_DARK, 4, 26, 4, 1, HILL_LIGHT,
  24, 26, 7, 1, HILL_DARK, 3, 27, 5, 1, HILL_LIGHT, 24, 27, 8, 5, HILL_DARK,
  2, 28, 6, 1, HILL_LIGHT, 32, 28, 1, 1, HILL_LIGHT, 1, 29, 3, 1, HILL_LIGHT,
  4, 29, 4, 3, SOIL_DARK, 8, 29, 4, 3, SOIL_LIGHT, 12, 29, 4, 3, SOIL_DARK,
  16, 29, 4, 15, WATER_MID, 20, 29, 4, 3, HILL_LIGHT, 32, 29, 2, 1, HILL_LIGHT,
  51, 29, 5, 1, HILL_LIGHT, 56, 29, 6, 1, HILL_DARK, 0, 30, 4, 2, HILL_LIGHT,
  32, 30, 3, 1, HILL_LIGHT, 49, 30, 7, 1, HILL_LIGHT, 56, 30, 8, 2, HILL_DARK,
  32, 31, 4, 1, HILL_LIGHT, 48, 31, 8, 1, HILL_LIGHT, 0, 32, 4, 8, HILL_DARK,
  4, 32, 4, 4, SOIL_LIGHT, 8, 32, 4, 4, SOIL_DARK, 12, 32, 4, 4, SOIL_LIGHT,
  20, 32, 4, 8, HILL_DARK, 24, 32, 8, 8, HILL_LIGHT, 32, 32, 4, 1, HILL_DARK,
  47, 32, 1, 1, HILL_LIGHT, 48, 32, 8, 8, HILL_DARK, 56, 32, 8, 8, HILL_LIGHT,
  32, 33, 5, 1, HILL_DARK, 46, 33, 2, 1, HILL_LIGHT, 32, 34, 6, 3, HILL_DARK,
  45, 34, 3, 1, HILL_LIGHT, 44, 35, 4, 2, HILL_LIGHT, 4, 36, 4, 4, SOIL_DARK,
  8, 36, 4, 4, SOIL_LIGHT, 12, 36, 4, 4, SOIL_DARK, 32, 37, 7, 3, HILL_DARK,
  43, 37, 5, 3, HILL_LIGHT, 0, 40, 4, 4, HILL_LIGHT, 4, 40, 4, 4, SOIL_LIGHT,
  8, 40, 4, 4, SOIL_DARK, 12, 40, 4, 4, SOIL_LIGHT, 20, 40, 4, 4, HILL_LIGHT,
  24, 40, 8, 4, HILL_DARK, 32, 40, 8, 4, HILL_LIGHT, 42, 40, 6, 4, HILL_DARK,
  48, 40, 8, 4, HILL_LIGHT, 56, 40, 8, 4, HILL_DARK
]


# --- Runtime state (reset in setup) -----------------------------------------
var last_ms = 0
var scroll_ground = 0.0
var scroll_cloud = 0.0
var scroll_far = 0.0
var scroll_mid = 0.0
var scroll_water = 0.0
var wf_scroll = 0.0
var rings = []                # each entry: [x, y] top-left of 8x8 ring sprite
var sparkles = []             # each entry: [cx, cy, age_seconds]
var ring_spawn_timer = 0.0
var next_formation = 1        # 0 = low line, 1 = high arc
var jump_active = false
var jump_elapsed = 0.0
var jump_height = 0
var sonic_y = 20
var ring_count = 0
var initial_x = 0

def draw_rle(x, y, data)
  var i = 0
  var n = size(data)
  while i < n
    cw_fill_rect(x + data[i], y + data[i + 1], data[i + 2], data[i + 3], data[i + 4])
    i = i + 5
  end
end

var SONIC_PAL = [SONIC_D, SONIC_M, SONIC_L, SONIC_H, SONIC_T, SONIC_TD, SONIC_K, SONIC_G, SONIC_W, SONIC_R, SONIC_RD]

# Compact packed-rectangle sprites: x | y<<5 | (w-1)<<10 | (h-1)<<15 | color<<20
def draw_sprite(x, y, data)
  var i = 0
  var n = size(data)
  while i < n
    var code = data[i]
    var ci = (code >> 20) & 15
    cw_fill_rect(x + (code & 31), y + ((code >> 5) & 31), ((code >> 10) & 31) + 1, ((code >> 15) & 31) + 1, SONIC_PAL[ci])
    i = i + 1
  end
end

def draw_clouds()
  var off = int(scroll_cloud) % 96
  var i = 0
  while i < 3
    var x = (i * 36 + 8 - off) % 96
    if x < 0
      x = x + 96
    end
    x = x - 20
    if x > -20 && x < 64
      draw_rle(x, CLOUD_Y[i], CLOUD_RLE)
    end
    i = i + 1
  end
end

def draw_sea_and_hills()
  cw_fill_rect(0, 36, 64, 8, SEA_MID)
  cw_fill_rect(0, 36, 64, 2, SEA_LIGHT)
  var wo = int(scroll_water) % 64
  var k = 0
  while k < 4
    var wx = (WAVE_X[k] - wo) % 64
    if wx < 0
      wx = wx + 64
    end
    cw_fill_rect(wx, WAVE_Y[k], WAVE_W[k], 1, WATER_LIGHT)
    k = k + 1
  end
  draw_rle(0, 0, HILLS_RLE)
  # Animated waterfall streaks over the static blue strip (x=16..19).
  cw_fill_rect(16, 29, 4, 1, WATER_LIGHT)
  var wf = int(wf_scroll) % 15
  cw_fill_rect(17, 29 + wf, 1, 3, WATER_LIGHT)
  cw_fill_rect(18, 29 + ((wf + 8) % 15), 1, 2, CLOUD_W)
end

def draw_ground()
  cw_fill_rect(0, 44, 64, 2, GRASS_LIGHT)
  cw_fill_rect(0, 46, 64, 1, GRASS_DARK)
  cw_fill_rect(0, 47, 64, 1, SOIL_EDGE)
  var off = int(scroll_ground) % 16
  var x = -off
  var col = 0
  while x < 64
    var r = 0
    while r < 2
      var c = SOIL_LIGHT
      if ((col + r) % 2) == 1
        c = SOIL_DARK
      end
      cw_fill_rect(x, 48 + r * 8, 8, 8, c)
      r = r + 1
    end
    x = x + 8
    col = col + 1
  end
end

def draw_shadow()
  var shw = 16 - jump_height
  if shw < 6
    shw = 6
  end
  var shx = SONIC_X + 15 - int(shw / 2)
  cw_fill_rect(shx, 44, shw, 1, GRASS_DARK)
end

def draw_palms()
  var off = int(scroll_far) % 88
  var i = 0
  while i < 2
    var x = (i * 44 + 10 - off) % 88
    if x < 0
      x = x + 88
    end
    x = x - 16
    if x > -16 && x < 64
      draw_rle(x, 22, PALM_RLE)
    end
    i = i + 1
  end
end

def draw_sunflowers()
  var off = int(scroll_mid) % 72
  var i = 0
  while i < 2
    var x = (i * 36 + 20 - off) % 72
    if x < 0
      x = x + 72
    end
    x = x - 8
    if x > -8 && x < 64
      draw_rle(x, 31, SUNFLOWER_RLE)
    end
    i = i + 1
  end
end

def spawn_formation(which, x0)
  var i = 0
  if which == 0
    # low line: rolls through the runner's body
    var xs = [0, 12, 24, 36]
    while i < 4
      rings.push([x0 + xs[i], 34.0])
      i = i + 1
    end
    return 44.0
  else
    # high arc: center ring needs a spin-ball jump; edges are reachable too
    var xs = [0, 12, 24, 36, 48]
    var ys = [24.0, 20.0, 17.0, 20.0, 24.0]
    while i < 5
      rings.push([x0 + xs[i], ys[i]])
      i = i + 1
    end
    return 56.0
  end
end

def draw_ring_frame(x, y, sf)
  if sf == 0
    draw_rle(x, y, RING_0_RLE)
  elif sf == 1
    draw_rle(x, y, RING_1_RLE)
  elif sf == 2
    draw_rle(x, y, RING_2_RLE)
  else
    draw_rle(x, y, RING_3_RLE)
  end
end

def draw_rings(now)
  var sf = int(now / RING_SPIN_MS) % 4
  var i = 0
  while i < size(rings)
    var x = int(rings[i][0])
    var y = int(rings[i][1])
    if x > -8 && x < 64
      draw_ring_frame(x, y, sf)
    end
    i = i + 1
  end
end

def draw_sonic(now)
  if jump_active
    var bf = int(now / 55) % 2
    if bf == 0
      draw_sprite(SONIC_X, sonic_y, SONIC_BALL_A_RLE)
    else
      draw_sprite(SONIC_X, sonic_y, SONIC_BALL_B_RLE)
    end
  else
    var lf = int(now / 65) % 4
    if lf == 0
      draw_sprite(SONIC_X, sonic_y, SONIC_RUN_A_RLE)
    elif lf == 1
      draw_sprite(SONIC_X, sonic_y, SONIC_RUN_B_RLE)
    elif lf == 2
      draw_sprite(SONIC_X, sonic_y, SONIC_RUN_C_RLE)
    else
      draw_sprite(SONIC_X, sonic_y, SONIC_RUN_D_RLE)
    end
  end
end

def draw_sparkles()
  var i = 0
  while i < size(sparkles)
    var sx = int(sparkles[i][0])
    var sy = int(sparkles[i][1])
    var age = sparkles[i][2]
    var r = 1 + int(age * 22.0)
    if r > 5
      r = 5
    end
    cw_fill_rect(sx - r, sy, r * 2 + 1, 1, GOLD_HI)
    cw_fill_rect(sx, sy - r, 1, r * 2 + 1, HUD_WHITE)
    cw_fill_rect(sx - 1, sy - 1, 3, 3, GOLD_HI)
    cw_fill_rect(sx, sy, 1, 1, HUD_WHITE)
    i = i + 1
  end
end

# 16-bit italic HUD digits: 6x8, 2px strokes, top three rows sheared right.
var HUD_DIGITS = [
  [30, 51, 51, 51, 51, 51, 51, 30],   # 0
  [12, 28, 12, 12, 12, 12, 12, 30],   # 1
  [30, 51,  3,  6, 12, 24, 48, 63],   # 2
  [30, 51,  3, 14,  3,  3, 51, 30],   # 3
  [ 6, 14, 30, 54, 63,  6,  6,  6],   # 4
  [63, 48, 48, 62,  3,  3, 51, 30],   # 5
  [30, 51, 48, 62, 51, 51, 51, 30],   # 6
  [63,  3,  6,  6, 12, 12, 12, 12],   # 7
  [30, 51, 51, 30, 51, 51, 51, 30],   # 8
  [30, 51, 51, 51, 31,  3, 51, 30]    # 9
]
var HUD_X_ROWS = [17, 27, 14, 4, 14, 27, 17, 0]

def draw_hud_glyph(x, y, rows, w, col, shadow)
  var r = 0
  var h = size(rows)
  while r < h
    var bits = rows[r]
    var shift = 0
    if r < 3
      shift = 1
    end
    # drop shadow one pixel down-right
    var c = 0
    while c < w
      if ((bits >> (w - 1 - c)) & 1) != 0
        var s0 = c
        while c < w && ((bits >> (w - 1 - c)) & 1) != 0
          c = c + 1
        end
        cw_fill_rect(x + s0 + shift + 1, y + r + 1, c - s0, 1, shadow)
      else
        c = c + 1
      end
    end
    # bright foreground
    c = 0
    while c < w
      if ((bits >> (w - 1 - c)) & 1) != 0
        var m0 = c
        while c < w && ((bits >> (w - 1 - c)) & 1) != 0
          c = c + 1
        end
        cw_fill_rect(x + m0 + shift, y + r, c - m0, 1, col)
      else
        c = c + 1
      end
    end
    r = r + 1
  end
end

def draw_hud_digit(x, y, d, col, shadow)
  draw_hud_glyph(x, y, HUD_DIGITS[d], 6, col, shadow)
end

def draw_hud(cur_hour, cur_minute, cur_second)
  # spinning gold ring icon (7x7 at x1..7, y1..7)
  cw_fill_rect(3, 1, 3, 1, GOLD_HI)
  cw_fill_rect(2, 2, 2, 1, GOLD_HI)
  cw_fill_rect(4, 2, 3, 1, GOLD)
  cw_fill_rect(1, 3, 2, 3, GOLD)
  cw_fill_rect(6, 3, 2, 3, GOLD_DK)
  cw_fill_rect(2, 6, 3, 1, GOLD)
  cw_fill_rect(5, 6, 2, 1, GOLD_DK)
  cw_fill_rect(3, 7, 3, 1, GOLD_OUT)

  # bold italic HUD time: HH:MM
  draw_hud_digit(9, 1, int(cur_hour / 10), HUD_TIME, HUD_SHADOW)
  draw_hud_digit(16, 1, cur_hour % 10, HUD_TIME, HUD_SHADOW)
  if (cur_second % 2) == 0
    cw_fill_rect(26, 5, 2, 2, HUD_SHADOW)
    cw_fill_rect(26, 8, 2, 2, HUD_SHADOW)
    cw_fill_rect(25, 4, 2, 2, HUD_TIME)
    cw_fill_rect(25, 7, 2, 2, HUD_TIME)
  end
  draw_hud_digit(28, 1, int(cur_minute / 10), HUD_TIME, HUD_SHADOW)
  draw_hud_digit(35, 1, cur_minute % 10, HUD_TIME, HUD_SHADOW)

  # "xNN" ring counter in matching gold italic type
  draw_hud_glyph(43, 1, HUD_X_ROWS, 5, HUD_COUNT, HUD_SHADOW)
  var cnt = ring_count % 100
  draw_hud_digit(49, 1, int(cnt / 10), HUD_COUNT, HUD_SHADOW)
  draw_hud_digit(56, 1, cnt % 10, HUD_COUNT, HUD_SHADOW)
end

def setup()
  last_ms = cw_millis()
  scroll_ground = 0.0
  scroll_cloud = 0.0
  scroll_far = 0.0
  scroll_mid = 0.0
  scroll_water = 0.0
  wf_scroll = 0.0
  rings = []
  sparkles = []
  ring_count = 0
  jump_active = false
  jump_elapsed = 0.0
  jump_height = 0
  sonic_y = SONIC_TOP_Y
  next_formation = 1
  # Seed the opening low line already partly on screen; next spawn is the arc.
  spawn_formation(0, 38.0)
  ring_spawn_timer = (44.0 + RING_GAP - 26.0) / RUN_SPEED
  cw_clear(SKY_TOP)
end

def update()
  var now = cw_millis()
  var dt_ms = now - last_ms
  if dt_ms < 0 || dt_ms > 150
    dt_ms = 32
  end
  last_ms = now
  var ds = dt_ms / 1000.0

  scroll_ground = scroll_ground + RUN_SPEED * ds
  scroll_cloud = scroll_cloud + 4.0 * ds
  scroll_far = scroll_far + 13.0 * ds
  scroll_mid = scroll_mid + 27.0 * ds
  scroll_water = scroll_water + 10.0 * ds
  wf_scroll = wf_scroll + 36.0 * ds

  # Spawn formations so the world stays populated with even gaps.
  ring_spawn_timer = ring_spawn_timer - ds
  while ring_spawn_timer <= 0.0
    var fw = spawn_formation(next_formation, RING_SPAWN_X)
    next_formation = 1 - next_formation
    ring_spawn_timer = ring_spawn_timer + (fw + RING_GAP) / RUN_SPEED
  end

  # Scroll rings with the ground and start a jump for incoming high centers.
  var want_jump = false
  var i = 0
  while i < size(rings)
    rings[i][0] = rings[i][0] - RUN_SPEED * ds
    var ry = rings[i][1]
    var rx = rings[i][0]
    if !jump_active && ry <= 18.0 && rx >= 44.0 && rx <= 50.0
      want_jump = true
    end
    i = i + 1
  end
  if want_jump
    jump_active = true
    jump_elapsed = 0.0
  end

  # Jump arc / spin-ball physics.
  if jump_active
    jump_elapsed = jump_elapsed + ds
    if jump_elapsed >= JUMP_DUR
      jump_active = false
      jump_elapsed = 0.0
      jump_height = 0
    else
      var u = jump_elapsed / JUMP_DUR
      jump_height = int(4.0 * JUMP_MAX * u * (1.0 - u) + 0.5)
    end
  end
  sonic_y = SONIC_TOP_Y - jump_height

  # Collect rings touched while running or inside the spin ball.
  i = size(rings) - 1
  while i >= 0
    var rx = rings[i][0]
    var ry = rings[i][1]
    var cx = rx + 3.5
    var cy = ry + 3.5
    var hit = false
    if jump_active
      var bx = SONIC_X + 13
      var by = sonic_y + 15
      if cx >= bx - 10 && cx <= bx + 10 && cy >= by - 9 && cy <= by + 9
        hit = true
      end
    else
      if cx >= SONIC_X + 3 && cx <= SONIC_X + 23 && cy >= sonic_y + 15 && cy <= sonic_y + 29
        hit = true
      end
    end
    if hit
      sparkles.push([cx, cy, 0.0])
      ring_count = (ring_count + 1) % 100
      rings.remove(i)
    elif rx < -10.0
      rings.remove(i)
    end
    i = i - 1
  end

  # Update / expire sparkle particles.
  i = size(sparkles) - 1
  while i >= 0
    sparkles[i][2] = sparkles[i][2] + ds
    if sparkles[i][2] > SPARKLE_DUR
      sparkles.remove(i)
    end
    i = i - 1
  end

  # Sky gradient
  cw_fill_rect(0, 0, 64, 18, SKY_TOP)
  cw_fill_rect(0, 18, 64, 9, SKY_MID)
  cw_fill_rect(0, 27, 64, 9, SKY_LOW)

  draw_clouds()
  draw_sea_and_hills()
  draw_ground()
  draw_shadow()
  draw_palms()
  draw_sunflowers()
  draw_rings(now)
  draw_sonic(now)
  draw_sparkles()
  draw_hud(cw_hour(), cw_minute(), cw_second())
  # Single pure-white corner pixel: keeps pure white as the last GIF palette
  # entry so the host preview's delta-frame optimizer doesn't black out the
  # near-white clouds/eyes/shoes on frames after the first.
  cw_fill_rect(63, 63, 1, 1, 0xFFFF)
end
