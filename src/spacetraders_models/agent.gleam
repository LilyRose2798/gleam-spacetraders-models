import gleam/dynamic.{type Dynamic}
import gleam/dynamic/decode.{type Decoder}
import gleam/json.{type Json}
import gleam/option.{type Option}
import spacetraders_models/account.{type AccountId}
import spacetraders_models/faction.{type FactionSymbol}
import spacetraders_models/global.{type Timestamp}
import spacetraders_models/internal/identifier.{type WaypointSymbol}

pub type Agent {
  Agent(
    account_id: AccountId,
    symbol: AgentSymbol,
    headquarters: WaypointSymbol,
    credits: Int,
    starting_faction: FactionSymbol,
    ship_count: Int,
  )
}

pub fn decoder() -> Decoder(Agent) {
  use account_id <- decode.field("accountId", account.id_decoder())
  use symbol <- decode.field("symbol", symbol_decoder())
  use headquarters <- decode.field(
    "headquarters",
    identifier.waypoint_symbol_decoder(),
  )
  use credits <- decode.field("credits", decode.int)
  use starting_faction <- decode.field(
    "startingFaction",
    faction.symbol_decoder(),
  )
  use ship_count <- decode.field("shipCount", decode.int)
  decode.success(Agent(
    account_id:,
    symbol:,
    headquarters:,
    credits:,
    starting_faction:,
    ship_count:,
  ))
}

pub fn to_json(agent: Agent) -> Json {
  let Agent(
    account_id:,
    symbol:,
    headquarters:,
    credits:,
    starting_faction:,
    ship_count:,
  ) = agent
  json.object([
    #("accountId", account.id_to_json(account_id)),
    #("symbol", symbol_to_json(symbol)),
    #("headquarters", identifier.waypoint_symbol_to_json(headquarters)),
    #("credits", json.int(credits)),
    #("startingFaction", faction.symbol_to_json(starting_faction)),
    #("shipCount", json.int(ship_count)),
  ])
}

pub type AgentSymbol =
  identifier.AgentSymbol

pub const parse_symbol = identifier.parse_agent_symbol

pub const symbol_decoder = identifier.agent_symbol_decoder

pub const symbol_to_string = identifier.agent_symbol_to_string

pub const symbol_to_json = identifier.agent_symbol_to_json

pub type AgentToken =
  identifier.AgentToken

pub const parse_token = identifier.parse_agent_token

pub const token_decoder = identifier.agent_token_decoder

pub const token_to_string = identifier.agent_token_to_string

pub type AgentEvent {
  AgentEvent(
    id: AgentEventId,
    type_: String,
    message: String,
    data: Option(Dynamic),
    created_at: Timestamp,
  )
}

pub fn event_decoder() -> Decoder(AgentEvent) {
  use id <- decode.field("id", identifier.agent_event_id_decoder())
  use type_ <- decode.field("type", decode.string)
  use message <- decode.field("message", decode.string)
  use data <- decode.optional_field(
    "data",
    option.None,
    decode.optional(decode.dynamic),
  )
  use created_at <- decode.field("createdAt", global.timestamp_decoder())
  decode.success(AgentEvent(id:, type_:, message:, data:, created_at:))
}

pub fn event_to_json(agent_event: AgentEvent) -> Json {
  let AgentEvent(id:, type_:, message:, data: _, created_at:) = agent_event
  json.object([
    #("id", identifier.agent_event_id_to_json(id)),
    #("type", json.string(type_)),
    #("message", json.string(message)),
    #("data", json.null()),
    #("created_at", global.timestamp_to_json(created_at)),
  ])
}

pub type AgentEventId =
  identifier.AgentEventId

pub const parse_event_id = identifier.parse_agent_event_id

pub const event_id_decoder = identifier.agent_event_id_decoder

pub const event_id_to_string = identifier.agent_event_id_to_string

pub const event_id_to_json = identifier.agent_event_id_to_json

pub type PublicAgent {
  PublicAgent(
    symbol: AgentSymbol,
    headquarters: WaypointSymbol,
    credits: Int,
    starting_faction: FactionSymbol,
    ship_count: Int,
  )
}

pub fn public_decoder() -> Decoder(PublicAgent) {
  use symbol <- decode.field("symbol", symbol_decoder())
  use headquarters <- decode.field(
    "headquarters",
    identifier.waypoint_symbol_decoder(),
  )
  use credits <- decode.field("credits", decode.int)
  use starting_faction <- decode.field(
    "startingFaction",
    faction.symbol_decoder(),
  )
  use ship_count <- decode.field("shipCount", decode.int)
  decode.success(PublicAgent(
    symbol:,
    headquarters:,
    credits:,
    starting_faction:,
    ship_count:,
  ))
}

pub fn public_to_json(public_agent: PublicAgent) -> json.Json {
  let PublicAgent(
    symbol:,
    headquarters:,
    credits:,
    starting_faction:,
    ship_count:,
  ) = public_agent
  json.object([
    #("symbol", symbol_to_json(symbol)),
    #("headquarters", identifier.waypoint_symbol_to_json(headquarters)),
    #("credits", json.int(credits)),
    #("startingFaction", faction.symbol_to_json(starting_faction)),
    #("shipCount", json.int(ship_count)),
  ])
}
