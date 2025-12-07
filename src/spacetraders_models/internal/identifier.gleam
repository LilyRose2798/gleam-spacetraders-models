import gleam/dynamic/decode.{type Decoder}
import gleam/json.{type Json}
import gleam/result
import gleam/string
import spacetraders_models/internal/jwt

pub fn parse(constructor: fn(String) -> a, value: String) -> Result(a, Nil) {
  case string.length(value) >= 1 {
    True -> Ok(constructor(value))
    False -> Error(Nil)
  }
}

pub fn decoder(constructor: fn(String) -> a, expected: String) -> Decoder(a) {
  use value <- decode.then(decode.string)
  case parse(constructor, value) {
    Ok(system_symbol) -> decode.success(system_symbol)
    Error(Nil) -> decode.failure(constructor("invalid"), expected:)
  }
}

pub opaque type AccountId {
  AccountId(id: String)
}

pub fn parse_account_id(value: String) -> Result(AccountId, Nil) {
  parse(AccountId, value)
}

pub fn account_id_decoder() -> Decoder(AccountId) {
  decoder(AccountId, "AccountId")
}

pub fn account_id_to_string(account_id: AccountId) -> String {
  account_id.id
}

pub fn account_id_to_json(account_id: AccountId) -> Json {
  json.string(account_id_to_string(account_id))
}

pub opaque type AccountToken {
  AccountToken(token: String)
}

pub fn parse_account_token(value: String) -> Result(AccountToken, Nil) {
  use jwt <- result.try(jwt.parse(value) |> result.replace_error(Nil))
  case jwt.payload.subject {
    "account-token" -> Ok(AccountToken(value))
    _ -> Error(Nil)
  }
}

pub fn account_token_decoder() -> Decoder(AccountToken) {
  use value <- decode.then(decode.string)
  case parse_account_token(value) {
    Ok(token) -> decode.success(token)
    Error(_) -> decode.failure(AccountToken("invalid"), "AccountToken")
  }
}

pub fn account_token_to_string(account_token: AccountToken) -> String {
  account_token.token
}

pub opaque type AgentSymbol {
  AgentSymbol(symbol: String)
}

pub fn parse_agent_symbol(value: String) -> Result(AgentSymbol, Nil) {
  parse(AgentSymbol, value)
}

pub fn agent_symbol_decoder() -> Decoder(AgentSymbol) {
  decoder(AgentSymbol, "AgentSymbol")
}

pub fn agent_symbol_to_string(agent_symbol: AgentSymbol) -> String {
  agent_symbol.symbol
}

pub fn agent_symbol_to_json(agent_symbol: AgentSymbol) -> Json {
  json.string(agent_symbol_to_string(agent_symbol))
}

pub opaque type AgentToken {
  AgentToken(String)
}

pub fn parse_agent_token(value: String) -> Result(AgentToken, Nil) {
  use jwt <- result.try(jwt.parse(value) |> result.replace_error(Nil))
  case jwt.payload.subject {
    "agent-token" -> Ok(AgentToken(value))
    _ -> Error(Nil)
  }
}

pub fn agent_token_decoder() -> Decoder(AgentToken) {
  use value <- decode.then(decode.string)
  case parse_agent_token(value) {
    Ok(token) -> decode.success(token)
    Error(_) -> decode.failure(AgentToken("invalid"), "AgentToken")
  }
}

pub fn agent_token_to_string(agent_token: AgentToken) -> String {
  let AgentToken(value) = agent_token
  value
}

pub opaque type AgentEventId {
  AgentEventId(id: String)
}

pub fn parse_agent_event_id(value: String) -> Result(AgentEventId, Nil) {
  parse(AgentEventId, value)
}

pub fn agent_event_id_decoder() -> Decoder(AgentEventId) {
  decoder(AgentEventId, "AgentEventId")
}

pub fn agent_event_id_to_string(agent_event_id: AgentEventId) -> String {
  agent_event_id.id
}

pub fn agent_event_id_to_json(agent_event_id: AgentEventId) -> Json {
  json.string(agent_event_id_to_string(agent_event_id))
}

pub opaque type ShipSymbol {
  ShipSymbol(symbol: String)
}

pub fn parse_ship_symbol(value: String) -> Result(ShipSymbol, Nil) {
  parse(ShipSymbol, value)
}

pub fn ship_symbol_decoder() -> Decoder(ShipSymbol) {
  decoder(ShipSymbol, "ShipSymbol")
}

pub fn ship_symbol_to_string(ship_symbol: ShipSymbol) -> String {
  ship_symbol.symbol
}

pub fn ship_symbol_to_json(ship_symbol: ShipSymbol) -> Json {
  json.string(ship_symbol_to_string(ship_symbol))
}

pub opaque type ShipyardSymbol {
  ShipyardSymbol(symbol: String)
}

pub fn parse_shipyard_symbol(value: String) -> Result(ShipyardSymbol, Nil) {
  parse(ShipyardSymbol, value)
}

pub fn shipyard_symbol_decoder() -> Decoder(ShipyardSymbol) {
  decoder(ShipyardSymbol, "ShipyardSymbol")
}

pub fn shipyard_symbol_to_string(shipyard_symbol: ShipyardSymbol) -> String {
  shipyard_symbol.symbol
}

pub fn shipyard_symbol_to_json(shipyard_symbol: ShipyardSymbol) -> Json {
  json.string(shipyard_symbol_to_string(shipyard_symbol))
}

pub opaque type SystemSymbol {
  SystemSymbol(symbol: String)
}

pub fn parse_system_symbol(value: String) -> Result(SystemSymbol, Nil) {
  parse(SystemSymbol, value)
}

pub fn system_symbol_decoder() -> Decoder(SystemSymbol) {
  decoder(SystemSymbol, "SystemSymbol")
}

pub fn system_symbol_to_string(system_symbol: SystemSymbol) -> String {
  system_symbol.symbol
}

pub fn system_symbol_to_json(system_symbol: SystemSymbol) -> Json {
  json.string(system_symbol_to_string(system_symbol))
}

pub opaque type WaypointSymbol {
  WaypointSymbol(symbol: String)
}

pub fn parse_waypoint_symbol(value: String) -> Result(WaypointSymbol, Nil) {
  parse(WaypointSymbol, value)
}

pub fn waypoint_symbol_decoder() -> Decoder(WaypointSymbol) {
  decoder(WaypointSymbol, "WaypointSymbol")
}

pub fn waypoint_symbol_to_string(waypoint_symbol: WaypointSymbol) -> String {
  waypoint_symbol.symbol
}

pub fn waypoint_symbol_to_json(waypoint_symbol: WaypointSymbol) -> Json {
  json.string(waypoint_symbol_to_string(waypoint_symbol))
}

pub opaque type ConstellationSymbol {
  ConstellationSymbol(symbol: String)
}

pub fn parse_constellation_symbol(
  value: String,
) -> Result(ConstellationSymbol, Nil) {
  parse(ConstellationSymbol, value)
}

pub fn constellation_symbol_decoder() -> Decoder(ConstellationSymbol) {
  decoder(ConstellationSymbol, "ConstellationSymbol")
}

pub fn constellation_symbol_to_string(
  constellation_symbol: ConstellationSymbol,
) -> String {
  constellation_symbol.symbol
}

pub fn constellation_symbol_to_json(
  constellation_symbol: ConstellationSymbol,
) -> Json {
  json.string(constellation_symbol_to_string(constellation_symbol))
}

pub opaque type SectorSymbol {
  SectorSymbol(symbol: String)
}

pub fn parse_sector_symbol(value: String) -> Result(SectorSymbol, Nil) {
  parse(SectorSymbol, value)
}

pub fn sector_symbol_decoder() -> Decoder(SectorSymbol) {
  decoder(SectorSymbol, "SectorSymbol")
}

pub fn sector_symbol_to_string(sector_symbol: SectorSymbol) -> String {
  sector_symbol.symbol
}

pub fn sector_symbol_to_json(sector_symbol: SectorSymbol) -> Json {
  json.string(sector_symbol_to_string(sector_symbol))
}

pub opaque type MarketSymbol {
  MarketSymbol(symbol: String)
}

pub fn parse_market_symbol(value: String) -> Result(MarketSymbol, Nil) {
  parse(MarketSymbol, value)
}

pub fn market_symbol_decoder() -> Decoder(MarketSymbol) {
  decoder(MarketSymbol, "MarketSymbol")
}

pub fn market_symbol_to_string(market_symbol: MarketSymbol) -> String {
  market_symbol.symbol
}

pub fn market_symbol_to_json(market_symbol: MarketSymbol) -> Json {
  json.string(market_symbol_to_string(market_symbol))
}

pub opaque type ContractId {
  ContractId(id: String)
}

pub fn parse_contract_id(value: String) -> Result(ContractId, Nil) {
  parse(ContractId, value)
}

pub fn contract_id_decoder() -> Decoder(ContractId) {
  decoder(ContractId, "ContractId")
}

pub fn contract_id_to_string(contract_id: ContractId) -> String {
  contract_id.id
}

pub fn contract_id_to_json(contract_id: ContractId) -> Json {
  json.string(contract_id_to_string(contract_id))
}

pub opaque type SurveySignature {
  SurveySignature(signature: String)
}

pub fn parse_survey_signature(value: String) -> Result(SurveySignature, Nil) {
  parse(SurveySignature, value)
}

pub fn survey_signature_decoder() -> Decoder(SurveySignature) {
  decoder(SurveySignature, "SurveySignature")
}

pub fn survey_signature_to_string(survey_signature: SurveySignature) -> String {
  survey_signature.signature
}

pub fn survey_signature_to_json(survey_signature: SurveySignature) -> Json {
  json.string(survey_signature_to_string(survey_signature))
}
