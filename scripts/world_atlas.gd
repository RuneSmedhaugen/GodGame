extends RefCounted

const SIZE := Vector2(1600.0, 860.0)
const STARTING_REGION_ID := "first_island"
const VALLEY_POSITION := Vector2(596.0, 436.0)
const LOCAL_UNITS_PER_ATLAS_UNIT: float = 2.0

const REGIONS := [
	{
		"id": "western_continent", "name": "Western continent", "label": Vector2(310, 337),
		"color": Color("#56765c"),
		"coast": [Vector2(68, 334), Vector2(103, 254), Vector2(163, 200), Vector2(218, 207), Vector2(256, 151), Vector2(326, 161), Vector2(380, 212), Vector2(437, 204), Vector2(504, 262), Vector2(486, 310), Vector2(526, 358), Vector2(487, 408), Vector2(427, 420), Vector2(397, 470), Vector2(329, 477), Vector2(280, 446), Vector2(206, 464), Vector2(157, 427), Vector2(98, 417)],
	},
	{
		"id": "southwest_chain", "name": "Southwest islands", "label": Vector2(260, 657),
		"color": Color("#78906b"),
		"coast": [Vector2(115, 570), Vector2(153, 538), Vector2(206, 540), Vector2(231, 570), Vector2(291, 566), Vector2(338, 602), Vector2(313, 638), Vector2(247, 620), Vector2(207, 649), Vector2(158, 618)],
	},
	{
		"id": STARTING_REGION_ID, "name": "Starting island", "label": Vector2(584, 521),
		"color": Color("#8b9e61"),
		"coast": [Vector2(539, 396), Vector2(554, 369), Vector2(590, 366), Vector2(619, 386), Vector2(640, 412), Vector2(636, 439), Vector2(643, 467), Vector2(620, 497), Vector2(584, 491), Vector2(555, 470), Vector2(548, 444), Vector2(524, 425)],
	},
	{
		"id": "northern_continent", "name": "Northern continent", "label": Vector2(928, 241),
		"color": Color("#71877a"),
		"coast": [Vector2(715, 197), Vector2(747, 134), Vector2(808, 110), Vector2(842, 55), Vector2(919, 70), Vector2(964, 54), Vector2(1022, 88), Vector2(1074, 110), Vector2(1138, 159), Vector2(1121, 203), Vector2(1171, 243), Vector2(1137, 285), Vector2(1079, 270), Vector2(1034, 311), Vector2(979, 299), Vector2(938, 352), Vector2(897, 339), Vector2(871, 286), Vector2(804, 278), Vector2(766, 243), Vector2(702, 236)],
	},
	{
		"id": "eastern_continent", "name": "Eastern continent", "label": Vector2(1268, 497),
		"color": Color("#6e875e"),
		"coast": [Vector2(1026, 434), Vector2(1072, 390), Vector2(1150, 414), Vector2(1187, 367), Vector2(1251, 378), Vector2(1297, 341), Vector2(1387, 365), Vector2(1443, 416), Vector2(1501, 421), Vector2(1535, 488), Vector2(1496, 528), Vector2(1456, 521), Vector2(1422, 570), Vector2(1350, 549), Vector2(1315, 616), Vector2(1250, 619), Vector2(1208, 575), Vector2(1148, 579), Vector2(1125, 533), Vector2(1068, 518), Vector2(1047, 470)],
	},
	{
		"id": "southern_continent", "name": "Southern continent", "label": Vector2(822, 701),
		"color": Color("#88875d"),
		"coast": [Vector2(598, 688), Vector2(632, 645), Vector2(704, 644), Vector2(755, 597), Vector2(822, 616), Vector2(879, 582), Vector2(949, 619), Vector2(982, 663), Vector2(1040, 690), Vector2(1009, 733), Vector2(946, 732), Vector2(914, 775), Vector2(841, 766), Vector2(799, 795), Vector2(737, 771), Vector2(698, 737), Vector2(626, 743)],
	},
]

static func from_local(point: Vector2) -> Vector2:
	return VALLEY_POSITION + point / LOCAL_UNITS_PER_ATLAS_UNIT
