-- The ship symbols of the game as tab icons. usp_ships_vanilla.lua and usp_ships_swi.lua have the same form:
--   extensionId  the mod the set belongs to; without it the set is the one of the plain game
--   textPage     page of the names
--   sizes        per size: { icon without "mapst_usp_<size>_", text id, purpose, other text page }

UnassignedPlusShipSets = UnassignedPlusShipSets or {}
UnassignedPlusShipSets.vanilla = {
  textPage = 20221,
  sizes = {
    { "xs", {
      { "fight", 1011 }, { "build", nil, "build" }, { "drone_fight", 1021, "fight" }, { "drone_trade", 1021, "trade" },
    } },
    { "s", {
      { "fight", 2011 }, { "heavyfighter", 2021 }, { "scout", 2001 }, { "trade", 2041 }, { "mine", 3041 }, { "neutral", nil, "neutral" }, { "racer" },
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
