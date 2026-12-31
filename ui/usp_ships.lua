-- Names and tab icons for the ships of the game.
--   classes  per type of the game: { text id, tab icon }
--   orderAliases      current orders with the same name in the game
--   orderIconAliases  icons of orders that share one of our tab icons (mapst_usp_order_...)
--   sizes    per size: { icon without "mapst_usp_<size>_", text id, purpose }

UnassignedPlusShips = {
  textPage = 20221,
  -- Mods whose symbols on the map tell more about a ship than its class and size.
  symbolExtensions = { ["SW Interworlds"] = true },
  orderAliases = {
    Attack_Player = "Attack", CrewExchangePassive = "CrewExchange", MoveFlightbehaviour = "MoveGeneric", MoveRaceCheckpoints = "MoveGeneric",
    RecycleDefault = "Recycle", SalvageDeliver_NoTrade = "SalvageDeliver", TradeExchangeNonShip = "TradeExchange", TradeExchangePassive = "TradeExchange",
  },
  orderIconAliases = {
    order_attack_player = "order_attack", order_playerattack = "order_attack", order_collectdeployables = "order_collect", order_crewexchangepassive = "order_crewexchange",
    order_deploystaticdefensestrategy = "order_deployobjectatposition", order_deploytostation = "order_deployobjectatposition", order_equip = "order_repair",
    order_middleman = "order_traderoutine", order_miningcollect = "order_miningroutine", order_miningplayer = "order_miningroutine", order_movedie = "order_explore",
    order_moveflightbehaviour = "order_movewait", order_movegeneric = "order_movewait", order_moveracecheckpoints = "order_movewait", order_movetoobject = "order_movewait",
    order_movetoplanet = "order_movewait", order_player_docktotrade = "order_dockat", order_police = "order_patrol", order_protectship = "order_protectposition",
    order_protectstation = "order_protectposition", order_recycle = "order_recycledefault", order_salvagedeliver = "order_salvagedeliver_notrade",
    order_tradeexchangenonship = "order_tradeexchange", order_tradeexchangepassive = "order_tradeexchange", order_transferworkers = "order_transferworkersroutine",
  },
  classes = {
    personalvehicle = { 1001, "mapst_usp_xs_build" },
    police = { 1011, "mapst_usp_xs_fight" },
    xsdrone = { 1021, "mapst_usp_xs_drone_fight" },
    escapepod = { 1031 },
    lasertower = { 1041 },
    distressdrone = { 1051 },
    scout = { 2001, "mapst_usp_s_scout" },
    fighter = { 2011, "mapst_usp_s_fight" },
    heavyfighter = { 2021, "mapst_usp_s_heavyfighter" },
    interceptor = { 2031, "mapst_usp_s_fight" },
    courier = { 2041, "mapst_usp_s_trade" },
    bomber = { 3001, "mapst_usp_s_heavyfighter" },
    frigate = { 3011, "mapst_usp_m_frigate" },
    corvette = { 3021, "mapst_usp_m_corvette" },
    gunboat = { 5041, "mapst_usp_m_fight" },
    transporter = { 3031, "mapst_usp_m_trade" },
    miner = { 3041, "mapst_usp_m_mine" },
    personnelcarrier = { 3051, "mapst_usp_m_trade" },
    scavenger = { 3061, "mapst_usp_m_scavenger" },
    envoy = { 5101, "mapst_usp_m_envoy" },
    tug = { 5051, "mapst_usp_m_tug" },
    destroyer = { 4001, "mapst_usp_l_destroyer" },
    freighter = { 4011, "mapst_usp_l_trade" },
    compactor = { 5061, "mapst_usp_l_compactor" },
    explorer = { 5071, "mapst_usp_l_explorer" },
    expeditionary = { 5091, "mapst_usp_l_expeditionary" },
    carrier = { 5001, "mapst_usp_xl_carrier" },
    resupplier = { 5011, "mapst_usp_xl_neutral" },
    builder = { 5021, "mapst_usp_xl_build" },
    battleship = { 5031, "mapst_usp_xl_battleship" },
    miningrig = { 5081, "mapst_usp_xl_miningrig" },
  },
  sizes = {
    { "xs", {
      { "fight", 1011 }, { "build", nil, "build" }, { "drone_fight", 1021, "fight" }, { "drone_trade", 1021, "trade" },
    } },
    { "s", {
      { "fight", 2011 }, { "heavyfighter", 2021 }, { "scout", 2001 }, { "trade", 2041 }, { "mine", 3041 }, { "neutral", nil, "neutral" }, { "racer", nil, "racing" },
      { "drone_fight", 1021, "fight" }, { "drone_trade", 1021, "trade" }, { "drone_mine", 1021, "mine" },
    } },
    { "m", {
      { "fight", 5041 }, { "corvette", 3021 }, { "frigate", 3011 }, { "trade", 3031 }, { "mine", 3041 }, { "scavenger", 3061 }, { "envoy", 5101 },
      { "neutral", nil, "neutral" }, { "drone_trade", 1021, "trade" },
    } },
    { "l", {
      { "fight", nil, "fight" }, { "destroyer", 4001 }, { "carrier", 5001 }, { "trade", 4011 }, { "mine", 3041 }, { "scavenger", 3061 },
      { "explorer", 5071 }, { "expeditionary", 5091 }, { "neutral", nil, "neutral" },
    } },
    { "xl", {
      { "fight", nil, "fight" }, { "battleship", 5031 }, { "destroyer", 4001 }, { "carrier", 5001 }, { "build", 5021 }, { "trade", 4011 },
      { "mine", 3041 }, { "miningrig", 5081 },
    } },
  },
}
