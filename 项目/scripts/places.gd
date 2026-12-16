extends RefCounted
# 每张图单独定义可行走表面、攀爬杆和小鼠出发点。坐标单位为画面像素。
const TITLES:=["低重力","气泡上升","双月洞门","穿梭列车","弹力软垫","林间滑索"]
const INFO:=["轻轻起跳就能跨过浮岛，空中停留更久","穿过蓝色气泡柱向上漂浮，向下可以潜出","靠近任意月门按 E，瞬间穿到另一端","跳上来回穿梭的列车，借它横穿街区","落在条纹软垫上弹起，按住 ↓ 可停稳","靠近高处的滑轮按 E，沿索滑下，空格可松开"]
const ROOMS:=[
	# 星环观测站
	{"walk":[Vector3(0,1672,845),Vector3(35,318,634),Vector3(402,648,496),Vector3(730,966,671),Vector3(1045,1371,578),Vector3(1410,1650,389),Vector3(69,366,333),Vector3(476,713,164),Vector3(789,1031,367),Vector3(1169,1452,187)],
	 "climb":[Vector3(170,634,845),Vector3(235,333,634),Vector3(915,367,671),Vector3(1235,187,578),Vector3(1288,578,845)],
	 "kind":["floor","den","float","float","den","float","float","float","float","den"],"spawn":4},
	# 鲸游水馆
	{"walk":[Vector3(0,1672,856),Vector3(20,348,688),Vector3(342,625,558),Vector3(564,1021,723),Vector3(1125,1395,636),Vector3(1347,1644,498),Vector3(1079,1277,381),Vector3(1415,1648,208),Vector3(68,407,448),Vector3(469,673,315),Vector3(136,477,161),Vector3(832,1027,198)],
	 "climb":[Vector3(239,448,688),Vector3(394,161,448),Vector3(511,558,856),Vector3(1197,381,636),Vector3(1516,208,498),Vector3(1443,498,856)],
	 "kind":["floor","rock","den","rock","rock","den","rock","rock","den","rock","rock","rock"],"spawn":5},
	# 听雨小筑
	{"walk":[Vector3(0,1672,878),Vector3(0,311,604),Vector3(286,484,706),Vector3(555,768,629),Vector3(838,1104,530),Vector3(1139,1396,412),Vector3(1345,1672,268),Vector3(1125,1574,687),Vector3(0,367,374),Vector3(404,646,287),Vector3(721,1016,181),Vector3(1084,1268,219)],
	 "climb":[Vector3(147,374,604),Vector3(288,604,878),Vector3(583,287,629),Vector3(993,181,530),Vector3(1334,412,687),Vector3(1517,268,687),Vector3(1167,687,878)],
	 "kind":["floor","den","rock","rock","bridge","bridge","den","den","bridge","bridge","bridge","rock"],"spawn":7},
	# 蓝调街区
	{"walk":[Vector3(0,1672,867),Vector3(16,449,665),Vector3(335,662,771),Vector3(724,1199,666),Vector3(1313,1657,549),Vector3(25,282,452),Vector3(7,391,244),Vector3(461,704,243),Vector3(1009,1354,285),Vector3(1352,1649,170),Vector3(659,977,452)],
	 "climb":[Vector3(161,452,665),Vector3(309,244,665),Vector3(594,243,771),Vector3(1140,285,665),Vector3(1452,170,549),Vector3(1553,549,867),Vector3(911,665,867)],
	 "kind":["floor","den","box","bridge","den","box","den","bridge","bridge","den","train"],"spawn":4},
	# 午后客厅
	{"walk":[Vector3(0,1672,902),Vector3(29,379,746),Vector3(507,852,644),Vector3(983,1371,772),Vector3(1353,1653,625),Vector3(119,404,533),Vector3(0,350,297),Vector3(497,710,419),Vector3(777,1064,477),Vector3(1154,1599,389),Vector3(626,925,209),Vector3(1268,1486,189)],
	 "climb":[Vector3(222,297,533),Vector3(331,533,746),Vector3(544,419,644),Vector3(778,644,902),Vector3(898,209,477),Vector3(1295,389,772),Vector3(1444,389,625),Vector3(1572,625,902)],
	 "kind":["floor","pillow","den","pillow","box","box","den","pillow","bridge","den","bridge","bridge"],"spawn":3},
	# 松湖营地
	{"walk":[Vector3(0,1672,849),Vector3(109,506,611),Vector3(367,611,401),Vector3(52,411,167),Vector3(685,1022,293),Vector3(928,1182,493),Vector3(755,999,709),Vector3(1278,1618,656),Vector3(1357,1647,435),Vector3(1214,1572,202),Vector3(523,732,682)],
	 "climb":[Vector3(190,167,611),Vector3(403,401,611),Vector3(303,611,849),Vector3(945,293,493),Vector3(969,493,709),Vector3(1438,202,435),Vector3(1518,435,656),Vector3(1352,656,849)],
	 "kind":["floor","den","bridge","den","bridge","bridge","rock","den","bridge","den","rock"],"spawn":7}
]
