import gleam/dynamic/decode.{type Decoder}
import gleam/json.{type Json}
import gleam/option.{type Option}
import spacetraders_models/agent.{type AgentSymbol}
import spacetraders_models/faction.{type FactionSymbol}
import spacetraders_models/global.{type Timestamp}
import spacetraders_models/internal/identifier.{
  type ShipSymbol, type SystemSymbol,
}
import spacetraders_models/market.{type TradeSymbol}

pub type Waypoint {
  Waypoint(
    symbol: WaypointSymbol,
    type_: WaypointType,
    system_symbol: SystemSymbol,
    x: Int,
    y: Int,
    orbitals: List(WaypointOrbital),
    orbits: Option(WaypointSymbol),
    faction: Option(WaypointFaction),
    traits: List(WaypointTrait),
    modifiers: Option(List(WaypointModifier)),
    chart: Option(WaypointChart),
    is_under_construction: Bool,
  )
}

pub fn decoder() -> Decoder(Waypoint) {
  use symbol <- decode.field("symbol", symbol_decoder())
  use type_ <- decode.field("type", type_decoder())
  use system_symbol <- decode.field(
    "systemSymbol",
    identifier.system_symbol_decoder(),
  )
  use x <- decode.field("x", decode.int)
  use y <- decode.field("y", decode.int)
  use orbitals <- decode.field("orbitals", decode.list(orbital_decoder()))
  use orbits <- decode.optional_field(
    "orbits",
    option.None,
    decode.optional(symbol_decoder()),
  )
  use chart <- decode.optional_field(
    "chart",
    option.None,
    decode.optional(chart_decoder()),
  )
  use faction <- decode.optional_field(
    "faction",
    option.None,
    decode.optional(faction_decoder()),
  )
  use traits <- decode.field("traits", decode.list(trait_decoder()))
  use modifiers <- decode.optional_field(
    "modifiers",
    option.None,
    decode.optional(decode.list(modifier_decoder())),
  )
  use is_under_construction <- decode.field("isUnderConstruction", decode.bool)
  decode.success(Waypoint(
    symbol:,
    type_:,
    system_symbol:,
    x:,
    y:,
    orbitals:,
    orbits:,
    faction:,
    traits:,
    modifiers:,
    chart:,
    is_under_construction:,
  ))
}

pub type WaypointSymbol =
  identifier.WaypointSymbol

pub const parse_symbol = identifier.parse_waypoint_symbol

pub const symbol_decoder = identifier.waypoint_symbol_decoder

pub const symbol_to_string = identifier.waypoint_symbol_to_string

pub const symbol_to_json = identifier.waypoint_symbol_to_json

pub type WaypointType {
  Planet
  GasGiant
  Moon
  OrbitalStation
  JumpGate
  AsteroidField
  Asteroid
  EngineeredAsteroid
  AsteroidBase
  Nebula
  DebrisField
  GravityWell
  ArtificialGravityWell
  FuelStation
}

pub fn parse_type(value: String) -> Result(WaypointType, Nil) {
  case value {
    "PLANET" -> Ok(Planet)
    "GAS_GIANT" -> Ok(GasGiant)
    "MOON" -> Ok(Moon)
    "ORBITAL_STATION" -> Ok(OrbitalStation)
    "JUMP_GATE" -> Ok(JumpGate)
    "ASTEROID_FIELD" -> Ok(AsteroidField)
    "ASTEROID" -> Ok(Asteroid)
    "ENGINEERED_ASTEROID" -> Ok(EngineeredAsteroid)
    "ASTEROID_BASE" -> Ok(AsteroidBase)
    "NEBULA" -> Ok(Nebula)
    "DEBRIS_FIELD" -> Ok(DebrisField)
    "GRAVITY_WELL" -> Ok(GravityWell)
    "ARTIFICIAL_GRAVITY_WELL" -> Ok(ArtificialGravityWell)
    "FUEL_STATION" -> Ok(FuelStation)
    _ -> Error(Nil)
  }
}

pub fn type_decoder() -> Decoder(WaypointType) {
  use value <- decode.then(decode.string)
  case parse_type(value) {
    Ok(waypoint_type) -> decode.success(waypoint_type)
    Error(Nil) -> decode.failure(Planet, "WaypointType")
  }
}

pub fn type_to_string(waypoint_type: WaypointType) -> String {
  case waypoint_type {
    Planet -> "PLANET"
    GasGiant -> "GAS_GIANT"
    Moon -> "MOON"
    OrbitalStation -> "ORBITAL_STATION"
    JumpGate -> "JUMP_GATE"
    AsteroidField -> "ASTEROID_FIELD"
    Asteroid -> "ASTEROID"
    EngineeredAsteroid -> "ENGINEERED_ASTEROID"
    AsteroidBase -> "ASTEROID_BASE"
    Nebula -> "NEBULA"
    DebrisField -> "DEBRIS_FIELD"
    GravityWell -> "GRAVITY_WELL"
    ArtificialGravityWell -> "ARTIFICIAL_GRAVITY_WELL"
    FuelStation -> "FUEL_STATION"
  }
}

pub fn type_to_json(waypoint_type: WaypointType) -> Json {
  json.string(type_to_string(waypoint_type))
}

pub type WaypointFaction {
  WaypointFaction(symbol: FactionSymbol)
}

pub fn faction_decoder() -> Decoder(WaypointFaction) {
  use symbol <- decode.field("symbol", faction.symbol_decoder())
  decode.success(WaypointFaction(symbol:))
}

pub fn faction_to_json(waypoint_faction: WaypointFaction) -> Json {
  let WaypointFaction(symbol:) = waypoint_faction
  json.object([
    #("symbol", faction.symbol_to_json(symbol)),
  ])
}

pub type WaypointTrait {
  WaypointTrait(symbol: WaypointTraitSymbol, name: String, description: String)
}

pub fn trait_decoder() -> Decoder(WaypointTrait) {
  use symbol <- decode.field("symbol", trait_symbol_decoder())
  use name <- decode.field("name", decode.string)
  use description <- decode.field("description", decode.string)
  decode.success(WaypointTrait(symbol:, name:, description:))
}

pub type WaypointTraitSymbol {
  Uncharted
  UnderConstruction
  Marketplace
  Shipyard
  Outpost
  ScatteredSettlements
  SprawlingCities
  MegaStructures
  PirateBase
  Overcrowded
  HighTech
  Corrupt
  Bureaucratic
  TradingHub
  Industrial
  BlackMarket
  ResearchFacility
  MilitaryBase
  SurveillanceOutpost
  ExplorationOutpost
  MineralDeposits
  CommonMetalDeposits
  PreciousMetalDeposits
  RareMetalDeposits
  MethanePools
  IceCrystals
  ExplosiveGases
  StrongMagnetosphere
  VibrantAuroras
  SaltFlats
  Canyons
  PerpetualDaylight
  PerpetualOvercast
  DrySeabeds
  MagmaSeas
  Supervolcanoes
  AshClouds
  VastRuins
  MutatedFlora
  Terraformed
  ExtremeTemperatures
  ExtremePressure
  DiverseLife
  ScarceLife
  Fossils
  WeakGravity
  StrongGravity
  CrushingGravity
  ToxicAtmosphere
  CorrosiveAtmosphere
  BreathableAtmosphere
  ThinAtmosphere
  Jovian
  Rocky
  Volcanic
  Frozen
  Swamp
  Barren
  Temperate
  Jungle
  Ocean
  Radioactive
  MicroGravityAnomalies
  DebrisCluster
  DeepCraters
  ShallowCraters
  UnstableComposition
  HollowedInterior
  Stripped
}

pub fn parse_trait_symbol(value: String) -> Result(WaypointTraitSymbol, Nil) {
  case value {
    "UNCHARTED" -> Ok(Uncharted)
    "UNDER_CONSTRUCTION" -> Ok(UnderConstruction)
    "MARKETPLACE" -> Ok(Marketplace)
    "SHIPYARD" -> Ok(Shipyard)
    "OUTPOST" -> Ok(Outpost)
    "SCATTERED_SETTLEMENTS" -> Ok(ScatteredSettlements)
    "SPRAWLING_CITIES" -> Ok(SprawlingCities)
    "MEGA_STRUCTURES" -> Ok(MegaStructures)
    "PIRATE_BASE" -> Ok(PirateBase)
    "OVERCROWDED" -> Ok(Overcrowded)
    "HIGH_TECH" -> Ok(HighTech)
    "CORRUPT" -> Ok(Corrupt)
    "BUREAUCRATIC" -> Ok(Bureaucratic)
    "TRADING_HUB" -> Ok(TradingHub)
    "INDUSTRIAL" -> Ok(Industrial)
    "BLACK_MARKET" -> Ok(BlackMarket)
    "RESEARCH_FACILITY" -> Ok(ResearchFacility)
    "MILITARY_BASE" -> Ok(MilitaryBase)
    "SURVEILLANCE_OUTPOST" -> Ok(SurveillanceOutpost)
    "EXPLORATION_OUTPOST" -> Ok(ExplorationOutpost)
    "MINERAL_DEPOSITS" -> Ok(MineralDeposits)
    "COMMON_METAL_DEPOSITS" -> Ok(CommonMetalDeposits)
    "PRECIOUS_METAL_DEPOSITS" -> Ok(PreciousMetalDeposits)
    "RARE_METAL_DEPOSITS" -> Ok(RareMetalDeposits)
    "METHANE_POOLS" -> Ok(MethanePools)
    "ICE_CRYSTALS" -> Ok(IceCrystals)
    "EXPLOSIVE_GASES" -> Ok(ExplosiveGases)
    "STRONG_MAGNETOSPHERE" -> Ok(StrongMagnetosphere)
    "VIBRANT_AURORAS" -> Ok(VibrantAuroras)
    "SALT_FLATS" -> Ok(SaltFlats)
    "CANYONS" -> Ok(Canyons)
    "PERPETUAL_DAYLIGHT" -> Ok(PerpetualDaylight)
    "PERPETUAL_OVERCAST" -> Ok(PerpetualOvercast)
    "DRY_SEABEDS" -> Ok(DrySeabeds)
    "MAGMA_SEAS" -> Ok(MagmaSeas)
    "SUPERVOLCANOES" -> Ok(Supervolcanoes)
    "ASH_CLOUDS" -> Ok(AshClouds)
    "VAST_RUINS" -> Ok(VastRuins)
    "MUTATED_FLORA" -> Ok(MutatedFlora)
    "TERRAFORMED" -> Ok(Terraformed)
    "EXTREME_TEMPERATURES" -> Ok(ExtremeTemperatures)
    "EXTREME_PRESSURE" -> Ok(ExtremePressure)
    "DIVERSE_LIFE" -> Ok(DiverseLife)
    "SCARCE_LIFE" -> Ok(ScarceLife)
    "FOSSILS" -> Ok(Fossils)
    "WEAK_GRAVITY" -> Ok(WeakGravity)
    "STRONG_GRAVITY" -> Ok(StrongGravity)
    "CRUSHING_GRAVITY" -> Ok(CrushingGravity)
    "TOXIC_ATMOSPHERE" -> Ok(ToxicAtmosphere)
    "CORROSIVE_ATMOSPHERE" -> Ok(CorrosiveAtmosphere)
    "BREATHABLE_ATMOSPHERE" -> Ok(BreathableAtmosphere)
    "THIN_ATMOSPHERE" -> Ok(ThinAtmosphere)
    "JOVIAN" -> Ok(Jovian)
    "ROCKY" -> Ok(Rocky)
    "VOLCANIC" -> Ok(Volcanic)
    "FROZEN" -> Ok(Frozen)
    "SWAMP" -> Ok(Swamp)
    "BARREN" -> Ok(Barren)
    "TEMPERATE" -> Ok(Temperate)
    "JUNGLE" -> Ok(Jungle)
    "OCEAN" -> Ok(Ocean)
    "RADIOACTIVE" -> Ok(Radioactive)
    "MICRO_GRAVITY_ANOMALIES" -> Ok(MicroGravityAnomalies)
    "DEBRIS_CLUSTER" -> Ok(DebrisCluster)
    "DEEP_CRATERS" -> Ok(DeepCraters)
    "SHALLOW_CRATERS" -> Ok(ShallowCraters)
    "UNSTABLE_COMPOSITION" -> Ok(UnstableComposition)
    "HOLLOWED_INTERIOR" -> Ok(HollowedInterior)
    "STRIPPED" -> Ok(Stripped)
    _ -> Error(Nil)
  }
}

pub fn trait_symbol_decoder() -> Decoder(WaypointTraitSymbol) {
  use value <- decode.then(decode.string)
  case parse_trait_symbol(value) {
    Ok(waypoint_trait_symbol) -> decode.success(waypoint_trait_symbol)
    Error(Nil) -> decode.failure(Uncharted, "WaypointTraitSymbol")
  }
}

pub fn trait_symbol_to_string(
  waypoint_trait_symbol: WaypointTraitSymbol,
) -> String {
  case waypoint_trait_symbol {
    Uncharted -> "UNCHARTED"
    UnderConstruction -> "UNDER_CONSTRUCTION"
    Marketplace -> "MARKETPLACE"
    Shipyard -> "SHIPYARD"
    Outpost -> "OUTPOST"
    ScatteredSettlements -> "SCATTERED_SETTLEMENTS"
    SprawlingCities -> "SPRAWLING_CITIES"
    MegaStructures -> "MEGA_STRUCTURES"
    PirateBase -> "PIRATE_BASE"
    Overcrowded -> "OVERCROWDED"
    HighTech -> "HIGH_TECH"
    Corrupt -> "CORRUPT"
    Bureaucratic -> "BUREAUCRATIC"
    TradingHub -> "TRADING_HUB"
    Industrial -> "INDUSTRIAL"
    BlackMarket -> "BLACK_MARKET"
    ResearchFacility -> "RESEARCH_FACILITY"
    MilitaryBase -> "MILITARY_BASE"
    SurveillanceOutpost -> "SURVEILLANCE_OUTPOST"
    ExplorationOutpost -> "EXPLORATION_OUTPOST"
    MineralDeposits -> "MINERAL_DEPOSITS"
    CommonMetalDeposits -> "COMMON_METAL_DEPOSITS"
    PreciousMetalDeposits -> "PRECIOUS_METAL_DEPOSITS"
    RareMetalDeposits -> "RARE_METAL_DEPOSITS"
    MethanePools -> "METHANE_POOLS"
    IceCrystals -> "ICE_CRYSTALS"
    ExplosiveGases -> "EXPLOSIVE_GASES"
    StrongMagnetosphere -> "STRONG_MAGNETOSPHERE"
    VibrantAuroras -> "VIBRANT_AURORAS"
    SaltFlats -> "SALT_FLATS"
    Canyons -> "CANYONS"
    PerpetualDaylight -> "PERPETUAL_DAYLIGHT"
    PerpetualOvercast -> "PERPETUAL_OVERCAST"
    DrySeabeds -> "DRY_SEABEDS"
    MagmaSeas -> "MAGMA_SEAS"
    Supervolcanoes -> "SUPERVOLCANOES"
    AshClouds -> "ASH_CLOUDS"
    VastRuins -> "VAST_RUINS"
    MutatedFlora -> "MUTATED_FLORA"
    Terraformed -> "TERRAFORMED"
    ExtremeTemperatures -> "EXTREME_TEMPERATURES"
    ExtremePressure -> "EXTREME_PRESSURE"
    DiverseLife -> "DIVERSE_LIFE"
    ScarceLife -> "SCARCE_LIFE"
    Fossils -> "FOSSILS"
    WeakGravity -> "WEAK_GRAVITY"
    StrongGravity -> "STRONG_GRAVITY"
    CrushingGravity -> "CRUSHING_GRAVITY"
    ToxicAtmosphere -> "TOXIC_ATMOSPHERE"
    CorrosiveAtmosphere -> "CORROSIVE_ATMOSPHERE"
    BreathableAtmosphere -> "BREATHABLE_ATMOSPHERE"
    ThinAtmosphere -> "THIN_ATMOSPHERE"
    Jovian -> "JOVIAN"
    Rocky -> "ROCKY"
    Volcanic -> "VOLCANIC"
    Frozen -> "FROZEN"
    Swamp -> "SWAMP"
    Barren -> "BARREN"
    Temperate -> "TEMPERATE"
    Jungle -> "JUNGLE"
    Ocean -> "OCEAN"
    Radioactive -> "RADIOACTIVE"
    MicroGravityAnomalies -> "MICRO_GRAVITY_ANOMALIES"
    DebrisCluster -> "DEBRIS_CLUSTER"
    DeepCraters -> "DEEP_CRATERS"
    ShallowCraters -> "SHALLOW_CRATERS"
    UnstableComposition -> "UNSTABLE_COMPOSITION"
    HollowedInterior -> "HOLLOWED_INTERIOR"
    Stripped -> "STRIPPED"
  }
}

pub fn trait_symbol_to_json(waypoint_trait_symbol: WaypointTraitSymbol) -> Json {
  json.string(trait_symbol_to_string(waypoint_trait_symbol))
}

pub type WaypointModifier {
  WaypointModifier(
    symbol: WaypointModifierSymbol,
    name: String,
    description: String,
  )
}

pub fn modifier_decoder() -> Decoder(WaypointModifier) {
  use symbol <- decode.field("symbol", modifier_symbol_decoder())
  use name <- decode.field("name", decode.string)
  use description <- decode.field("description", decode.string)
  decode.success(WaypointModifier(symbol:, name:, description:))
}

pub type WaypointModifierSymbol {
  ModifierStripped
  ModifierUnstable
  ModifierRadiationLeak
  ModifierCriticalLimit
  ModifierCivilUnrest
}

pub fn parse_modifier_symbol(
  value: String,
) -> Result(WaypointModifierSymbol, Nil) {
  case value {
    "STRIPPED" -> Ok(ModifierStripped)
    "UNSTABLE" -> Ok(ModifierUnstable)
    "RADIATION_LEAK" -> Ok(ModifierRadiationLeak)
    "CRITICAL_LIMIT" -> Ok(ModifierCriticalLimit)
    "CIVIL_UNREST" -> Ok(ModifierCivilUnrest)
    _ -> Error(Nil)
  }
}

pub fn modifier_symbol_decoder() -> Decoder(WaypointModifierSymbol) {
  use value <- decode.then(decode.string)
  case parse_modifier_symbol(value) {
    Ok(waypoint_modifier_symbol) -> decode.success(waypoint_modifier_symbol)
    Error(Nil) -> decode.failure(ModifierStripped, "WaypointModifierSymbol")
  }
}

pub fn modifier_symbol_to_string(
  waypoint_modifier_symbol: WaypointModifierSymbol,
) -> String {
  case waypoint_modifier_symbol {
    ModifierStripped -> "STRIPPED"
    ModifierUnstable -> "UNSTABLE"
    ModifierRadiationLeak -> "RADIATION_LEAK"
    ModifierCriticalLimit -> "CRITICAL_LIMIT"
    ModifierCivilUnrest -> "CIVIL_UNREST"
  }
}

pub fn modifier_symbol_to_json(
  waypoint_modifier_symbol: WaypointModifierSymbol,
) -> Json {
  json.string(modifier_symbol_to_string(waypoint_modifier_symbol))
}

pub type WaypointOrbital {
  WaypointOrbital(symbol: WaypointSymbol)
}

pub fn orbital_decoder() -> Decoder(WaypointOrbital) {
  use symbol <- decode.field("symbol", symbol_decoder())
  decode.success(WaypointOrbital(symbol:))
}

pub fn orbital_to_json(waypoint_orbital: WaypointOrbital) -> Json {
  let WaypointOrbital(symbol:) = waypoint_orbital
  json.object([
    #("symbol", symbol_to_json(symbol)),
  ])
}

pub type WaypointChart {
  WaypointChart(
    waypoint_symbol: WaypointSymbol,
    submitted_by: AgentSymbol,
    submitted_on: Timestamp,
  )
}

pub fn chart_decoder() -> Decoder(WaypointChart) {
  use waypoint_symbol <- decode.field("waypointSymbol", symbol_decoder())
  use submitted_by <- decode.field("submittedBy", agent.symbol_decoder())
  use submitted_on <- decode.field("submittedOn", global.timestamp_decoder())
  decode.success(WaypointChart(waypoint_symbol:, submitted_by:, submitted_on:))
}

pub fn chart_to_json(waypoint_chart: WaypointChart) -> Json {
  let WaypointChart(waypoint_symbol:, submitted_by:, submitted_on:) =
    waypoint_chart
  json.object([
    #("waypointSymbol", symbol_to_json(waypoint_symbol)),
    #("submittedBy", agent.symbol_to_json(submitted_by)),
    #("submittedOn", global.timestamp_to_json(submitted_on)),
  ])
}

pub type WaypointChartTransaction {
  WaypointChartTransaction(
    waypoint_symbol: WaypointSymbol,
    ship_symbol: ShipSymbol,
    total_price: Int,
    timestamp: Timestamp,
  )
}

pub fn chart_transaction_decoder() -> Decoder(WaypointChartTransaction) {
  use waypoint_symbol <- decode.field("waypointSymbol", symbol_decoder())
  use ship_symbol <- decode.field(
    "shipSymbol",
    identifier.ship_symbol_decoder(),
  )
  use total_price <- decode.field("totalPrice", decode.int)
  use timestamp <- decode.field("timestamp", global.timestamp_decoder())
  decode.success(WaypointChartTransaction(
    waypoint_symbol:,
    ship_symbol:,
    total_price:,
    timestamp:,
  ))
}

pub fn chart_transaction_to_json(
  waypoint_chart_transaction: WaypointChartTransaction,
) -> Json {
  let WaypointChartTransaction(
    waypoint_symbol:,
    ship_symbol:,
    total_price:,
    timestamp:,
  ) = waypoint_chart_transaction
  json.object([
    #("waypointSymbol", symbol_to_json(waypoint_symbol)),
    #("shipSymbol", identifier.ship_symbol_to_json(ship_symbol)),
    #("totalPrice", json.int(total_price)),
    #("timestamp", global.timestamp_to_json(timestamp)),
  ])
}

pub type ScannedWaypoint {
  ScannedWaypoint(
    symbol: WaypointSymbol,
    type_: WaypointType,
    system_symbol: SystemSymbol,
    x: Int,
    y: Int,
    orbitals: List(WaypointOrbital),
    faction: Option(WaypointFaction),
    traits: List(WaypointTrait),
    chart: Option(WaypointChart),
  )
}

pub fn scanned_decoder() -> Decoder(ScannedWaypoint) {
  use symbol <- decode.field("symbol", symbol_decoder())
  use type_ <- decode.field("type", type_decoder())
  use system_symbol <- decode.field(
    "systemSymbol",
    identifier.system_symbol_decoder(),
  )
  use x <- decode.field("x", decode.int)
  use y <- decode.field("y", decode.int)
  use orbitals <- decode.field("orbitals", decode.list(orbital_decoder()))
  use faction <- decode.optional_field(
    "faction",
    option.None,
    decode.optional(faction_decoder()),
  )
  use traits <- decode.field("traits", decode.list(trait_decoder()))
  use chart <- decode.optional_field(
    "chart",
    option.None,
    decode.optional(chart_decoder()),
  )
  decode.success(ScannedWaypoint(
    symbol:,
    type_:,
    system_symbol:,
    x:,
    y:,
    orbitals:,
    faction:,
    traits:,
    chart:,
  ))
}

pub type WaypointConstruction {
  WaypointConstruction(
    symbol: WaypointSymbol,
    materials: List(WaypointConstructionMaterial),
    is_complete: Bool,
  )
}

pub fn construction_decoder() -> Decoder(WaypointConstruction) {
  use symbol <- decode.field("symbol", identifier.waypoint_symbol_decoder())
  use materials <- decode.field(
    "materials",
    decode.list(construction_material_decoder()),
  )
  use is_complete <- decode.field("isComplete", decode.bool)
  decode.success(WaypointConstruction(symbol:, materials:, is_complete:))
}

pub fn construction_to_json(construction: WaypointConstruction) -> Json {
  let WaypointConstruction(symbol:, materials:, is_complete:) = construction
  json.object([
    #("symbol", identifier.waypoint_symbol_to_json(symbol)),
    #("materials", json.array(materials, construction_material_to_json)),
    #("isComplete", json.bool(is_complete)),
  ])
}

pub type WaypointConstructionMaterial {
  WaypointConstructionMaterial(
    trade_symbol: TradeSymbol,
    required: Int,
    fulfilled: Int,
  )
}

pub fn construction_material_decoder() -> Decoder(WaypointConstructionMaterial) {
  use trade_symbol <- decode.field("tradeSymbol", market.trade_symbol_decoder())
  use required <- decode.field("required", decode.int)
  use fulfilled <- decode.field("fulfilled", decode.int)
  decode.success(WaypointConstructionMaterial(
    trade_symbol:,
    required:,
    fulfilled:,
  ))
}

pub fn construction_material_to_json(
  construction_material: WaypointConstructionMaterial,
) -> Json {
  let WaypointConstructionMaterial(trade_symbol:, required:, fulfilled:) =
    construction_material
  json.object([
    #("tradeSymbol", market.trade_symbol_to_json(trade_symbol)),
    #("required", json.int(required)),
    #("fulfilled", json.int(fulfilled)),
  ])
}
