import gleam/dynamic/decode.{type Decoder}
import gleam/json.{type Json}
import gleam/option.{type Option}
import spacetraders_models/faction.{type FactionSymbol}
import spacetraders_models/global.{type Timestamp}
import spacetraders_models/internal/identifier.{type AgentSymbol}
import spacetraders_models/market.{type ActivityLevel, type SupplyLevel}
import spacetraders_models/ship.{
  type ShipEngine, type ShipFrame, type ShipModule, type ShipMount,
  type ShipReactor, type ShipType,
}
import spacetraders_models/waypoint.{
  type WaypointOrbital, type WaypointSymbol, type WaypointType,
}

pub type System {
  System(
    constellation: Option(ConstellationSymbol),
    symbol: SystemSymbol,
    sector_symbol: SectorSymbol,
    type_: SystemType,
    x: Int,
    y: Int,
    waypoints: List(SystemWaypoint),
    factions: List(SystemFaction),
    name: Option(String),
  )
}

pub fn decoder() -> Decoder(System) {
  use constellation <- decode.optional_field(
    "constellation",
    option.None,
    decode.optional(constellation_symbol_decoder()),
  )
  use symbol <- decode.field("symbol", symbol_decoder())
  use sector_symbol <- decode.field("sectorSymbol", sector_symbol_decoder())
  use type_ <- decode.field("type", type_decoder())
  use x <- decode.field("x", decode.int)
  use y <- decode.field("y", decode.int)
  use waypoints <- decode.field("waypoints", decode.list(waypoint_decoder()))
  use factions <- decode.field("factions", decode.list(faction_decoder()))
  use name <- decode.optional_field(
    "name",
    option.None,
    decode.optional(decode.string),
  )
  decode.success(System(
    constellation:,
    symbol:,
    sector_symbol:,
    type_:,
    x:,
    y:,
    waypoints:,
    factions:,
    name:,
  ))
}

pub fn to_json(system: System) -> Json {
  let System(
    constellation:,
    symbol:,
    sector_symbol:,
    type_:,
    x:,
    y:,
    waypoints:,
    factions:,
    name:,
  ) = system
  json.object([
    #(
      "constellation",
      json.nullable(constellation, constellation_symbol_to_json),
    ),
    #("symbol", symbol_to_json(symbol)),
    #("sectorSymbol", sector_symbol_to_json(sector_symbol)),
    #("type", type_to_json(type_)),
    #("x", json.int(x)),
    #("y", json.int(y)),
    #("waypoints", json.array(waypoints, waypoint_to_json)),
    #("factions", json.array(factions, faction_to_json)),
    #("name", json.nullable(name, json.string)),
  ])
}

pub type ConstellationSymbol =
  identifier.ConstellationSymbol

pub const parse_constellation_symbol = identifier.parse_constellation_symbol

pub const constellation_symbol_decoder = identifier.constellation_symbol_decoder

pub const constellation_symbol_to_string = identifier.constellation_symbol_to_string

pub const constellation_symbol_to_json = identifier.constellation_symbol_to_json

pub type SystemSymbol =
  identifier.SystemSymbol

pub const parse_symbol = identifier.parse_system_symbol

pub const symbol_decoder = identifier.system_symbol_decoder

pub const symbol_to_string = identifier.system_symbol_to_string

pub const symbol_to_json = identifier.system_symbol_to_json

pub type SectorSymbol =
  identifier.SectorSymbol

pub const parse_sector_symbol = identifier.parse_sector_symbol

pub const sector_symbol_decoder = identifier.sector_symbol_decoder

pub const sector_symbol_to_string = identifier.sector_symbol_to_string

pub const sector_symbol_to_json = identifier.sector_symbol_to_json

pub type SystemType {
  NeutronStar
  RedStar
  OrangeStar
  BlueStar
  YoungStar
  WhiteDwarf
  BlackHole
  Hypergiant
  Nebula
  Unstable
}

pub fn parse_type(value: String) -> Result(SystemType, Nil) {
  case value {
    "NEUTRON_STAR" -> Ok(NeutronStar)
    "RED_STAR" -> Ok(RedStar)
    "ORANGE_STAR" -> Ok(OrangeStar)
    "BLUE_STAR" -> Ok(BlueStar)
    "YOUNG_STAR" -> Ok(YoungStar)
    "WHITE_DWARF" -> Ok(WhiteDwarf)
    "BLACK_HOLE" -> Ok(BlackHole)
    "HYPERGIANT" -> Ok(Hypergiant)
    "NEBULA" -> Ok(Nebula)
    "UNSTABLE" -> Ok(Unstable)
    _ -> Error(Nil)
  }
}

pub fn type_decoder() -> Decoder(SystemType) {
  use value <- decode.then(decode.string)
  case parse_type(value) {
    Ok(system_type) -> decode.success(system_type)
    Error(Nil) -> decode.failure(NeutronStar, "SystemType")
  }
}

pub fn type_to_string(system_type: SystemType) -> String {
  case system_type {
    NeutronStar -> "NEUTRON_STAR"
    RedStar -> "RED_STAR"
    OrangeStar -> "ORANGE_STAR"
    BlueStar -> "BLUE_STAR"
    YoungStar -> "YOUNG_STAR"
    WhiteDwarf -> "WHITE_DWARF"
    BlackHole -> "BLACK_HOLE"
    Hypergiant -> "HYPERGIANT"
    Nebula -> "NEBULA"
    Unstable -> "UNSTABLE"
  }
}

pub fn type_to_json(system_type: SystemType) -> Json {
  json.string(type_to_string(system_type))
}

pub type SystemFaction {
  SystemFaction(symbol: FactionSymbol)
}

pub fn faction_decoder() -> Decoder(SystemFaction) {
  use symbol <- decode.field("symbol", faction.symbol_decoder())
  decode.success(SystemFaction(symbol:))
}

pub fn faction_to_json(system_faction: SystemFaction) -> Json {
  let SystemFaction(symbol:) = system_faction
  json.object([
    #("symbol", faction.symbol_to_json(symbol)),
  ])
}

pub type SystemWaypoint {
  SystemWaypoint(
    symbol: WaypointSymbol,
    type_: WaypointType,
    x: Int,
    y: Int,
    orbitals: List(WaypointOrbital),
    orbits: Option(WaypointSymbol),
  )
}

pub fn waypoint_decoder() -> Decoder(SystemWaypoint) {
  use symbol <- decode.field("symbol", waypoint.symbol_decoder())
  use type_ <- decode.field("type", waypoint.type_decoder())
  use x <- decode.field("x", decode.int)
  use y <- decode.field("y", decode.int)
  use orbitals <- decode.field(
    "orbitals",
    decode.list(waypoint.orbital_decoder()),
  )
  use orbits <- decode.optional_field(
    "orbits",
    option.None,
    decode.optional(waypoint.symbol_decoder()),
  )
  decode.success(SystemWaypoint(symbol:, type_:, x:, y:, orbitals:, orbits:))
}

pub fn waypoint_to_json(system_waypoint: SystemWaypoint) -> Json {
  let SystemWaypoint(symbol:, type_:, x:, y:, orbitals:, orbits:) =
    system_waypoint
  json.object([
    #("symbol", waypoint.symbol_to_json(symbol)),
    #("type", waypoint.type_to_json(type_)),
    #("x", json.int(x)),
    #("y", json.int(y)),
    #("orbitals", json.array(orbitals, waypoint.orbital_to_json)),
    #("orbits", json.nullable(orbits, waypoint.symbol_to_json)),
  ])
}

pub type ScannedSystem {
  ScannedSystem(
    symbol: SystemSymbol,
    sector_symbol: SectorSymbol,
    type_: SystemType,
    x: Int,
    y: Int,
    distance: Int,
  )
}

pub fn scanned_decoder() -> Decoder(ScannedSystem) {
  use symbol <- decode.field("symbol", symbol_decoder())
  use sector_symbol <- decode.field("sectorSymbol", sector_symbol_decoder())
  use type_ <- decode.field("type", type_decoder())
  use x <- decode.field("x", decode.int)
  use y <- decode.field("y", decode.int)
  use distance <- decode.field("distance", decode.int)
  decode.success(ScannedSystem(
    symbol:,
    sector_symbol:,
    type_:,
    x:,
    y:,
    distance:,
  ))
}

pub fn scanned_to_json(scanned_system: ScannedSystem) -> Json {
  let ScannedSystem(symbol:, sector_symbol:, type_:, x:, y:, distance:) =
    scanned_system
  json.object([
    #("symbol", symbol_to_json(symbol)),
    #("sectorSymbol", sector_symbol_to_json(sector_symbol)),
    #("type", type_to_json(type_)),
    #("x", json.int(x)),
    #("y", json.int(y)),
    #("distance", json.int(distance)),
  ])
}

pub type Shipyard {
  Shipyard(
    symbol: ShipyardSymbol,
    ship_types: List(ShipType),
    transactions: Option(List(ShipyardTransaction)),
    ships: Option(List(ShipyardShip)),
    modifications_fee: Int,
  )
}

pub fn shipyard_decoder() -> Decoder(Shipyard) {
  use symbol <- decode.field("symbol", shipyard_symbol_decoder())
  use ship_types <- decode.field("shipTypes", decode.list(ship.type_decoder()))
  use transactions <- decode.optional_field(
    "transactions",
    option.None,
    decode.optional(decode.list(shipyard_transaction_decoder())),
  )
  use ships <- decode.optional_field(
    "ships",
    option.None,
    decode.optional(decode.list(shipyard_ship_decoder())),
  )
  use modifications_fee <- decode.field("modificationsFee", decode.int)
  decode.success(Shipyard(
    symbol:,
    ship_types:,
    transactions:,
    ships:,
    modifications_fee:,
  ))
}

pub type ShipyardSymbol =
  identifier.ShipyardSymbol

pub const parse_shipyard_symbol = identifier.parse_shipyard_symbol

pub const shipyard_symbol_decoder = identifier.shipyard_symbol_decoder

pub const shipyard_symbol_to_string = identifier.shipyard_symbol_to_string

pub const shipyard_symbol_to_json = identifier.shipyard_symbol_to_json

pub type ShipyardTransaction {
  ShipyardTransaction(
    waypoint_symbol: WaypointSymbol,
    ship_type: ShipType,
    price: Int,
    agent_symbol: AgentSymbol,
    timestamp: Timestamp,
  )
}

pub fn shipyard_transaction_decoder() -> Decoder(ShipyardTransaction) {
  use waypoint_symbol <- decode.field(
    "waypointSymbol",
    identifier.waypoint_symbol_decoder(),
  )
  use ship_type <- decode.field("shipType", ship.type_decoder())
  use price <- decode.field("price", decode.int)
  use agent_symbol <- decode.field(
    "agentSymbol",
    identifier.agent_symbol_decoder(),
  )
  use timestamp <- decode.field("timestamp", global.timestamp_decoder())
  decode.success(ShipyardTransaction(
    waypoint_symbol:,
    ship_type:,
    price:,
    agent_symbol:,
    timestamp:,
  ))
}

pub type ShipyardShip {
  ShipyardShip(
    type_: ShipType,
    name: String,
    description: String,
    activity: Option(ActivityLevel),
    supply: SupplyLevel,
    purchase_price: Int,
    frame: ShipFrame,
    reactor: ShipReactor,
    engine: ShipEngine,
    modules: List(ShipModule),
    mounts: List(ShipMount),
    crew: ShipyardShipCrew,
  )
}

pub fn shipyard_ship_decoder() -> Decoder(ShipyardShip) {
  use type_ <- decode.field("type", ship.type_decoder())
  use name <- decode.field("name", decode.string)
  use description <- decode.field("description", decode.string)
  use activity <- decode.optional_field(
    "activity",
    option.None,
    decode.optional(market.activity_level_decoder()),
  )
  use supply <- decode.field("supply", market.supply_level_decoder())
  use purchase_price <- decode.field("purchasePrice", decode.int)
  use frame <- decode.field("frame", ship.frame_decoder())
  use reactor <- decode.field("reactor", ship.reactor_decoder())
  use engine <- decode.field("engine", ship.engine_decoder())
  use modules <- decode.field("modules", decode.list(ship.module_decoder()))
  use mounts <- decode.field("mounts", decode.list(ship.mount_decoder()))
  use crew <- decode.field("crew", shipyard_ship_crew_decoder())
  decode.success(ShipyardShip(
    type_:,
    name:,
    description:,
    activity:,
    supply:,
    purchase_price:,
    frame:,
    reactor:,
    engine:,
    modules:,
    mounts:,
    crew:,
  ))
}

pub type ShipyardShipCrew {
  ShipyardShipCrew(required: Int, capacity: Int)
}

pub fn shipyard_ship_crew_decoder() -> Decoder(ShipyardShipCrew) {
  use required <- decode.field("required", decode.int)
  use capacity <- decode.field("capacity", decode.int)
  decode.success(ShipyardShipCrew(required:, capacity:))
}

pub type JumpGate {
  JumpGate(symbol: WaypointSymbol, connections: List(WaypointSymbol))
}

pub fn jump_gate_decoder() -> Decoder(JumpGate) {
  use symbol <- decode.field("symbol", identifier.waypoint_symbol_decoder())
  use connections <- decode.field(
    "connections",
    decode.list(identifier.waypoint_symbol_decoder()),
  )
  decode.success(JumpGate(symbol:, connections:))
}
