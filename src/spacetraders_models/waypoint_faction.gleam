import gleam/dynamic/decode.{type Decoder}
import spacetraders_models/faction_symbol.{type FactionSymbol}

pub type WaypointFaction {
  WaypointFaction(symbol: FactionSymbol)
}

pub fn decoder() -> Decoder(WaypointFaction) {
  use symbol <- decode.field("symbol", faction_symbol.decoder())
  decode.success(WaypointFaction(symbol:))
}
