import gleam/dynamic/decode.{type Decoder}
import gleam/int
import gleam/json.{type Json}
import gleam/option.{type Option}
import spacetraders_models/faction.{type FactionSymbol}
import spacetraders_models/global.{type Timestamp}
import spacetraders_models/internal/identifier.{
  type SystemSymbol, type WaypointSymbol,
}
import spacetraders_models/market.{type TradeSymbol}
import spacetraders_models/waypoint.{type WaypointType}

pub type Ship {
  Ship(
    symbol: ShipSymbol,
    registration: ShipRegistration,
    nav: ShipNav,
    crew: ShipCrew,
    frame: ShipFrame,
    reactor: ShipReactor,
    engine: ShipEngine,
    modules: List(ShipModule),
    mounts: List(ShipMount),
    cargo: ShipCargo,
    cooldown: ShipCooldown,
    fuel: ShipFuel,
  )
}

pub fn decoder() -> Decoder(Ship) {
  use symbol <- decode.field("symbol", symbol_decoder())
  use registration <- decode.field("registration", registration_decoder())
  use nav <- decode.field("nav", nav_decoder())
  use crew <- decode.field("crew", crew_decoder())
  use frame <- decode.field("frame", frame_decoder())
  use reactor <- decode.field("reactor", reactor_decoder())
  use engine <- decode.field("engine", engine_decoder())
  use modules <- decode.field("modules", decode.list(module_decoder()))
  use mounts <- decode.field("mounts", decode.list(mount_decoder()))
  use cargo <- decode.field("cargo", cargo_decoder())
  use cooldown <- decode.field("cooldown", cooldown_decoder())
  use fuel <- decode.field("fuel", fuel_decoder())
  decode.success(Ship(
    symbol:,
    registration:,
    nav:,
    crew:,
    frame:,
    reactor:,
    engine:,
    modules:,
    mounts:,
    cargo:,
    cooldown:,
    fuel:,
  ))
}

pub type ScannedShip {
  ScannedShip(
    symbol: ShipSymbol,
    registration: ShipRegistration,
    nav: ShipNav,
    frame: Option(ScannedShipFrame),
    reactor: Option(ScannedShipReactor),
    engine: ScannedShipEngine,
    mounts: Option(List(ScannedShipMount)),
  )
}

pub fn scanned_decoder() -> Decoder(ScannedShip) {
  use symbol <- decode.field("symbol", identifier.ship_symbol_decoder())
  use registration <- decode.field("registration", registration_decoder())
  use nav <- decode.field("nav", nav_decoder())
  use frame <- decode.optional_field(
    "frame",
    option.None,
    decode.optional(scanned_frame_decoder()),
  )
  use reactor <- decode.optional_field(
    "reactor",
    option.None,
    decode.optional(scanned_reactor_decoder()),
  )
  use engine <- decode.field("engine", scanned_engine_decoder())
  use mounts <- decode.optional_field(
    "mounts",
    option.None,
    decode.optional(decode.list(scanned_mount_decoder())),
  )
  decode.success(ScannedShip(
    symbol:,
    registration:,
    nav:,
    frame:,
    reactor:,
    engine:,
    mounts:,
  ))
}

pub type ShipSymbol =
  identifier.ShipSymbol

pub const parse_symbol = identifier.parse_ship_symbol

pub const symbol_decoder = identifier.ship_symbol_decoder

pub const symbol_to_string = identifier.ship_symbol_to_string

pub const symbol_to_json = identifier.ship_symbol_to_json

pub type ShipRegistration {
  ShipRegistration(
    name: ShipSymbol,
    faction_symbol: FactionSymbol,
    role: ShipRole,
  )
}

pub fn registration_decoder() -> Decoder(ShipRegistration) {
  use name <- decode.field("name", identifier.ship_symbol_decoder())
  use faction_symbol <- decode.field("factionSymbol", faction.symbol_decoder())
  use role <- decode.field("role", role_decoder())
  decode.success(ShipRegistration(name:, faction_symbol:, role:))
}

pub fn registration_to_json(ship_registration: ShipRegistration) -> Json {
  let ShipRegistration(name:, faction_symbol:, role:) = ship_registration
  json.object([
    #("name", identifier.ship_symbol_to_json(name)),
    #("factionSymbol", faction.symbol_to_json(faction_symbol)),
    #("role", role_to_json(role)),
  ])
}

pub type ShipRole {
  Fabricator
  Harvester
  Hauler
  Interceptor
  Excavator
  Transport
  Repair
  Surveyor
  Command
  Carrier
  Patrol
  Satellite
  Explorer
  Refinery
}

pub fn parse_role(value: String) -> Result(ShipRole, Nil) {
  case value {
    "FABRICATOR" -> Ok(Fabricator)
    "HARVESTER" -> Ok(Harvester)
    "HAULER" -> Ok(Hauler)
    "INTERCEPTOR" -> Ok(Interceptor)
    "EXCAVATOR" -> Ok(Excavator)
    "TRANSPORT" -> Ok(Transport)
    "REPAIR" -> Ok(Repair)
    "SURVEYOR" -> Ok(Surveyor)
    "COMMAND" -> Ok(Command)
    "CARRIER" -> Ok(Carrier)
    "PATROL" -> Ok(Patrol)
    "SATELLITE" -> Ok(Satellite)
    "EXPLORER" -> Ok(Explorer)
    "REFINERY" -> Ok(Refinery)
    _ -> Error(Nil)
  }
}

pub fn role_decoder() -> Decoder(ShipRole) {
  use value <- decode.then(decode.string)
  case parse_role(value) {
    Ok(ship_role) -> decode.success(ship_role)
    Error(Nil) -> decode.failure(Fabricator, "ShipRole")
  }
}

pub fn role_to_string(ship_role: ShipRole) -> String {
  case ship_role {
    Fabricator -> "FABRICATOR"
    Harvester -> "HARVESTER"
    Hauler -> "HAULER"
    Interceptor -> "INTERCEPTOR"
    Excavator -> "EXCAVATOR"
    Transport -> "TRANSPORT"
    Repair -> "REPAIR"
    Surveyor -> "SURVEYOR"
    Command -> "COMMAND"
    Carrier -> "CARRIER"
    Patrol -> "PATROL"
    Satellite -> "SATELLITE"
    Explorer -> "EXPLORER"
    Refinery -> "REFINERY"
  }
}

pub fn role_to_json(ship_role: ShipRole) -> Json {
  json.string(role_to_string(ship_role))
}

pub type ShipNav {
  ShipNav(
    system_symbol: SystemSymbol,
    waypoint_symbol: WaypointSymbol,
    route: ShipNavRoute,
    status: ShipNavStatus,
    flight_mode: ShipNavFlightMode,
  )
}

pub type ShipType {
  ShipProbe
  ShipMiningDrone
  ShipSiphonDrone
  ShipInterceptor
  ShipLightHauler
}

pub fn parse_type(value: String) -> Result(ShipType, Nil) {
  case value {
    "SHIP_PROBE" -> Ok(ShipProbe)
    "SHIP_MINING_DRONE" -> Ok(ShipMiningDrone)
    "SHIP_SIPHON_DRONE" -> Ok(ShipSiphonDrone)
    "SHIP_INTERCEPTOR" -> Ok(ShipInterceptor)
    "SHIP_LIGHT_HAULER" -> Ok(ShipLightHauler)
    _ -> Error(Nil)
  }
}

pub fn type_decoder() -> Decoder(ShipType) {
  use value <- decode.then(decode.string)
  case parse_type(value) {
    Ok(ship_type) -> decode.success(ship_type)
    Error(Nil) -> decode.failure(ShipProbe, "ShipType")
  }
}

pub fn type_to_string(ship_type: ShipType) -> String {
  case ship_type {
    ShipProbe -> "SHIP_PROBE"
    ShipMiningDrone -> "SHIP_MINING_DRONE"
    ShipSiphonDrone -> "SHIP_SIPHON_DRONE"
    ShipInterceptor -> "SHIP_INTERCEPTOR"
    ShipLightHauler -> "SHIP_LIGHT_HAULER"
  }
}

pub fn type_to_json(ship_type: ShipType) -> Json {
  json.string(type_to_string(ship_type))
}

pub fn nav_decoder() -> Decoder(ShipNav) {
  use system_symbol <- decode.field(
    "systemSymbol",
    identifier.system_symbol_decoder(),
  )
  use waypoint_symbol <- decode.field(
    "waypointSymbol",
    identifier.waypoint_symbol_decoder(),
  )
  use route <- decode.field("route", nav_route_decoder())
  use status <- decode.field("status", nav_status_decoder())
  use flight_mode <- decode.field("flightMode", nav_flight_mode_decoder())
  decode.success(ShipNav(
    system_symbol:,
    waypoint_symbol:,
    route:,
    status:,
    flight_mode:,
  ))
}

pub type ShipNavRoute {
  ShipNavRoute(
    destination: ShipNavRouteWaypoint,
    origin: ShipNavRouteWaypoint,
    departure_time: Timestamp,
    arrival: Timestamp,
  )
}

pub fn nav_route_decoder() -> Decoder(ShipNavRoute) {
  use destination <- decode.field("destination", nav_route_waypoint_decoder())
  use origin <- decode.field("origin", nav_route_waypoint_decoder())
  use departure_time <- decode.field(
    "departureTime",
    global.timestamp_decoder(),
  )
  use arrival <- decode.field("arrival", global.timestamp_decoder())
  decode.success(ShipNavRoute(destination:, origin:, departure_time:, arrival:))
}

pub type ShipNavRouteWaypoint {
  ShipNavRouteWaypoint(
    symbol: WaypointSymbol,
    type_: WaypointType,
    system_symbol: SystemSymbol,
    x: Int,
    y: Int,
  )
}

pub fn nav_route_waypoint_decoder() -> Decoder(ShipNavRouteWaypoint) {
  use symbol <- decode.field("symbol", identifier.waypoint_symbol_decoder())
  use type_ <- decode.field("type", waypoint.type_decoder())
  use system_symbol <- decode.field(
    "systemSymbol",
    identifier.system_symbol_decoder(),
  )
  use x <- decode.field("x", decode.int)
  use y <- decode.field("y", decode.int)
  decode.success(ShipNavRouteWaypoint(symbol:, type_:, system_symbol:, x:, y:))
}

pub type ShipNavStatus {
  InTransit
  InOrbit
  Docked
}

pub fn parse_nav_status(value: String) -> Result(ShipNavStatus, Nil) {
  case value {
    "IN_TRANSIT" -> Ok(InTransit)
    "IN_ORBIT" -> Ok(InOrbit)
    "DOCKED" -> Ok(Docked)
    _ -> Error(Nil)
  }
}

pub fn nav_status_decoder() -> Decoder(ShipNavStatus) {
  use value <- decode.then(decode.string)
  case parse_nav_status(value) {
    Ok(ship_nav_status) -> decode.success(ship_nav_status)
    Error(Nil) -> decode.failure(InTransit, "ShipNavStatus")
  }
}

pub fn nav_status_to_string(ship_nav_status: ShipNavStatus) -> String {
  case ship_nav_status {
    InTransit -> "IN_TRANSIT"
    InOrbit -> "IN_ORBIT"
    Docked -> "DOCKED"
  }
}

pub fn nav_status_to_json(ship_nav_status: ShipNavStatus) -> Json {
  json.string(nav_status_to_string(ship_nav_status))
}

pub type ShipNavFlightMode {
  Drift
  Stealth
  Cruise
  Burn
}

pub fn parse_nav_flight_mode(value: String) -> Result(ShipNavFlightMode, Nil) {
  case value {
    "DRIFT" -> Ok(Drift)
    "STEALTH" -> Ok(Stealth)
    "CRUISE" -> Ok(Cruise)
    "BURN" -> Ok(Burn)
    _ -> Error(Nil)
  }
}

pub fn nav_flight_mode_decoder() -> Decoder(ShipNavFlightMode) {
  use value <- decode.then(decode.string)
  case parse_nav_flight_mode(value) {
    Ok(ship_nav_flight_mode) -> decode.success(ship_nav_flight_mode)
    Error(Nil) -> decode.failure(Drift, "ShipNavFlightMode")
  }
}

pub fn nav_flight_mode_to_string(
  ship_nav_flight_mode: ShipNavFlightMode,
) -> String {
  case ship_nav_flight_mode {
    Drift -> "DRIFT"
    Stealth -> "STEALTH"
    Cruise -> "CRUISE"
    Burn -> "BURN"
  }
}

pub fn nav_flight_mode_to_json(ship_nav_flight_mode: ShipNavFlightMode) -> Json {
  json.string(nav_flight_mode_to_string(ship_nav_flight_mode))
}

pub type ShipCrew {
  ShipCrew(
    current: Int,
    required: Int,
    capacity: Int,
    rotation: CrewRotation,
    morale: Int,
    wages: Int,
  )
}

pub fn crew_decoder() -> Decoder(ShipCrew) {
  use current <- decode.field("current", decode.int)
  use required <- decode.field("required", decode.int)
  use capacity <- decode.field("capacity", decode.int)
  use rotation <- decode.field("rotation", crew_rotation_decoder())
  use morale <- decode.field("morale", decode.int)
  use wages <- decode.field("wages", decode.int)
  decode.success(ShipCrew(
    current:,
    required:,
    capacity:,
    rotation:,
    morale:,
    wages:,
  ))
}

pub type CrewRotation {
  Strict
  Relaxed
}

pub fn parse_crew_rotation(value: String) -> Result(CrewRotation, Nil) {
  case value {
    "STRICT" -> Ok(Strict)
    "RELAXED" -> Ok(Relaxed)
    _ -> Error(Nil)
  }
}

pub fn crew_rotation_decoder() -> Decoder(CrewRotation) {
  use value <- decode.then(decode.string)
  case parse_crew_rotation(value) {
    Ok(crew_rotation) -> decode.success(crew_rotation)
    Error(Nil) -> decode.failure(Strict, "CrewRotation")
  }
}

pub fn crew_rotation_to_string(crew_rotation: CrewRotation) -> String {
  case crew_rotation {
    Strict -> "STRICT"
    Relaxed -> "RELAXED"
  }
}

pub fn crew_rotation_to_json(crew_rotation: CrewRotation) -> Json {
  json.string(crew_rotation_to_string(crew_rotation))
}

pub type ShipFrame {
  ShipFrame(
    symbol: FrameSymbol,
    name: String,
    condition: ShipComponentCondition,
    integrity: ShipComponentIntegrity,
    description: String,
    module_slots: Int,
    mounting_points: Int,
    fuel_capacity: Int,
    requirements: ShipComponentRequirements,
    quality: ShipComponentQuality,
  )
}

pub fn frame_decoder() -> Decoder(ShipFrame) {
  use symbol <- decode.field("symbol", frame_symbol_decoder())
  use name <- decode.field("name", decode.string)
  use condition <- decode.field("condition", component_condition_decoder())
  use integrity <- decode.field("integrity", component_integrity_decoder())
  use description <- decode.field("description", decode.string)
  use module_slots <- decode.field("moduleSlots", decode.int)
  use mounting_points <- decode.field("mountingPoints", decode.int)
  use fuel_capacity <- decode.field("fuelCapacity", decode.int)
  use requirements <- decode.field(
    "requirements",
    component_requirements_decoder(),
  )
  use quality <- decode.field("quality", component_quality_decoder())
  decode.success(ShipFrame(
    symbol:,
    name:,
    condition:,
    integrity:,
    description:,
    module_slots:,
    mounting_points:,
    fuel_capacity:,
    requirements:,
    quality:,
  ))
}

pub type FrameSymbol {
  FrameProbe
  FrameDrone
  FrameInterceptor
  FrameRacer
  FrameFighter
  FrameFrigate
  FrameShuttle
  FrameExplorer
  FrameMiner
  FrameLightFreighter
  FrameHeavyFreighter
  FrameTransport
  FrameDestroyer
  FrameCruiser
  FrameCarrier
  FrameBulkFreighter
}

pub fn parse_frame_symbol(value: String) -> Result(FrameSymbol, Nil) {
  case value {
    "FRAME_PROBE" -> Ok(FrameProbe)
    "FRAME_DRONE" -> Ok(FrameDrone)
    "FRAME_INTERCEPTOR" -> Ok(FrameInterceptor)
    "FRAME_RACER" -> Ok(FrameRacer)
    "FRAME_FIGHTER" -> Ok(FrameFighter)
    "FRAME_FRIGATE" -> Ok(FrameFrigate)
    "FRAME_SHUTTLE" -> Ok(FrameShuttle)
    "FRAME_EXPLORER" -> Ok(FrameExplorer)
    "FRAME_MINER" -> Ok(FrameMiner)
    "FRAME_LIGHT_FREIGHTER" -> Ok(FrameLightFreighter)
    "FRAME_HEAVY_FREIGHTER" -> Ok(FrameHeavyFreighter)
    "FRAME_TRANSPORT" -> Ok(FrameTransport)
    "FRAME_DESTROYER" -> Ok(FrameDestroyer)
    "FRAME_CRUISER" -> Ok(FrameCruiser)
    "FRAME_CARRIER" -> Ok(FrameCarrier)
    "FRAME_BULK_FREIGHTER" -> Ok(FrameBulkFreighter)
    _ -> Error(Nil)
  }
}

pub fn frame_symbol_decoder() -> Decoder(FrameSymbol) {
  use value <- decode.then(decode.string)
  case parse_frame_symbol(value) {
    Ok(frame_symbol) -> decode.success(frame_symbol)
    Error(Nil) -> decode.failure(FrameProbe, "FrameSymbol")
  }
}

pub fn frame_symbol_to_string(frame_symbol: FrameSymbol) -> String {
  case frame_symbol {
    FrameProbe -> "FRAME_PROBE"
    FrameDrone -> "FRAME_DRONE"
    FrameInterceptor -> "FRAME_INTERCEPTOR"
    FrameRacer -> "FRAME_RACER"
    FrameFighter -> "FRAME_FIGHTER"
    FrameFrigate -> "FRAME_FRIGATE"
    FrameShuttle -> "FRAME_SHUTTLE"
    FrameExplorer -> "FRAME_EXPLORER"
    FrameMiner -> "FRAME_MINER"
    FrameLightFreighter -> "FRAME_LIGHT_FREIGHTER"
    FrameHeavyFreighter -> "FRAME_HEAVY_FREIGHTER"
    FrameTransport -> "FRAME_TRANSPORT"
    FrameDestroyer -> "FRAME_DESTROYER"
    FrameCruiser -> "FRAME_CRUISER"
    FrameCarrier -> "FRAME_CARRIER"
    FrameBulkFreighter -> "FRAME_BULK_FREIGHTER"
  }
}

pub fn frame_symbol_to_json(frame_symbol: FrameSymbol) -> Json {
  json.string(frame_symbol_to_string(frame_symbol))
}

pub type ScannedShipFrame {
  ScannedShipFrame(symbol: FrameSymbol)
}

pub fn scanned_frame_decoder() -> Decoder(ScannedShipFrame) {
  use symbol <- decode.field("symbol", frame_symbol_decoder())
  decode.success(ScannedShipFrame(symbol:))
}

pub type ShipReactor {
  ShipReactor(
    symbol: ReactorSymbol,
    name: String,
    condition: ShipComponentCondition,
    integrity: ShipComponentIntegrity,
    description: String,
    power_output: Int,
    requirements: ShipComponentRequirements,
    quality: ShipComponentQuality,
  )
}

pub fn reactor_decoder() -> Decoder(ShipReactor) {
  use symbol <- decode.field("symbol", reactor_symbol_decoder())
  use name <- decode.field("name", decode.string)
  use condition <- decode.field("condition", component_condition_decoder())
  use integrity <- decode.field("integrity", component_integrity_decoder())
  use description <- decode.field("description", decode.string)
  use power_output <- decode.field("powerOutput", decode.int)
  use requirements <- decode.field(
    "requirements",
    component_requirements_decoder(),
  )
  use quality <- decode.field("quality", component_quality_decoder())
  decode.success(ShipReactor(
    symbol:,
    name:,
    condition:,
    integrity:,
    description:,
    power_output:,
    requirements:,
    quality:,
  ))
}

pub type ScannedShipReactor {
  ScannedShipReactor(symbol: ReactorSymbol)
}

pub fn scanned_reactor_decoder() -> Decoder(ScannedShipReactor) {
  use symbol <- decode.field("symbol", reactor_symbol_decoder())
  decode.success(ScannedShipReactor(symbol:))
}

pub type ReactorSymbol {
  ReactorSolarI
  ReactorFusionI
  ReactorFissionI
  ReactorChemicalI
  ReactorAntimatterI
}

pub fn parse_reactor_symbol(value: String) -> Result(ReactorSymbol, Nil) {
  case value {
    "REACTOR_SOLAR_I" -> Ok(ReactorSolarI)
    "REACTOR_FUSION_I" -> Ok(ReactorFusionI)
    "REACTOR_FISSION_I" -> Ok(ReactorFissionI)
    "REACTOR_CHEMICAL_I" -> Ok(ReactorChemicalI)
    "REACTOR_ANTIMATTER_I" -> Ok(ReactorAntimatterI)
    _ -> Error(Nil)
  }
}

pub fn reactor_symbol_decoder() -> Decoder(ReactorSymbol) {
  use value <- decode.then(decode.string)
  case parse_reactor_symbol(value) {
    Ok(reactor_symbol) -> decode.success(reactor_symbol)
    Error(Nil) -> decode.failure(ReactorSolarI, "ReactorSymbol")
  }
}

pub fn reactor_symbol_to_string(reactor_symbol: ReactorSymbol) -> String {
  case reactor_symbol {
    ReactorSolarI -> "REACTOR_SOLAR_I"
    ReactorFusionI -> "REACTOR_FUSION_I"
    ReactorFissionI -> "REACTOR_FISSION_I"
    ReactorChemicalI -> "REACTOR_CHEMICAL_I"
    ReactorAntimatterI -> "REACTOR_ANTIMATTER_I"
  }
}

pub fn reactor_symbol_to_json(reactor_symbol: ReactorSymbol) -> Json {
  json.string(reactor_symbol_to_string(reactor_symbol))
}

pub type ShipEngine {
  ShipEngine(
    symbol: EngineSymbol,
    name: String,
    condition: ShipComponentCondition,
    integrity: ShipComponentIntegrity,
    description: String,
    speed: Int,
    requirements: ShipComponentRequirements,
    quality: ShipComponentQuality,
  )
}

pub fn engine_decoder() -> Decoder(ShipEngine) {
  use symbol <- decode.field("symbol", engine_symbol_decoder())
  use name <- decode.field("name", decode.string)
  use condition <- decode.field("condition", component_condition_decoder())
  use integrity <- decode.field("integrity", component_integrity_decoder())
  use description <- decode.field("description", decode.string)
  use speed <- decode.field("speed", decode.int)
  use requirements <- decode.field(
    "requirements",
    component_requirements_decoder(),
  )
  use quality <- decode.field("quality", component_quality_decoder())
  decode.success(ShipEngine(
    symbol:,
    name:,
    condition:,
    integrity:,
    description:,
    speed:,
    requirements:,
    quality:,
  ))
}

pub type EngineSymbol {
  EngineImpulseDriveI
  EngineIonDriveI
  EngineIonDriveII
  EngineHyperDriveI
}

pub fn parse_engine_symbol(value: String) -> Result(EngineSymbol, Nil) {
  case value {
    "ENGINE_IMPULSE_DRIVE_I" -> Ok(EngineImpulseDriveI)
    "ENGINE_ION_DRIVE_I" -> Ok(EngineIonDriveI)
    "ENGINE_ION_DRIVE_II" -> Ok(EngineIonDriveII)
    "ENGINE_HYPER_DRIVE_I" -> Ok(EngineHyperDriveI)
    _ -> Error(Nil)
  }
}

pub fn engine_symbol_decoder() -> Decoder(EngineSymbol) {
  use value <- decode.then(decode.string)
  case parse_engine_symbol(value) {
    Ok(engine_symbol) -> decode.success(engine_symbol)
    Error(Nil) -> decode.failure(EngineImpulseDriveI, "EngineSymbol")
  }
}

pub fn engine_symbol_to_string(engine_symbol: EngineSymbol) -> String {
  case engine_symbol {
    EngineImpulseDriveI -> "ENGINE_IMPULSE_DRIVE_I"
    EngineIonDriveI -> "ENGINE_ION_DRIVE_I"
    EngineIonDriveII -> "ENGINE_ION_DRIVE_II"
    EngineHyperDriveI -> "ENGINE_HYPER_DRIVE_I"
  }
}

pub fn engine_symbol_to_json(engine_symbol: EngineSymbol) -> Json {
  json.string(engine_symbol_to_string(engine_symbol))
}

pub type ScannedShipEngine {
  ScannedShipEngine(symbol: EngineSymbol)
}

pub fn scanned_engine_decoder() -> Decoder(ScannedShipEngine) {
  use symbol <- decode.field("symbol", engine_symbol_decoder())
  decode.success(ScannedShipEngine(symbol:))
}

pub type ShipModule {
  ShipModule(
    symbol: ModuleSymbol,
    name: String,
    description: String,
    capacity: Option(Int),
    range: Option(Int),
    requirements: ShipComponentRequirements,
  )
}

pub fn module_decoder() -> Decoder(ShipModule) {
  use symbol <- decode.field("symbol", module_symbol_decoder())
  use name <- decode.field("name", decode.string)
  use description <- decode.field("description", decode.string)
  use capacity <- decode.optional_field(
    "capacity",
    option.None,
    decode.optional(decode.int),
  )
  use range <- decode.optional_field(
    "range",
    option.None,
    decode.optional(decode.int),
  )
  use requirements <- decode.field(
    "requirements",
    component_requirements_decoder(),
  )
  decode.success(ShipModule(
    symbol:,
    name:,
    description:,
    capacity:,
    range:,
    requirements:,
  ))
}

pub type ModuleSymbol {
  ModuleMineralProcessorI
  ModuleGasProcessorI
  ModuleCargoHoldI
  ModuleCargoHoldII
  ModuleCargoHoldIII
  ModuleCrewQuartersI
  ModuleEnvoyQuartersI
  ModulePassengerCabinI
  ModuleMicroRefineryI
  ModuleOreRefineryI
  ModuleFuelRefineryI
  ModuleScienceLabI
  ModuleJumpDriveI
  ModuleJumpDriveII
  ModuleJumpDriveIII
  ModuleWarpDriveI
  ModuleWarpDriveII
  ModuleWarpDriveIII
  ModuleShieldGeneratorI
  ModuleShieldGeneratorII
}

pub fn parse_module_symbol(value: String) -> Result(ModuleSymbol, Nil) {
  case value {
    "MODULE_MINERAL_PROCESSOR_I" -> Ok(ModuleMineralProcessorI)
    "MODULE_GAS_PROCESSOR_I" -> Ok(ModuleGasProcessorI)
    "MODULE_CARGO_HOLD_I" -> Ok(ModuleCargoHoldI)
    "MODULE_CARGO_HOLD_II" -> Ok(ModuleCargoHoldII)
    "MODULE_CARGO_HOLD_III" -> Ok(ModuleCargoHoldIII)
    "MODULE_CREW_QUARTERS_I" -> Ok(ModuleCrewQuartersI)
    "MODULE_ENVOY_QUARTERS_I" -> Ok(ModuleEnvoyQuartersI)
    "MODULE_PASSENGER_CABIN_I" -> Ok(ModulePassengerCabinI)
    "MODULE_MICRO_REFINERY_I" -> Ok(ModuleMicroRefineryI)
    "MODULE_ORE_REFINERY_I" -> Ok(ModuleOreRefineryI)
    "MODULE_FUEL_REFINERY_I" -> Ok(ModuleFuelRefineryI)
    "MODULE_SCIENCE_LAB_I" -> Ok(ModuleScienceLabI)
    "MODULE_JUMP_DRIVE_I" -> Ok(ModuleJumpDriveI)
    "MODULE_JUMP_DRIVE_II" -> Ok(ModuleJumpDriveII)
    "MODULE_JUMP_DRIVE_III" -> Ok(ModuleJumpDriveIII)
    "MODULE_WARP_DRIVE_I" -> Ok(ModuleWarpDriveI)
    "MODULE_WARP_DRIVE_II" -> Ok(ModuleWarpDriveII)
    "MODULE_WARP_DRIVE_III" -> Ok(ModuleWarpDriveIII)
    "MODULE_SHIELD_GENERATOR_I" -> Ok(ModuleShieldGeneratorI)
    "MODULE_SHIELD_GENERATOR_II" -> Ok(ModuleShieldGeneratorII)
    _ -> Error(Nil)
  }
}

pub fn module_symbol_decoder() -> Decoder(ModuleSymbol) {
  use value <- decode.then(decode.string)
  case parse_module_symbol(value) {
    Ok(module_symbol) -> decode.success(module_symbol)
    Error(Nil) -> decode.failure(ModuleMineralProcessorI, "ModuleSymbol")
  }
}

pub fn module_symbol_to_string(module_symbol: ModuleSymbol) -> String {
  case module_symbol {
    ModuleMineralProcessorI -> "MODULE_MINERAL_PROCESSOR_I"
    ModuleGasProcessorI -> "MODULE_GAS_PROCESSOR_I"
    ModuleCargoHoldI -> "MODULE_CARGO_HOLD_I"
    ModuleCargoHoldII -> "MODULE_CARGO_HOLD_II"
    ModuleCargoHoldIII -> "MODULE_CARGO_HOLD_III"
    ModuleCrewQuartersI -> "MODULE_CREW_QUARTERS_I"
    ModuleEnvoyQuartersI -> "MODULE_ENVOY_QUARTERS_I"
    ModulePassengerCabinI -> "MODULE_PASSENGER_CABIN_I"
    ModuleMicroRefineryI -> "MODULE_MICRO_REFINERY_I"
    ModuleOreRefineryI -> "MODULE_ORE_REFINERY_I"
    ModuleFuelRefineryI -> "MODULE_FUEL_REFINERY_I"
    ModuleScienceLabI -> "MODULE_SCIENCE_LAB_I"
    ModuleJumpDriveI -> "MODULE_JUMP_DRIVE_I"
    ModuleJumpDriveII -> "MODULE_JUMP_DRIVE_II"
    ModuleJumpDriveIII -> "MODULE_JUMP_DRIVE_III"
    ModuleWarpDriveI -> "MODULE_WARP_DRIVE_I"
    ModuleWarpDriveII -> "MODULE_WARP_DRIVE_II"
    ModuleWarpDriveIII -> "MODULE_WARP_DRIVE_III"
    ModuleShieldGeneratorI -> "MODULE_SHIELD_GENERATOR_I"
    ModuleShieldGeneratorII -> "MODULE_SHIELD_GENERATOR_II"
  }
}

pub fn module_symbol_to_json(module_symbol: ModuleSymbol) -> Json {
  json.string(module_symbol_to_string(module_symbol))
}

pub type ShipMount {
  ShipMount(
    symbol: MountSymbol,
    name: String,
    description: String,
    strength: Option(Int),
    deposits: Option(List(MountDeposit)),
    requirements: ShipComponentRequirements,
  )
}

pub fn mount_decoder() -> Decoder(ShipMount) {
  use symbol <- decode.field("symbol", mount_symbol_decoder())
  use name <- decode.field("name", decode.string)
  use description <- decode.field("description", decode.string)
  use strength <- decode.optional_field(
    "strength",
    option.None,
    decode.optional(decode.int),
  )
  use deposits <- decode.optional_field(
    "deposits",
    option.None,
    decode.optional(decode.list(mount_deposit_decoder())),
  )
  use requirements <- decode.field(
    "requirements",
    component_requirements_decoder(),
  )
  decode.success(ShipMount(
    symbol:,
    name:,
    description:,
    strength:,
    deposits:,
    requirements:,
  ))
}

pub type ScannedShipMount {
  ScannedShipMount(symbol: MountSymbol)
}

pub fn scanned_mount_decoder() -> Decoder(ScannedShipMount) {
  use symbol <- decode.field("symbol", mount_symbol_decoder())
  decode.success(ScannedShipMount(symbol:))
}

pub type MountSymbol {
  MountGasSiphonI
  MountGasSiphonII
  MountGasSiphonIII
  MountSurveyorI
  MountSurveyorII
  MountSurveyorIII
  MountSensorArrayI
  MountSensorArrayII
  MountSensorArrayIII
  MountMiningLaserI
  MountMiningLaserII
  MountMiningLaserIII
  MountLaserCannonI
  MountMissileLauncherI
  MountTurretI
}

pub fn parse_mount_symbol(value: String) -> Result(MountSymbol, Nil) {
  case value {
    "MOUNT_GAS_SIPHON_I" -> Ok(MountGasSiphonI)
    "MOUNT_GAS_SIPHON_II" -> Ok(MountGasSiphonII)
    "MOUNT_GAS_SIPHON_III" -> Ok(MountGasSiphonIII)
    "MOUNT_SURVEYOR_I" -> Ok(MountSurveyorI)
    "MOUNT_SURVEYOR_II" -> Ok(MountSurveyorII)
    "MOUNT_SURVEYOR_III" -> Ok(MountSurveyorIII)
    "MOUNT_SENSOR_ARRAY_I" -> Ok(MountSensorArrayI)
    "MOUNT_SENSOR_ARRAY_II" -> Ok(MountSensorArrayII)
    "MOUNT_SENSOR_ARRAY_III" -> Ok(MountSensorArrayIII)
    "MOUNT_MINING_LASER_I" -> Ok(MountMiningLaserI)
    "MOUNT_MINING_LASER_II" -> Ok(MountMiningLaserII)
    "MOUNT_MINING_LASER_III" -> Ok(MountMiningLaserIII)
    "MOUNT_LASER_CANNON_I" -> Ok(MountLaserCannonI)
    "MOUNT_MISSILE_LAUNCHER_I" -> Ok(MountMissileLauncherI)
    "MOUNT_TURRET_I" -> Ok(MountTurretI)
    _ -> Error(Nil)
  }
}

pub fn mount_symbol_decoder() -> Decoder(MountSymbol) {
  use value <- decode.then(decode.string)
  case parse_mount_symbol(value) {
    Ok(mount_symbol) -> decode.success(mount_symbol)
    Error(Nil) -> decode.failure(MountGasSiphonI, "MountSymbol")
  }
}

pub fn mount_symbol_to_string(mount_symbol: MountSymbol) -> String {
  case mount_symbol {
    MountGasSiphonI -> "MOUNT_GAS_SIPHON_I"
    MountGasSiphonII -> "MOUNT_GAS_SIPHON_II"
    MountGasSiphonIII -> "MOUNT_GAS_SIPHON_III"
    MountSurveyorI -> "MOUNT_SURVEYOR_I"
    MountSurveyorII -> "MOUNT_SURVEYOR_II"
    MountSurveyorIII -> "MOUNT_SURVEYOR_III"
    MountSensorArrayI -> "MOUNT_SENSOR_ARRAY_I"
    MountSensorArrayII -> "MOUNT_SENSOR_ARRAY_II"
    MountSensorArrayIII -> "MOUNT_SENSOR_ARRAY_III"
    MountMiningLaserI -> "MOUNT_MINING_LASER_I"
    MountMiningLaserII -> "MOUNT_MINING_LASER_II"
    MountMiningLaserIII -> "MOUNT_MINING_LASER_III"
    MountLaserCannonI -> "MOUNT_LASER_CANNON_I"
    MountMissileLauncherI -> "MOUNT_MISSILE_LAUNCHER_I"
    MountTurretI -> "MOUNT_TURRET_I"
  }
}

pub fn mount_symbol_to_json(mount_symbol: MountSymbol) -> Json {
  json.string(mount_symbol_to_string(mount_symbol))
}

pub type MountDeposit {
  QuartzSand
  SiliconCrystals
  PreciousStones
  IceWater
  AmmoniaIce
  IronOre
  CopperOre
  SilverOre
  AluminumOre
  GoldOre
  PlatinumOre
  Diamonds
  UraniteOre
  MeritiumOre
}

pub fn parse_mount_deposit(value: String) -> Result(MountDeposit, Nil) {
  case value {
    "QUARTZ_SAND" -> Ok(QuartzSand)
    "SILICON_CRYSTALS" -> Ok(SiliconCrystals)
    "PRECIOUS_STONES" -> Ok(PreciousStones)
    "ICE_WATER" -> Ok(IceWater)
    "AMMONIA_ICE" -> Ok(AmmoniaIce)
    "IRON_ORE" -> Ok(IronOre)
    "COPPER_ORE" -> Ok(CopperOre)
    "SILVER_ORE" -> Ok(SilverOre)
    "ALUMINUM_ORE" -> Ok(AluminumOre)
    "GOLD_ORE" -> Ok(GoldOre)
    "PLATINUM_ORE" -> Ok(PlatinumOre)
    "DIAMONDS" -> Ok(Diamonds)
    "URANITE_ORE" -> Ok(UraniteOre)
    "MERITIUM_ORE" -> Ok(MeritiumOre)
    _ -> Error(Nil)
  }
}

pub fn mount_deposit_decoder() -> Decoder(MountDeposit) {
  use value <- decode.then(decode.string)
  case parse_mount_deposit(value) {
    Ok(mount_deposit) -> decode.success(mount_deposit)
    Error(Nil) -> decode.failure(QuartzSand, "MountDeposit")
  }
}

pub fn mount_deposit_to_string(mount_deposit: MountDeposit) -> String {
  case mount_deposit {
    QuartzSand -> "QUARTZ_SAND"
    SiliconCrystals -> "SILICON_CRYSTALS"
    PreciousStones -> "PRECIOUS_STONES"
    IceWater -> "ICE_WATER"
    AmmoniaIce -> "AMMONIA_ICE"
    IronOre -> "IRON_ORE"
    CopperOre -> "COPPER_ORE"
    SilverOre -> "SILVER_ORE"
    AluminumOre -> "ALUMINUM_ORE"
    GoldOre -> "GOLD_ORE"
    PlatinumOre -> "PLATINUM_ORE"
    Diamonds -> "DIAMONDS"
    UraniteOre -> "URANITE_ORE"
    MeritiumOre -> "MERITIUM_ORE"
  }
}

pub fn mount_deposit_to_json(mount_deposit: MountDeposit) -> Json {
  json.string(mount_deposit_to_string(mount_deposit))
}

pub type ShipCargo {
  ShipCargo(capacity: Int, units: Int, inventory: List(ShipCargoItem))
}

pub fn cargo_decoder() -> Decoder(ShipCargo) {
  use capacity <- decode.field("capacity", decode.int)
  use units <- decode.field("units", decode.int)
  use inventory <- decode.field("inventory", decode.list(cargo_item_decoder()))
  decode.success(ShipCargo(capacity:, units:, inventory:))
}

pub type ShipCargoItem {
  ShipCargoItem(
    symbol: TradeSymbol,
    name: String,
    description: String,
    units: Int,
  )
}

pub fn cargo_item_decoder() -> Decoder(ShipCargoItem) {
  use symbol <- decode.field("symbol", market.trade_symbol_decoder())
  use name <- decode.field("name", decode.string)
  use description <- decode.field("description", decode.string)
  use units <- decode.field("units", decode.int)
  decode.success(ShipCargoItem(symbol:, name:, description:, units:))
}

pub fn cargo_item_to_json(ship_cargo_item: ShipCargoItem) -> Json {
  let ShipCargoItem(symbol:, name:, description:, units:) = ship_cargo_item
  json.object([
    #("symbol", market.trade_symbol_to_json(symbol)),
    #("name", json.string(name)),
    #("description", json.string(description)),
    #("units", json.int(units)),
  ])
}

pub type ShipFuel {
  ShipFuel(current: Int, capacity: Int, consumed: Option(ShipFuelConsumed))
}

pub fn fuel_decoder() -> Decoder(ShipFuel) {
  use current <- decode.field("current", decode.int)
  use capacity <- decode.field("capacity", decode.int)
  use consumed <- decode.optional_field(
    "consumed",
    option.None,
    decode.optional(fuel_consumed_decoder()),
  )
  decode.success(ShipFuel(current:, capacity:, consumed:))
}

pub type ShipFuelConsumed {
  ShipFuelConsumed(amount: Int, timestamp: Timestamp)
}

pub fn fuel_consumed_decoder() -> Decoder(ShipFuelConsumed) {
  use amount <- decode.field("amount", decode.int)
  use timestamp <- decode.field("timestamp", global.timestamp_decoder())
  decode.success(ShipFuelConsumed(amount:, timestamp:))
}

pub type ShipComponentType {
  Frame
  Reactor
  Engine
}

pub fn parse_component_type(value: String) -> Result(ShipComponentType, Nil) {
  case value {
    "FRAME" -> Ok(Frame)
    "REACTOR" -> Ok(Reactor)
    "ENGINE" -> Ok(Engine)
    _ -> Error(Nil)
  }
}

pub fn component_type_decoder() -> Decoder(ShipComponentType) {
  use value <- decode.then(decode.string)
  case parse_component_type(value) {
    Ok(ship_component) -> decode.success(ship_component)
    Error(Nil) -> decode.failure(Frame, "ShipComponentType")
  }
}

pub fn component_type_to_string(
  ship_component_type: ShipComponentType,
) -> String {
  case ship_component_type {
    Frame -> "FRAME"
    Reactor -> "REACTOR"
    Engine -> "ENGINE"
  }
}

pub fn component_type_to_json(ship_component_type: ShipComponentType) -> Json {
  json.string(component_type_to_string(ship_component_type))
}

pub opaque type ShipComponentCondition {
  ShipComponentCondition(condition: Float)
}

pub fn parse_component_condition(
  value: Float,
) -> Result(ShipComponentCondition, Nil) {
  case value >=. 0.0 && value <=. 1.0 {
    True -> Ok(ShipComponentCondition(value))
    False -> Error(Nil)
  }
}

pub fn component_condition_decoder() -> Decoder(ShipComponentCondition) {
  use value <- decode.then(
    decode.one_of(decode.float, [
      decode.then(decode.int, fn(i) { decode.success(int.to_float(i)) }),
    ]),
  )
  case parse_component_condition(value) {
    Ok(ship_component_condition) -> decode.success(ship_component_condition)
    Error(Nil) ->
      decode.failure(ShipComponentCondition(0.0), "ShipComponentCondition")
  }
}

pub fn component_condition_to_float(
  ship_component_condition: ShipComponentCondition,
) -> Float {
  ship_component_condition.condition
}

pub fn component_condition_to_json(
  ship_component_condition: ShipComponentCondition,
) -> Json {
  json.float(component_condition_to_float(ship_component_condition))
}

pub opaque type ShipComponentIntegrity {
  ShipComponentIntegrity(value: Float)
}

pub fn parse_component_integrity(
  value: Float,
) -> Result(ShipComponentIntegrity, Nil) {
  case value >=. 0.0 && value <=. 1.0 {
    True -> Ok(ShipComponentIntegrity(value:))
    False -> Error(Nil)
  }
}

pub fn component_integrity_decoder() -> Decoder(ShipComponentIntegrity) {
  use value <- decode.then(
    decode.one_of(decode.float, [
      decode.then(decode.int, fn(i) { decode.success(int.to_float(i)) }),
    ]),
  )
  case parse_component_integrity(value) {
    Ok(ship_component_integrity) -> decode.success(ship_component_integrity)
    Error(Nil) ->
      decode.failure(ShipComponentIntegrity(0.0), "ShipComponentIntegrity")
  }
}

pub fn component_integrity_to_float(
  ship_component_integrity: ShipComponentIntegrity,
) -> Float {
  ship_component_integrity.value
}

pub fn component_integrity_to_json(
  ship_component_integrity: ShipComponentIntegrity,
) -> Json {
  json.float(component_integrity_to_float(ship_component_integrity))
}

pub type ShipComponentRequirements {
  ShipComponentRequirements(
    power: Option(Int),
    crew: Option(Int),
    slots: Option(Int),
  )
}

pub fn component_requirements_decoder() -> Decoder(ShipComponentRequirements) {
  use power <- decode.optional_field(
    "power",
    option.None,
    decode.optional(decode.int),
  )
  use crew <- decode.optional_field(
    "crew",
    option.None,
    decode.optional(decode.int),
  )
  use slots <- decode.optional_field(
    "slots",
    option.None,
    decode.optional(decode.int),
  )
  decode.success(ShipComponentRequirements(power:, crew:, slots:))
}

pub opaque type ShipComponentQuality {
  ShipComponentQuality(value: Int)
}

pub fn parse_component_quality(value: Int) -> Result(ShipComponentQuality, Nil) {
  Ok(ShipComponentQuality(value:))
}

pub fn component_quality_decoder() -> Decoder(ShipComponentQuality) {
  use value <- decode.then(decode.int)
  case parse_component_quality(value) {
    Ok(ship_component_quality) -> decode.success(ship_component_quality)
    Error(Nil) ->
      decode.failure(ShipComponentQuality(0), "ShipComponentQuality")
  }
}

pub fn component_quality_to_int(
  ship_component_quality: ShipComponentQuality,
) -> Int {
  let ShipComponentQuality(value) = ship_component_quality
  value
}

pub fn component_quality_to_json(
  ship_component_quality: ShipComponentQuality,
) -> Json {
  json.int(component_quality_to_int(ship_component_quality))
}

pub type ShipConditionEvent {
  ShipConditionEvent(
    symbol: ShipConditionEventSymbol,
    component: ShipComponentType,
    name: String,
    description: String,
  )
}

pub fn condition_event_decoder() -> Decoder(ShipConditionEvent) {
  use symbol <- decode.field("symbol", condition_event_symbol_decoder())
  use component <- decode.field("component", component_type_decoder())
  use name <- decode.field("name", decode.string)
  use description <- decode.field("description", decode.string)
  decode.success(ShipConditionEvent(symbol:, component:, name:, description:))
}

pub type ShipConditionEventSymbol {
  ReactorOverload
  EnergySpikeFromMineral
  SolarFlareInterference
  CoolantLeak
  PowerDistributionFluctuation
  MagneticFieldDisruption
  HullMicrometeoriteStrikes
  StructuralStressFractures
  CorrosiveMineralContamination
  ThermalExpansionMismatch
  VibrationDamageFromDrilling
  ElectromagneticFieldInterference
  ImpactWithExtractedDebris
  FuelEfficiencyDegradation
  CoolantSystemAgeing
  DustMicroabrasions
  ThrusterNozzleWear
  ExhaustPortClogging
  BearingLubricationFade
  SensorCalibrationDrift
  HullMicrometeoriteDamage
  SpaceDebrisCollision
  ThermalStress
  VibrationOverload
  PressureDifferentialStress
  ElectromagneticSurgeEffects
  AtmosphericEntryHeat
}

pub fn parse_condition_event_symbol(
  value: String,
) -> Result(ShipConditionEventSymbol, Nil) {
  case value {
    "REACTOR_OVERLOAD" -> Ok(ReactorOverload)
    "ENERGY_SPIKE_FROM_MINERAL" -> Ok(EnergySpikeFromMineral)
    "SOLAR_FLARE_INTERFERENCE" -> Ok(SolarFlareInterference)
    "COOLANT_LEAK" -> Ok(CoolantLeak)
    "POWER_DISTRIBUTION_FLUCTUATION" -> Ok(PowerDistributionFluctuation)
    "MAGNETIC_FIELD_DISRUPTION" -> Ok(MagneticFieldDisruption)
    "HULL_MICROMETEORITE_STRIKES" -> Ok(HullMicrometeoriteStrikes)
    "STRUCTURAL_STRESS_FRACTURES" -> Ok(StructuralStressFractures)
    "CORROSIVE_MINERAL_CONTAMINATION" -> Ok(CorrosiveMineralContamination)
    "THERMAL_EXPANSION_MISMATCH" -> Ok(ThermalExpansionMismatch)
    "VIBRATION_DAMAGE_FROM_DRILLING" -> Ok(VibrationDamageFromDrilling)
    "ELECTROMAGNETIC_FIELD_INTERFERENCE" -> Ok(ElectromagneticFieldInterference)
    "IMPACT_WITH_EXTRACTED_DEBRIS" -> Ok(ImpactWithExtractedDebris)
    "FUEL_EFFICIENCY_DEGRADATION" -> Ok(FuelEfficiencyDegradation)
    "COOLANT_SYSTEM_AGEING" -> Ok(CoolantSystemAgeing)
    "DUST_MICROABRASIONS" -> Ok(DustMicroabrasions)
    "THRUSTER_NOZZLE_WEAR" -> Ok(ThrusterNozzleWear)
    "EXHAUST_PORT_CLOGGING" -> Ok(ExhaustPortClogging)
    "BEARING_LUBRICATION_FADE" -> Ok(BearingLubricationFade)
    "SENSOR_CALIBRATION_DRIFT" -> Ok(SensorCalibrationDrift)
    "HULL_MICROMETEORITE_DAMAGE" -> Ok(HullMicrometeoriteDamage)
    "SPACE_DEBRIS_COLLISION" -> Ok(SpaceDebrisCollision)
    "THERMAL_STRESS" -> Ok(ThermalStress)
    "VIBRATION_OVERLOAD" -> Ok(VibrationOverload)
    "PRESSURE_DIFFERENTIAL_STRESS" -> Ok(PressureDifferentialStress)
    "ELECTROMAGNETIC_SURGE_EFFECTS" -> Ok(ElectromagneticSurgeEffects)
    "ATMOSPHERIC_ENTRY_HEAT" -> Ok(AtmosphericEntryHeat)
    _ -> Error(Nil)
  }
}

pub fn condition_event_symbol_decoder() -> Decoder(ShipConditionEventSymbol) {
  use value <- decode.then(decode.string)
  case parse_condition_event_symbol(value) {
    Ok(ship_condition_event_symbol) ->
      decode.success(ship_condition_event_symbol)
    Error(Nil) -> decode.failure(ReactorOverload, "ShipConditionEventSymbol")
  }
}

pub fn condition_event_symbol_to_string(
  ship_condition_event_symbol: ShipConditionEventSymbol,
) -> String {
  case ship_condition_event_symbol {
    ReactorOverload -> "REACTOR_OVERLOAD"
    EnergySpikeFromMineral -> "ENERGY_SPIKE_FROM_MINERAL"
    SolarFlareInterference -> "SOLAR_FLARE_INTERFERENCE"
    CoolantLeak -> "COOLANT_LEAK"
    PowerDistributionFluctuation -> "POWER_DISTRIBUTION_FLUCTUATION"
    MagneticFieldDisruption -> "MAGNETIC_FIELD_DISRUPTION"
    HullMicrometeoriteStrikes -> "HULL_MICROMETEORITE_STRIKES"
    StructuralStressFractures -> "STRUCTURAL_STRESS_FRACTURES"
    CorrosiveMineralContamination -> "CORROSIVE_MINERAL_CONTAMINATION"
    ThermalExpansionMismatch -> "THERMAL_EXPANSION_MISMATCH"
    VibrationDamageFromDrilling -> "VIBRATION_DAMAGE_FROM_DRILLING"
    ElectromagneticFieldInterference -> "ELECTROMAGNETIC_FIELD_INTERFERENCE"
    ImpactWithExtractedDebris -> "IMPACT_WITH_EXTRACTED_DEBRIS"
    FuelEfficiencyDegradation -> "FUEL_EFFICIENCY_DEGRADATION"
    CoolantSystemAgeing -> "COOLANT_SYSTEM_AGEING"
    DustMicroabrasions -> "DUST_MICROABRASIONS"
    ThrusterNozzleWear -> "THRUSTER_NOZZLE_WEAR"
    ExhaustPortClogging -> "EXHAUST_PORT_CLOGGING"
    BearingLubricationFade -> "BEARING_LUBRICATION_FADE"
    SensorCalibrationDrift -> "SENSOR_CALIBRATION_DRIFT"
    HullMicrometeoriteDamage -> "HULL_MICROMETEORITE_DAMAGE"
    SpaceDebrisCollision -> "SPACE_DEBRIS_COLLISION"
    ThermalStress -> "THERMAL_STRESS"
    VibrationOverload -> "VIBRATION_OVERLOAD"
    PressureDifferentialStress -> "PRESSURE_DIFFERENTIAL_STRESS"
    ElectromagneticSurgeEffects -> "ELECTROMAGNETIC_SURGE_EFFECTS"
    AtmosphericEntryHeat -> "ATMOSPHERIC_ENTRY_HEAT"
  }
}

pub fn condition_event_symbol_to_json(
  ship_condition_event_symbol: ShipConditionEventSymbol,
) -> Json {
  json.string(condition_event_symbol_to_string(ship_condition_event_symbol))
}

pub type ShipModificationTransaction {
  ShipModificationTransaction(
    waypoint_symbol: WaypointSymbol,
    ship_symbol: ShipSymbol,
    trade_symbol: TradeSymbol,
    total_price: Int,
    timestamp: Timestamp,
  )
}

pub fn modification_transaction_decoder() -> Decoder(
  ShipModificationTransaction,
) {
  use waypoint_symbol <- decode.field(
    "waypointSymbol",
    identifier.waypoint_symbol_decoder(),
  )
  use ship_symbol <- decode.field(
    "shipSymbol",
    identifier.ship_symbol_decoder(),
  )
  use trade_symbol <- decode.field("tradeSymbol", market.trade_symbol_decoder())
  use total_price <- decode.field("totalPrice", decode.int)
  use timestamp <- decode.field("timestamp", global.timestamp_decoder())
  decode.success(ShipModificationTransaction(
    waypoint_symbol:,
    ship_symbol:,
    trade_symbol:,
    total_price:,
    timestamp:,
  ))
}

pub fn modification_transaction_to_json(
  ship_modification_transaction: ShipModificationTransaction,
) -> Json {
  let ShipModificationTransaction(
    waypoint_symbol:,
    ship_symbol:,
    trade_symbol:,
    total_price:,
    timestamp:,
  ) = ship_modification_transaction
  json.object([
    #("waypointSymbol", identifier.waypoint_symbol_to_json(waypoint_symbol)),
    #("shipSymbol", identifier.ship_symbol_to_json(ship_symbol)),
    #("tradeSymbol", market.trade_symbol_to_json(trade_symbol)),
    #("totalPrice", json.int(total_price)),
    #("timestamp", global.timestamp_to_json(timestamp)),
  ])
}

pub type ShipScrapTransaction {
  ShipScrapTransaction(
    waypoint_symbol: WaypointSymbol,
    ship_symbol: ShipSymbol,
    total_price: Int,
    timestamp: Timestamp,
  )
}

pub fn scrap_transaction_decoder() -> Decoder(ShipScrapTransaction) {
  use waypoint_symbol <- decode.field(
    "waypointSymbol",
    identifier.waypoint_symbol_decoder(),
  )
  use ship_symbol <- decode.field(
    "shipSymbol",
    identifier.ship_symbol_decoder(),
  )
  use total_price <- decode.field("totalPrice", decode.int)
  use timestamp <- decode.field("timestamp", global.timestamp_decoder())
  decode.success(ShipScrapTransaction(
    waypoint_symbol:,
    ship_symbol:,
    total_price:,
    timestamp:,
  ))
}

pub fn scrap_transaction_to_json(
  ship_scrap_transaction: ShipScrapTransaction,
) -> Json {
  let ShipScrapTransaction(
    waypoint_symbol:,
    ship_symbol:,
    total_price:,
    timestamp:,
  ) = ship_scrap_transaction
  json.object([
    #("waypoint_symbol", identifier.waypoint_symbol_to_json(waypoint_symbol)),
    #("ship_symbol", symbol_to_json(ship_symbol)),
    #("total_price", json.int(total_price)),
    #("timestamp", global.timestamp_to_json(timestamp)),
  ])
}

pub type ShipRepairTransaction {
  ShipRepairTransaction(
    waypoint_symbol: WaypointSymbol,
    ship_symbol: ShipSymbol,
    total_price: Int,
    timestamp: Timestamp,
  )
}

pub fn repair_transaction_decoder() -> Decoder(ShipRepairTransaction) {
  use waypoint_symbol <- decode.field(
    "waypointSymbol",
    identifier.waypoint_symbol_decoder(),
  )
  use ship_symbol <- decode.field(
    "shipSymbol",
    identifier.ship_symbol_decoder(),
  )
  use total_price <- decode.field("totalPrice", decode.int)
  use timestamp <- decode.field("timestamp", global.timestamp_decoder())
  decode.success(ShipRepairTransaction(
    waypoint_symbol:,
    ship_symbol:,
    total_price:,
    timestamp:,
  ))
}

pub fn repair_transaction_to_json(
  ship_repair_transaction: ShipRepairTransaction,
) -> Json {
  let ShipRepairTransaction(
    waypoint_symbol:,
    ship_symbol:,
    total_price:,
    timestamp:,
  ) = ship_repair_transaction
  json.object([
    #("waypointSymbol", identifier.waypoint_symbol_to_json(waypoint_symbol)),
    #("shipSymbol", identifier.ship_symbol_to_json(ship_symbol)),
    #("totalPrice", json.int(total_price)),
    #("timestamp", global.timestamp_to_json(timestamp)),
  ])
}

pub type ShipRefinementProduce {
  Iron
  Copper
  Silver
  Gold
  Aluminum
  Platinum
  Uranite
  Meritium
  Fuel
}

pub fn parse_refinement_produce(
  value: String,
) -> Result(ShipRefinementProduce, Nil) {
  case value {
    "IRON" -> Ok(Iron)
    "COPPER" -> Ok(Copper)
    "SILVER" -> Ok(Silver)
    "GOLD" -> Ok(Gold)
    "ALUMINUM" -> Ok(Aluminum)
    "PLATINUM" -> Ok(Platinum)
    "URANITE" -> Ok(Uranite)
    "MERITIUM" -> Ok(Meritium)
    "FUEL" -> Ok(Fuel)
    _ -> Error(Nil)
  }
}

pub fn refinement_produce_decoder() -> Decoder(ShipRefinementProduce) {
  use value <- decode.then(decode.string)
  case parse_refinement_produce(value) {
    Ok(ship_refinement_produce) -> decode.success(ship_refinement_produce)
    Error(Nil) -> decode.failure(Iron, "RefinementProduce")
  }
}

pub fn refinement_produce_to_string(
  ship_refinement_produce: ShipRefinementProduce,
) -> String {
  case ship_refinement_produce {
    Iron -> "IRON"
    Copper -> "COPPER"
    Silver -> "SILVER"
    Gold -> "GOLD"
    Aluminum -> "ALUMINUM"
    Platinum -> "PLATINUM"
    Uranite -> "URANITE"
    Meritium -> "MERITIUM"
    Fuel -> "FUEL"
  }
}

pub fn refinement_produce_to_json(
  ship_refinement_produce: ShipRefinementProduce,
) -> Json {
  json.string(refinement_produce_to_string(ship_refinement_produce))
}

pub type ShipRefinementYield {
  ShipRefinementYield(trade_symbol: TradeSymbol, units: Int)
}

pub fn refinement_yield_decoder() -> Decoder(ShipRefinementYield) {
  use trade_symbol <- decode.field("tradeSymbol", market.trade_symbol_decoder())
  use units <- decode.field("units", decode.int)
  decode.success(ShipRefinementYield(trade_symbol:, units:))
}

pub fn refinement_yield_to_json(
  ship_refinement_yield: ShipRefinementYield,
) -> json.Json {
  let ShipRefinementYield(trade_symbol:, units:) = ship_refinement_yield
  json.object([
    #("tradeSymbol", market.trade_symbol_to_json(trade_symbol)),
    #("units", json.int(units)),
  ])
}

pub type Siphon {
  Siphon(ship_symbol: ShipSymbol, yield: SiphonYield)
}

pub fn siphon_decoder() -> Decoder(Siphon) {
  use ship_symbol <- decode.field(
    "shipSymbol",
    identifier.ship_symbol_decoder(),
  )
  use yield <- decode.field("yield", siphon_yield_decoder())
  decode.success(Siphon(ship_symbol:, yield:))
}

pub fn siphon_to_json(siphon: Siphon) -> Json {
  let Siphon(ship_symbol:, yield:) = siphon
  json.object([
    #("shipSymbol", symbol_to_json(ship_symbol)),
    #("yield", siphon_yield_to_json(yield)),
  ])
}

pub type SiphonYield {
  SiphonYield(symbol: TradeSymbol, units: Int)
}

pub fn siphon_yield_decoder() -> Decoder(SiphonYield) {
  use symbol <- decode.field("symbol", market.trade_symbol_decoder())
  use units <- decode.field("units", decode.int)
  decode.success(SiphonYield(symbol:, units:))
}

pub fn siphon_yield_to_json(siphon_yield: SiphonYield) -> Json {
  let SiphonYield(symbol:, units:) = siphon_yield
  json.object([
    #("symbol", market.trade_symbol_to_json(symbol)),
    #("units", json.int(units)),
  ])
}

pub type Extraction {
  Extraction(ship_symbol: ShipSymbol, yield: ExtractionYield)
}

pub fn extraction_decoder() -> Decoder(Extraction) {
  use ship_symbol <- decode.field(
    "shipSymbol",
    identifier.ship_symbol_decoder(),
  )
  use yield <- decode.field("yield", extraction_yield_decoder())
  decode.success(Extraction(ship_symbol:, yield:))
}

pub fn extraction_to_json(extraction: Extraction) -> Json {
  let Extraction(ship_symbol:, yield:) = extraction
  json.object([
    #("shipSymbol", identifier.ship_symbol_to_json(ship_symbol)),
    #("yield", extraction_yield_to_json(yield)),
  ])
}

pub type ExtractionYield {
  ExtractionYield(symbol: TradeSymbol, units: Int)
}

pub fn extraction_yield_decoder() -> Decoder(ExtractionYield) {
  use symbol <- decode.field("symbol", market.trade_symbol_decoder())
  use units <- decode.field("units", decode.int)
  decode.success(ExtractionYield(symbol:, units:))
}

pub fn extraction_yield_to_json(extraction_yield: ExtractionYield) -> Json {
  let ExtractionYield(symbol:, units:) = extraction_yield
  json.object([
    #("symbol", market.trade_symbol_to_json(symbol)),
    #("units", json.int(units)),
  ])
}

pub type Survey {
  Survey(
    signature: SurveySignature,
    symbol: WaypointSymbol,
    deposits: List(SurveyDeposit),
    expiration: Timestamp,
    size: SurveySize,
  )
}

pub fn survey_decoder() -> Decoder(Survey) {
  use signature <- decode.field("signature", survey_signature_decoder())
  use symbol <- decode.field("symbol", identifier.waypoint_symbol_decoder())
  use deposits <- decode.field(
    "deposits",
    decode.list(survey_deposit_decoder()),
  )
  use expiration <- decode.field("expiration", global.timestamp_decoder())
  use size <- decode.field("size", survey_size_decoder())
  decode.success(Survey(signature:, symbol:, deposits:, expiration:, size:))
}

pub fn survey_to_json(survey: Survey) -> Json {
  json.object([
    #("signature", survey_signature_to_json(survey.signature)),
    #("symbol", identifier.waypoint_symbol_to_json(survey.symbol)),
    #("deposits", json.array(survey.deposits, survey_deposit_to_json)),
    #("expiration", global.timestamp_to_json(survey.expiration)),
    #("size", survey_size_to_json(survey.size)),
  ])
}

pub type SurveySignature =
  identifier.SurveySignature

pub const parse_survey_signature = identifier.parse_survey_signature

pub const survey_signature_decoder = identifier.survey_signature_decoder

pub const survey_signature_to_string = identifier.survey_signature_to_string

pub const survey_signature_to_json = identifier.survey_signature_to_json

pub type SurveyDeposit {
  SurveyDeposit(symbol: TradeSymbol)
}

pub fn survey_deposit_decoder() -> Decoder(SurveyDeposit) {
  use symbol <- decode.field("symbol", market.trade_symbol_decoder())
  decode.success(SurveyDeposit(symbol:))
}

pub fn survey_deposit_to_json(survey_deposit: SurveyDeposit) -> Json {
  let SurveyDeposit(symbol:) = survey_deposit
  json.object([
    #("symbol", market.trade_symbol_to_json(symbol)),
  ])
}

pub type SurveySize {
  Small
  Moderate
  Large
}

pub fn parse_survey_size(value: String) -> Result(SurveySize, Nil) {
  case value {
    "SMALL" -> Ok(Small)
    "MODERATE" -> Ok(Moderate)
    "LARGE" -> Ok(Large)
    _ -> Error(Nil)
  }
}

pub fn survey_size_decoder() -> Decoder(SurveySize) {
  use value <- decode.then(decode.string)
  case parse_survey_size(value) {
    Ok(survey_size) -> decode.success(survey_size)
    Error(Nil) -> decode.failure(Small, "SurveySize")
  }
}

pub fn survey_size_to_string(survey_size: SurveySize) -> String {
  case survey_size {
    Small -> "SMALL"
    Moderate -> "MODERATE"
    Large -> "LARGE"
  }
}

pub fn survey_size_to_json(survey_size: SurveySize) -> Json {
  json.string(survey_size_to_string(survey_size))
}

pub type ShipCooldown {
  ShipCooldown(
    ship_symbol: ShipSymbol,
    total_seconds: Int,
    remaining_seconds: Int,
    expiration: Option(Timestamp),
  )
}

pub fn cooldown_decoder() -> Decoder(ShipCooldown) {
  use ship_symbol <- decode.field(
    "shipSymbol",
    identifier.ship_symbol_decoder(),
  )
  use total_seconds <- decode.field("totalSeconds", decode.int)
  use remaining_seconds <- decode.field("remainingSeconds", decode.int)
  use expiration <- decode.optional_field(
    "expiration",
    option.None,
    decode.optional(global.timestamp_decoder()),
  )
  decode.success(ShipCooldown(
    ship_symbol:,
    total_seconds:,
    remaining_seconds:,
    expiration:,
  ))
}

pub fn cooldown_to_json(ship_cooldown: ShipCooldown) -> Json {
  let ShipCooldown(
    ship_symbol:,
    total_seconds:,
    remaining_seconds:,
    expiration:,
  ) = ship_cooldown
  json.object([
    #("shipSymbol", identifier.ship_symbol_to_json(ship_symbol)),
    #("totalSeconds", json.int(total_seconds)),
    #("remainingSeconds", json.int(remaining_seconds)),
    #("expiration", json.nullable(expiration, global.timestamp_to_json)),
  ])
}
