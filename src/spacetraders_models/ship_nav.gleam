import gleam/dynamic/decode.{type Decoder}
import spacetraders_models/ship_nav_flight_mode.{type ShipNavFlightMode}
import spacetraders_models/ship_nav_route.{type ShipNavRoute}
import spacetraders_models/ship_nav_status.{type ShipNavStatus}
import spacetraders_models/system_symbol.{type SystemSymbol}
import spacetraders_models/waypoint_symbol.{type WaypointSymbol}

pub type ShipNav {
  ShipNav(
    system_symbol: SystemSymbol,
    waypoint_symbol: WaypointSymbol,
    route: ShipNavRoute,
    status: ShipNavStatus,
    flight_mode: ShipNavFlightMode,
  )
}

pub fn decoder() -> Decoder(ShipNav) {
  use system_symbol <- decode.field("systemSymbol", system_symbol.decoder())
  use waypoint_symbol <- decode.field(
    "waypointSymbol",
    waypoint_symbol.decoder(),
  )
  use route <- decode.field("route", ship_nav_route.decoder())
  use status <- decode.field("status", ship_nav_status.decoder())
  use flight_mode <- decode.field("flightMode", ship_nav_flight_mode.decoder())
  decode.success(ShipNav(
    system_symbol:,
    waypoint_symbol:,
    route:,
    status:,
    flight_mode:,
  ))
}
