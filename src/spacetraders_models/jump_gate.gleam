import gleam/dynamic/decode.{type Decoder}
import spacetraders_models/waypoint_symbol.{type WaypointSymbol}

pub type JumpGate {
  JumpGate(symbol: WaypointSymbol, connections: List(WaypointSymbol))
}

pub fn decoder() -> Decoder(JumpGate) {
  use symbol <- decode.field("symbol", waypoint_symbol.decoder())
  use connections <- decode.field(
    "connections",
    decode.list(waypoint_symbol.decoder()),
  )
  decode.success(JumpGate(symbol:, connections:))
}
