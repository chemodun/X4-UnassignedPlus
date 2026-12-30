-- The ship symbols of Star Wars Interworlds as tab icons. usp_ships_vanilla.lua and usp_ships_swi.lua have the same form:
--   extensionId  the mod the set belongs to; without it the set is the one of the plain game
--   textPage     page of the names
--   classes      per type of the game: { text id, tab icon, other text page than 20221 }
--   symbolClasses  per size and symbol on the map: the class that replaces the type of the game
--   sizes        per size: { icon without "mapst_usp_<size>_", text id, purpose, other text page }

UnassignedPlusShipSets = UnassignedPlusShipSets or {}

local classes = {
  frigate          = { 3011, "mapst_usp_l_sw_frigate" },
  sw_patrolboat    = { 620010, "mapst_usp_m_sw_lancer", 999840 },
  sw_yacht         = { 620020, "mapst_usp_m_sw_yacht3000", 999840 },
  sw_cruiser       = { 620030, "mapst_usp_l_fight", 999840 },
  sw_heavycruiser  = { 620040, "mapst_usp_l_fight", 999840 },
  sw_escortcarrier = { 620050, "mapst_usp_l_carrier", 999840 },
  sw_interdictor   = { 620120, "mapst_usp_l_sw_interdictor", 999840 },
  sw_stardestroyer = { 620070, "mapst_usp_xl_fight", 999840 },
  sw_battlecruiser = { 620080, "mapst_usp_xl_sw_xxl", 999840 },
  sw_dreadnaught   = { 620090, "mapst_usp_xl_sw_ssd", 999840 },
  sw_fleetcarrier  = { 620100, "mapst_usp_xl_carrier", 999840 },
  sw_starcruiser   = { 620110, "mapst_usp_xl_fight", 999840 },
}
for class, entry in pairs(UnassignedPlusShipSets.vanilla.classes) do classes[class] = classes[class] or entry end

UnassignedPlusShipSets.swi = {
  extensionId = "SW Interworlds",
  textPage = 999840,
  classes = classes,
  symbolClasses = {
    m = {
      ship_m_sw_patrol = "sw_patrolboat", ship_sw_firespray = "sw_patrolboat", ship_m_sw_lancer = "sw_patrolboat",
      ship_m_sw_yacht = "sw_yacht", ship_m_sw_yacht3000 = "sw_yacht", ship_m_sw_nubian = "sw_yacht",
    },
    l = {
      ship_l_sw_frigate = "frigate", ship_l_sw_cruiser = "sw_cruiser", ship_l_sw_heavycruiser = "sw_heavycruiser",
      ship_l_sw_escortcarrier = "sw_escortcarrier", ship_l_sw_interdictor = "sw_interdictor",
    },
    xl = {
      ship_xl_sw_destroyer = "destroyer", ship_xl_sw_stardestroyer = "sw_stardestroyer", ship_xl_sw_xxl = "sw_battlecruiser",
      ship_xl_sw_xxxl = "sw_dreadnaught", ship_xxxl_ssd = "sw_dreadnaught", ship_xl_sw_fleetcarrier = "sw_fleetcarrier",
      ship_xl_sw_starcruiser = "sw_starcruiser",
    },
  },
  sizes = {
    { "xs", {
      { "fight", 1011, nil, 20221 }, { "build", nil, "build" }, { "drone_fight", 1021, "fight", 20221 }, { "drone_trade", 1021, "trade", 20221 },
    } },
    { "s", {
      { "fight", 2011, nil, 20221 }, { "sw_z95", 100120 }, { "sw_awing", 100220 }, { "sw_ywing", 100320 }, { "sw_bwing", 100420 },
      { "sw_x_wing", 100620 }, { "sw_firespray", 100720 }, { "sw_tie_fighter", 100820 }, { "sw_tie_interceptor", 100920 },
      { "sw_tie_advanced", 101020 }, { "sw_tie_bomber", 101320 }, { "sw_belbulab", 101620 }, { "sw_dunelizard", 101720 }, { "sw_probe", 101920 },
      { "sw_kimogila", 102020 }, { "sw_scurrg", 102120 }, { "sw_vulture", 101820 }, { "sw_combat_shuttle", 102320 }, { "sw_small_shuttle", 103020 },
      { "sw_eta2", 102720 }, { "sw_delta7", 102820 }, { "sw_r41", 102920 }, { "sw_arc170", 103120 }, { "sw_tridroid", 103220 },
      { "sw_tie_misc", 103320 }, { "sw_kihraxz", 103420 }, { "sw_tie_fury", 103720 }, { "sw_porax38", 103920 }, { "sw_fang", 104120 },
      { "sw_n1", 104210 }, { "sw_tie_defender", 101120 }, { "sw_tie_scimitar", 104620 }, { "sw_victor", 104720 }, { "sw_scarab", 104810 },
      { "sw_vwing", 105120 }, { "sw_v19", 105220 }, { "sw_mytil", 105320 }, { "sw_tie_striker", 104520 },
    } },
    { "m", {
      { "fight", 5041, nil, 20221 }, { "mine", 3041, nil, 20221 }, { "sw_g75", 110020 }, { "sw_yt1300", 110120 }, { "sw_yt1300civ", 110121 },
      { "sw_cr90", 110320 }, { "sw_action4", 110420 }, { "sw_action4_m", 110421 }, { "sw_impgozanti_tr", 110520 }, { "sw_gozanti", 110522 },
      { "sw_gozanti_m", 110523 }, { "sw_impgozanti_cr", 110521 }, { "sw_lambda", 110620 }, { "sw_cr70", 110720 }, { "sw_cr70c", 110820 },
      { "sw_customs", 110920 }, { "sw_defender", 111020 }, { "sw_css_shuttle", 111120 }, { "sw_settie", 111220 }, { "sw_crusader", 111320 },
      { "sw_stathas", 111420 }, { "sw_stathas_m", 111421 }, { "sw_aeg", 111620 }, { "sw_aeg_t", 111621 }, { "sw_sphyrna", 111720 },
      { "sw_impraider", 111820 }, { "sw_bff", 111920 }, { "sw_vcx100", 112020 }, { "sw_dornean", 112120 }, { "sw_lancer", 112220 },
      { "sw_yv666", 112320 }, { "sw_berea", 112420 }, { "sw_nubian", 112520 }, { "sw_zh40", 112620 }, { "sw_gs80", 112720 }, { "sw_dynamic", 112820 },
      { "sw_gauntlet", 112920 }, { "sw_mantis", 113120 }, { "sw_yacht3000", 113220 }, { "sw_t6", 113320 }, { "sw_weequay", 113420 },
      { "sw_charubah", 113520 },
    } },
    { "l", {
      { "fight", nil, "fight" }, { "trade", 4011, nil, 20221 }, { "mine", 3041, nil, 20221 }, { "sw_frigate", 3011, nil, 20221 },
      { "sw_interdictor", 620120 },
    } },
    { "xl", {
      { "fight", nil, "fight" }, { "build", 5021, nil, 20221 }, { "trade", 4011, nil, 20221 }, { "sw_xxl", 620080 }, { "sw_ssd", 620090 },
    } },
  },
}
