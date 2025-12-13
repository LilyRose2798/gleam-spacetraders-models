import gleam/bit_array
import gleam/dynamic.{type Dynamic}
import gleam/dynamic/decode.{type Decoder}
import gleam/int
import gleam/json.{type Json}
import gleam/option.{type Option}
import gleam/pair
import gleam/result
import gleam/string
import gleam/time/calendar.{type Month, Date}
import gleam/time/timestamp

pub type TokenParseError {
  InvalidToken(reason: JwtDecodeError)
  IncorrectTokenType
}

pub type JwtDecodeError {
  MissingHeader
  MissingPayload
  MissingSignature
  InvalidHeader
  InvalidPayload
}

type JwtAlgorithm {
  HS256
  HS384
  HS512
  RS256
  RS384
  RS512
  ES256
  ES384
  ES512
  PS256
  PS384
  PS512
  None
}

fn parse_jwt_algorithm(value: String) -> Result(JwtAlgorithm, Nil) {
  case value {
    "HS256" -> Ok(HS256)
    "HS384" -> Ok(HS384)
    "HS512" -> Ok(HS512)
    "RS256" -> Ok(RS256)
    "RS384" -> Ok(RS384)
    "RS512" -> Ok(RS512)
    "ES256" -> Ok(ES256)
    "ES384" -> Ok(ES384)
    "ES512" -> Ok(ES512)
    "PS256" -> Ok(PS256)
    "PS384" -> Ok(PS384)
    "PS512" -> Ok(PS512)
    "none" -> Ok(None)
    _ -> Error(Nil)
  }
}

fn jwt_algorithm_decoder() -> Decoder(JwtAlgorithm) {
  use value <- decode.then(decode.string)
  case parse_jwt_algorithm(value) {
    Ok(jwt_algorithm) -> decode.success(jwt_algorithm)
    Error(Nil) -> decode.failure(None, "JwtAlgorithm")
  }
}

type JwtHeader {
  JwtHeader(algorithm: JwtAlgorithm, token_type: String)
}

fn jwt_header_decoder() -> Decoder(JwtHeader) {
  use algorithm <- decode.field("alg", jwt_algorithm_decoder())
  use token_type <- decode.field("typ", decode.string)
  decode.success(JwtHeader(algorithm:, token_type:))
}

type JwtPayload {
  JwtPayload(
    identifier: String,
    version: String,
    reset_date: Option(Date),
    issued_at: Timestamp,
    subject: String,
  )
}

fn jwt_payload_decoder() -> Decoder(JwtPayload) {
  use identifier <- decode.field("identifier", decode.string)
  use version <- decode.field("version", decode.string)
  use reset_date <- decode.optional_field(
    "reset_date",
    option.None,
    decode.optional(date_decoder()),
  )
  use issued_at_unix <- decode.field("iat", decode.int)
  let issued_at = timestamp.from_unix_seconds(issued_at_unix)
  use subject <- decode.field("sub", decode.string)
  decode.success(JwtPayload(
    identifier:,
    version:,
    reset_date:,
    issued_at:,
    subject:,
  ))
}

type Jwt {
  Jwt(header: JwtHeader, payload: JwtPayload, signature: String)
}

fn parse_jwt(token: String) -> Result(Jwt, JwtDecodeError) {
  case string.split(token, ".") {
    [encoded_header, encoded_payload, signature, ..] -> {
      use header <- result.try(
        bit_array.base64_url_decode(encoded_header)
        |> result.replace_error(InvalidHeader)
        |> result.try(fn(x) {
          bit_array.to_string(x) |> result.replace_error(InvalidHeader)
        })
        |> result.try(fn(x) {
          json.parse(x, jwt_header_decoder())
          |> result.replace_error(InvalidHeader)
        }),
      )
      use payload <- result.try(
        bit_array.base64_url_decode(encoded_payload)
        |> result.replace_error(InvalidPayload)
        |> result.try(fn(x) {
          bit_array.to_string(x) |> result.replace_error(InvalidPayload)
        })
        |> result.try(fn(x) {
          json.parse(x, jwt_payload_decoder())
          |> result.replace_error(InvalidPayload)
        }),
      )
      Ok(Jwt(header:, payload:, signature:))
    }
    [_, _] -> Error(MissingSignature)
    [_] -> Error(MissingPayload)
    [] -> Error(MissingHeader)
  }
}

pub type Timestamp =
  timestamp.Timestamp

pub fn parse_timestamp(value: String) -> Result(Timestamp, Nil) {
  timestamp.parse_rfc3339(value)
}

pub fn timestamp_decoder() -> Decoder(Timestamp) {
  use value <- decode.then(decode.string)
  case parse_timestamp(value) {
    Ok(timestamp) -> decode.success(timestamp)
    Error(Nil) -> decode.failure(timestamp.from_unix_seconds(0), "Timestamp")
  }
}

pub fn timestamp_to_json(timestamp: Timestamp) -> Json {
  json.string(timestamp.to_rfc3339(timestamp, calendar.utc_offset))
}

pub type Date =
  calendar.Date

pub fn parse_date(value: String) -> Result(Date, Nil) {
  let bytes = bit_array.from_string(value)
  use #(year, bytes) <- result.try(parse_year(from: bytes))
  use bytes <- result.try(accept_byte(from: bytes, value: byte_minus))
  use #(month, bytes) <- result.try(parse_month_calendar(from: bytes))
  use bytes <- result.try(accept_byte(from: bytes, value: byte_minus))
  use #(day, bytes) <- result.try(parse_day_calendar(from: bytes, year:, month:))
  use Nil <- result.try(accept_empty(bytes))
  Ok(Date(year:, month:, day:))
}

pub fn date_decoder() -> Decoder(Date) {
  use value <- decode.then(decode.string)
  case parse_date(value) {
    Ok(date) -> decode.success(date)
    Error(Nil) -> decode.failure(Date(1970, calendar.January, 1), "Date")
  }
}

pub fn date_to_json(date: Date) -> Json {
  json.string(
    int.to_string(date.year)
    <> "-"
    <> int.to_string(calendar.month_to_int(date.month))
    <> "-"
    <> int.to_string(date.day),
  )
}

const byte_zero: Int = 0x30

const byte_nine: Int = 0x39

const byte_minus: Int = 0x2D

fn accept_byte(from bytes: BitArray, value value: Int) -> Result(BitArray, Nil) {
  case bytes {
    <<byte, remaining_bytes:bytes>> if byte == value -> Ok(remaining_bytes)
    _ -> Error(Nil)
  }
}

fn accept_empty(from bytes: BitArray) -> Result(Nil, Nil) {
  case bytes {
    <<>> -> Ok(Nil)
    _ -> Error(Nil)
  }
}

fn parse_digits(
  from bytes: BitArray,
  count count: Int,
) -> Result(#(Int, BitArray), Nil) {
  do_parse_digits(from: bytes, count:, acc: 0, k: 0)
}

fn do_parse_digits(
  from bytes: BitArray,
  count count: Int,
  acc acc: Int,
  k k: Int,
) -> Result(#(Int, BitArray), Nil) {
  case bytes {
    _ if k >= count -> Ok(#(acc, bytes))
    <<byte, remaining_bytes:bytes>> if byte_zero <= byte && byte <= byte_nine ->
      do_parse_digits(
        from: remaining_bytes,
        count:,
        acc: acc * 10 + { byte - 0x30 },
        k: k + 1,
      )
    _ -> Error(Nil)
  }
}

fn parse_year(from bytes: BitArray) -> Result(#(Int, BitArray), Nil) {
  parse_digits(from: bytes, count: 4)
}

// slightly modified version of parse_month that returns calendar.Month instead of Int
fn parse_month_calendar(from bytes: BitArray) -> Result(#(Month, BitArray), Nil) {
  use #(month, bytes) <- result.try(parse_digits(from: bytes, count: 2))
  calendar.month_from_int(month) |> result.map(pair.new(_, bytes))
}

// slightly modified version of parse_day that takes calendar.Month instead of Int
fn parse_day_calendar(
  from bytes: BitArray,
  year year: Int,
  month month: Month,
) -> Result(#(Int, BitArray), Nil) {
  use #(day, bytes) <- result.try(parse_digits(from: bytes, count: 2))
  let max_day = case month {
    calendar.January
    | calendar.March
    | calendar.May
    | calendar.July
    | calendar.August
    | calendar.October
    | calendar.December -> 31
    calendar.April | calendar.June | calendar.September | calendar.November ->
      30
    calendar.February -> {
      case is_leap_year(year) {
        True -> 29
        False -> 28
      }
    }
  }
  case 1 <= day && day <= max_day {
    True -> Ok(#(day, bytes))
    False -> Error(Nil)
  }
}

fn is_leap_year(year: Int) -> Bool {
  year % 4 == 0 && { year % 100 != 0 || year % 400 == 0 }
}

fn parse_identifier(
  constructor: fn(String) -> a,
  value: String,
) -> Result(a, Nil) {
  case string.length(value) >= 1 {
    True -> Ok(constructor(value))
    False -> Error(Nil)
  }
}

fn identifier_decoder(
  constructor: fn(String) -> a,
  expected: String,
) -> Decoder(a) {
  use value <- decode.then(decode.string)
  case parse_identifier(constructor, value) {
    Ok(system_symbol) -> decode.success(system_symbol)
    Error(Nil) -> decode.failure(constructor("invalid"), expected)
  }
}

pub type Account {
  Account(
    id: AccountId,
    email: Option(String),
    token: Option(String),
    created_at: Timestamp,
  )
}

pub fn account_decoder() -> Decoder(Account) {
  use id <- decode.field("id", account_id_decoder())
  use email <- decode.optional_field(
    "email",
    option.None,
    decode.optional(decode.string),
  )
  use token <- decode.optional_field(
    "token",
    option.None,
    decode.optional(decode.string),
  )
  use created_at <- decode.field("createdAt", timestamp_decoder())
  decode.success(Account(id:, email:, token:, created_at:))
}

pub fn account_to_json(account: Account) -> Json {
  let Account(id:, email:, token:, created_at:) = account
  json.object([
    #("id", account_id_to_json(id)),
    #("email", json.nullable(email, json.string)),
    #("token", json.nullable(token, json.string)),
    #("createdAt", timestamp_to_json(created_at)),
  ])
}

pub opaque type AccountId {
  AccountId(id: String)
}

pub fn parse_account_id(value: String) -> Result(AccountId, Nil) {
  parse_identifier(AccountId, value)
}

pub fn account_id_decoder() -> Decoder(AccountId) {
  identifier_decoder(AccountId, "AccountId")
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

pub fn parse_account_token(
  value: String,
) -> Result(AccountToken, TokenParseError) {
  use jwt <- result.try(parse_jwt(value) |> result.map_error(InvalidToken))
  case jwt.payload.subject {
    "account-token" -> Ok(AccountToken(value))
    _ -> Error(IncorrectTokenType)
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

pub fn account_token_to_json(account_token: AccountToken) -> Json {
  json.string(account_token_to_string(account_token))
}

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

pub fn agent_decoder() -> Decoder(Agent) {
  use account_id <- decode.field("accountId", account_id_decoder())
  use symbol <- decode.field("symbol", agent_symbol_decoder())
  use headquarters <- decode.field("headquarters", waypoint_symbol_decoder())
  use credits <- decode.field("credits", decode.int)
  use starting_faction <- decode.field(
    "startingFaction",
    faction_symbol_decoder(),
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

pub fn agent_to_json(agent: Agent) -> Json {
  let Agent(
    account_id:,
    symbol:,
    headquarters:,
    credits:,
    starting_faction:,
    ship_count:,
  ) = agent
  json.object([
    #("accountId", account_id_to_json(account_id)),
    #("symbol", agent_symbol_to_json(symbol)),
    #("headquarters", waypoint_symbol_to_json(headquarters)),
    #("credits", json.int(credits)),
    #("startingFaction", faction_symbol_to_json(starting_faction)),
    #("shipCount", json.int(ship_count)),
  ])
}

pub opaque type AgentSymbol {
  AgentSymbol(symbol: String)
}

pub fn parse_agent_symbol(value: String) -> Result(AgentSymbol, Nil) {
  parse_identifier(AgentSymbol, value)
}

pub fn agent_symbol_decoder() -> Decoder(AgentSymbol) {
  identifier_decoder(AgentSymbol, "AgentSymbol")
}

pub fn agent_symbol_to_string(agent_symbol: AgentSymbol) -> String {
  agent_symbol.symbol
}

pub fn agent_symbol_to_json(agent_symbol: AgentSymbol) -> Json {
  json.string(agent_symbol_to_string(agent_symbol))
}

pub opaque type AgentToken {
  AgentToken(token: String)
}

pub fn parse_agent_token(value: String) -> Result(AgentToken, TokenParseError) {
  use jwt <- result.try(parse_jwt(value) |> result.map_error(InvalidToken))
  case jwt.payload.subject {
    "agent-token" -> Ok(AgentToken(value))
    _ -> Error(IncorrectTokenType)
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
  agent_token.token
}

pub fn agent_token_to_json(agent_token: AgentToken) -> Json {
  json.string(agent_token_to_string(agent_token))
}

pub opaque type AgentEventId {
  AgentEventId(id: String)
}

pub fn parse_agent_event_id(value: String) -> Result(AgentEventId, Nil) {
  parse_identifier(AgentEventId, value)
}

pub fn agent_event_id_decoder() -> Decoder(AgentEventId) {
  identifier_decoder(AgentEventId, "AgentEventId")
}

pub fn agent_event_id_to_string(agent_event_id: AgentEventId) -> String {
  agent_event_id.id
}

pub fn agent_event_id_to_json(agent_event_id: AgentEventId) -> Json {
  json.string(agent_event_id_to_string(agent_event_id))
}

pub type AgentEvent {
  AgentEvent(
    id: AgentEventId,
    type_: String,
    message: String,
    data: Option(Dynamic),
    created_at: Timestamp,
  )
}

pub fn agent_event_decoder() -> Decoder(AgentEvent) {
  use id <- decode.field("id", agent_event_id_decoder())
  use type_ <- decode.field("type", decode.string)
  use message <- decode.field("message", decode.string)
  use data <- decode.optional_field(
    "data",
    option.None,
    decode.optional(decode.dynamic),
  )
  use created_at <- decode.field("createdAt", timestamp_decoder())
  decode.success(AgentEvent(id:, type_:, message:, data:, created_at:))
}

pub fn agent_event_to_json(agent_event: AgentEvent) -> Json {
  let AgentEvent(id:, type_:, message:, data: _, created_at:) = agent_event
  json.object([
    #("id", agent_event_id_to_json(id)),
    #("type", json.string(type_)),
    #("message", json.string(message)),
    #("data", json.null()),
    #("createdAt", timestamp_to_json(created_at)),
  ])
}

pub type PublicAgent {
  PublicAgent(
    symbol: AgentSymbol,
    headquarters: WaypointSymbol,
    credits: Int,
    starting_faction: FactionSymbol,
    ship_count: Int,
  )
}

pub fn public_agent_decoder() -> Decoder(PublicAgent) {
  use symbol <- decode.field("symbol", agent_symbol_decoder())
  use headquarters <- decode.field("headquarters", waypoint_symbol_decoder())
  use credits <- decode.field("credits", decode.int)
  use starting_faction <- decode.field(
    "startingFaction",
    faction_symbol_decoder(),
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

pub fn public_agent_to_json(public_agent: PublicAgent) -> Json {
  let PublicAgent(
    symbol:,
    headquarters:,
    credits:,
    starting_faction:,
    ship_count:,
  ) = public_agent
  json.object([
    #("symbol", agent_symbol_to_json(symbol)),
    #("headquarters", waypoint_symbol_to_json(headquarters)),
    #("credits", json.int(credits)),
    #("startingFaction", faction_symbol_to_json(starting_faction)),
    #("shipCount", json.int(ship_count)),
  ])
}

pub type Contract {
  Contract(
    id: ContractId,
    faction_symbol: FactionSymbol,
    type_: ContractType,
    terms: ContractTerms,
    accepted: Bool,
    fulfilled: Bool,
    deadline_to_accept: Option(Timestamp),
  )
}

pub fn contract_decoder() -> Decoder(Contract) {
  use id <- decode.field("id", contract_id_decoder())
  use faction_symbol <- decode.field("factionSymbol", faction_symbol_decoder())
  use type_ <- decode.field("type", contract_type_decoder())
  use terms <- decode.field("terms", contract_terms_decoder())
  use accepted <- decode.field("accepted", decode.bool)
  use fulfilled <- decode.field("fulfilled", decode.bool)
  use deadline_to_accept <- decode.optional_field(
    "deadlineToAccept",
    option.None,
    decode.optional(timestamp_decoder()),
  )
  decode.success(Contract(
    id:,
    faction_symbol:,
    type_:,
    terms:,
    accepted:,
    fulfilled:,
    deadline_to_accept:,
  ))
}

pub fn contract_to_json(contract: Contract) -> Json {
  let Contract(
    id:,
    faction_symbol:,
    type_:,
    terms:,
    accepted:,
    fulfilled:,
    deadline_to_accept:,
  ) = contract
  json.object([
    #("id", contract_id_to_json(id)),
    #("factionSymbol", faction_symbol_to_json(faction_symbol)),
    #("type", contract_type_to_json(type_)),
    #("terms", contract_terms_to_json(terms)),
    #("accepted", json.bool(accepted)),
    #("fulfilled", json.bool(fulfilled)),
    #("deadlineToAccept", json.nullable(deadline_to_accept, timestamp_to_json)),
  ])
}

pub opaque type ContractId {
  ContractId(id: String)
}

pub fn parse_contract_id(value: String) -> Result(ContractId, Nil) {
  parse_identifier(ContractId, value)
}

pub fn contract_id_decoder() -> Decoder(ContractId) {
  identifier_decoder(ContractId, "ContractId")
}

pub fn contract_id_to_string(contract_id: ContractId) -> String {
  contract_id.id
}

pub fn contract_id_to_json(contract_id: ContractId) -> Json {
  json.string(contract_id_to_string(contract_id))
}

pub type ContractType {
  ContractTypeProcurement
  ContractTypeTransport
  ContractTypeShuttle
}

pub fn parse_contract_type(value: String) -> Result(ContractType, Nil) {
  case value {
    "PROCUREMENT" -> Ok(ContractTypeProcurement)
    "TRANSPORT" -> Ok(ContractTypeTransport)
    "SHUTTLE" -> Ok(ContractTypeShuttle)
    _ -> Error(Nil)
  }
}

pub fn contract_type_decoder() -> Decoder(ContractType) {
  use value <- decode.then(decode.string)
  case parse_contract_type(value) {
    Ok(contract_type) -> decode.success(contract_type)
    Error(Nil) -> decode.failure(ContractTypeProcurement, "ContractType")
  }
}

pub fn contract_type_to_string(contract_type: ContractType) -> String {
  case contract_type {
    ContractTypeProcurement -> "PROCUREMENT"
    ContractTypeTransport -> "TRANSPORT"
    ContractTypeShuttle -> "SHUTTLE"
  }
}

pub fn contract_type_to_json(contract_type: ContractType) -> Json {
  json.string(contract_type_to_string(contract_type))
}

pub type ContractTerms {
  ContractTerms(
    deadline: Timestamp,
    payment: ContractPayment,
    deliver: Option(List(ContractDeliverGood)),
  )
}

pub fn contract_terms_decoder() -> Decoder(ContractTerms) {
  use deadline <- decode.field("deadline", timestamp_decoder())
  use payment <- decode.field("payment", contract_payment_decoder())
  use deliver <- decode.optional_field(
    "deliver",
    option.None,
    decode.optional(decode.list(contract_deliver_good_decoder())),
  )
  decode.success(ContractTerms(deadline:, payment:, deliver:))
}

pub fn contract_terms_to_json(contract_terms: ContractTerms) -> Json {
  let ContractTerms(deadline:, payment:, deliver:) = contract_terms
  json.object([
    #("deadline", timestamp_to_json(deadline)),
    #("payment", contract_payment_to_json(payment)),
    #(
      "deliver",
      json.nullable(deliver, json.array(_, contract_deliver_good_to_json)),
    ),
  ])
}

pub type ContractPayment {
  ContractPayment(on_accepted: Int, on_fulfilled: Int)
}

pub fn contract_payment_decoder() -> Decoder(ContractPayment) {
  use on_accepted <- decode.field("onAccepted", decode.int)
  use on_fulfilled <- decode.field("onFulfilled", decode.int)
  decode.success(ContractPayment(on_accepted:, on_fulfilled:))
}

pub fn contract_payment_to_json(contract_payment: ContractPayment) -> Json {
  let ContractPayment(on_accepted:, on_fulfilled:) = contract_payment
  json.object([
    #("onAccepted", json.int(on_accepted)),
    #("onFulfilled", json.int(on_fulfilled)),
  ])
}

pub type ContractDeliverGood {
  ContractDeliverGood(
    trade_symbol: TradeSymbol,
    destination_symbol: WaypointSymbol,
    units_required: Int,
    units_fulfilled: Int,
  )
}

pub fn contract_deliver_good_decoder() -> Decoder(ContractDeliverGood) {
  use trade_symbol <- decode.field("tradeSymbol", trade_symbol_decoder())
  use destination_symbol <- decode.field(
    "destinationSymbol",
    waypoint_symbol_decoder(),
  )
  use units_required <- decode.field("unitsRequired", decode.int)
  use units_fulfilled <- decode.field("unitsFulfilled", decode.int)
  decode.success(ContractDeliverGood(
    trade_symbol:,
    destination_symbol:,
    units_required:,
    units_fulfilled:,
  ))
}

pub fn contract_deliver_good_to_json(
  contract_deliver_good: ContractDeliverGood,
) -> Json {
  let ContractDeliverGood(
    trade_symbol:,
    destination_symbol:,
    units_required:,
    units_fulfilled:,
  ) = contract_deliver_good
  json.object([
    #("tradeSymbol", trade_symbol_to_json(trade_symbol)),
    #("destinationSymbol", waypoint_symbol_to_json(destination_symbol)),
    #("unitsRequired", json.int(units_required)),
    #("unitsFulfilled", json.int(units_fulfilled)),
  ])
}

pub type Faction {
  Faction(
    symbol: FactionSymbol,
    name: String,
    description: String,
    headquarters: Option(WaypointSymbol),
    traits: List(FactionTrait),
    is_recruiting: Bool,
  )
}

pub fn faction_decoder() -> Decoder(Faction) {
  use symbol <- decode.field("symbol", faction_symbol_decoder())
  use name <- decode.field("name", decode.string)
  use description <- decode.field("description", decode.string)
  use headquarters <- decode.optional_field(
    "headquarters",
    option.None,
    decode.optional(waypoint_symbol_decoder()),
  )
  use traits <- decode.field("traits", decode.list(faction_trait_decoder()))
  use is_recruiting <- decode.field("isRecruiting", decode.bool)
  decode.success(Faction(
    symbol:,
    name:,
    description:,
    headquarters:,
    traits:,
    is_recruiting:,
  ))
}

pub fn faction_to_json(faction: Faction) -> Json {
  let Faction(
    symbol:,
    name:,
    description:,
    headquarters:,
    traits:,
    is_recruiting:,
  ) = faction
  json.object([
    #("symbol", faction_symbol_to_json(symbol)),
    #("name", json.string(name)),
    #("description", json.string(description)),
    #("headquarters", json.nullable(headquarters, waypoint_symbol_to_json)),
    #("traits", json.array(traits, faction_trait_to_json)),
    #("isRecruiting", json.bool(is_recruiting)),
  ])
}

pub type FactionSymbol {
  FactionCosmic
  FactionVoid
  FactionGalactic
  FactionQuantum
  FactionDominion
  FactionAstro
  FactionCorsairs
  FactionObsidian
  FactionAegis
  FactionUnited
  FactionSolitary
  FactionCobalt
  FactionOmega
  FactionEcho
  FactionLord
  FactionCult
  FactionAncients
  FactionShadow
  FactionEthereal
}

pub fn parse_faction_symbol(value: String) -> Result(FactionSymbol, Nil) {
  case value {
    "COSMIC" -> Ok(FactionCosmic)
    "VOID" -> Ok(FactionVoid)
    "GALACTIC" -> Ok(FactionGalactic)
    "QUANTUM" -> Ok(FactionQuantum)
    "DOMINION" -> Ok(FactionDominion)
    "ASTRO" -> Ok(FactionAstro)
    "CORSAIRS" -> Ok(FactionCorsairs)
    "OBSIDIAN" -> Ok(FactionObsidian)
    "AEGIS" -> Ok(FactionAegis)
    "UNITED" -> Ok(FactionUnited)
    "SOLITARY" -> Ok(FactionSolitary)
    "COBALT" -> Ok(FactionCobalt)
    "OMEGA" -> Ok(FactionOmega)
    "ECHO" -> Ok(FactionEcho)
    "LORDS" -> Ok(FactionLord)
    "CULT" -> Ok(FactionCult)
    "ANCIENTS" -> Ok(FactionAncients)
    "SHADOW" -> Ok(FactionShadow)
    "ETHEREAL" -> Ok(FactionEthereal)
    _ -> Error(Nil)
  }
}

pub fn faction_symbol_decoder() -> Decoder(FactionSymbol) {
  use value <- decode.then(decode.string)
  case parse_faction_symbol(value) {
    Ok(faction_symbol) -> decode.success(faction_symbol)
    Error(Nil) -> decode.failure(FactionCosmic, "FactionSymbol")
  }
}

pub fn faction_symbol_to_string(faction_symbol: FactionSymbol) -> String {
  case faction_symbol {
    FactionCosmic -> "COSMIC"
    FactionVoid -> "VOID"
    FactionGalactic -> "GALACTIC"
    FactionQuantum -> "QUANTUM"
    FactionDominion -> "DOMINION"
    FactionAstro -> "ASTRO"
    FactionCorsairs -> "CORSAIRS"
    FactionObsidian -> "OBSIDIAN"
    FactionAegis -> "AEGIS"
    FactionUnited -> "UNITED"
    FactionSolitary -> "SOLITARY"
    FactionCobalt -> "COBALT"
    FactionOmega -> "OMEGA"
    FactionEcho -> "ECHO"
    FactionLord -> "LORDS"
    FactionCult -> "CULT"
    FactionAncients -> "ANCIENTS"
    FactionShadow -> "SHADOW"
    FactionEthereal -> "ETHEREAL"
  }
}

pub fn faction_symbol_to_json(faction_symbol: FactionSymbol) -> Json {
  json.string(faction_symbol_to_string(faction_symbol))
}

pub type FactionTrait {
  FactionTrait(symbol: FactionTraitSymbol, name: String, description: String)
}

pub fn faction_trait_decoder() -> Decoder(FactionTrait) {
  use symbol <- decode.field("symbol", faction_trait_symbol_decoder())
  use name <- decode.field("name", decode.string)
  use description <- decode.field("description", decode.string)
  decode.success(FactionTrait(symbol:, name:, description:))
}

pub fn faction_trait_to_json(faction_trait: FactionTrait) -> Json {
  let FactionTrait(symbol:, name:, description:) = faction_trait
  json.object([
    #("symbol", faction_trait_symbol_to_json(symbol)),
    #("name", json.string(name)),
    #("description", json.string(description)),
  ])
}

pub type FactionTraitSymbol {
  FactionTraitBureaucratic
  FactionTraitSecretive
  FactionTraitCapitalistic
  FactionTraitIndustrious
  FactionTraitPeaceful
  FactionTraitDistrustful
  FactionTraitWelcoming
  FactionTraitSmugglers
  FactionTraitScavengers
  FactionTraitRebellious
  FactionTraitExiles
  FactionTraitPirates
  FactionTraitRaiders
  FactionTraitClan
  FactionTraitGuild
  FactionTraitDominion
  FactionTraitFringe
  FactionTraitForsaken
  FactionTraitIsolated
  FactionTraitLocalized
  FactionTraitEstablished
  FactionTraitNotable
  FactionTraitDominant
  FactionTraitInescapable
  FactionTraitInnovative
  FactionTraitBold
  FactionTraitVisionary
  FactionTraitCurious
  FactionTraitDaring
  FactionTraitExploratory
  FactionTraitResourceful
  FactionTraitFlexible
  FactionTraitCooperative
  FactionTraitUnited
  FactionTraitStrategic
  FactionTraitIntelligent
  FactionTraitResearchFocused
  FactionTraitCollaborative
  FactionTraitProgressive
  FactionTraitMilitaristic
  FactionTraitTechnologicallyAdvanced
  FactionTraitAggressive
  FactionTraitImperialistic
  FactionTraitTreasureHunters
  FactionTraitDexterous
  FactionTraitUnpredictable
  FactionTraitBrutal
  FactionTraitFleeting
  FactionTraitAdaptable
  FactionTraitSelfSufficient
  FactionTraitDefensive
  FactionTraitProud
  FactionTraitDiverse
  FactionTraitIndependent
  FactionTraitSelfInterested
  FactionTraitFragmented
  FactionTraitCommercial
  FactionTraitFreeMarkets
  FactionTraitEntrepreneurial
}

pub fn parse_faction_trait_symbol(
  value: String,
) -> Result(FactionTraitSymbol, Nil) {
  case value {
    "BUREAUCRATIC" -> Ok(FactionTraitBureaucratic)
    "SECRETIVE" -> Ok(FactionTraitSecretive)
    "CAPITALISTIC" -> Ok(FactionTraitCapitalistic)
    "INDUSTRIOUS" -> Ok(FactionTraitIndustrious)
    "PEACEFUL" -> Ok(FactionTraitPeaceful)
    "DISTRUSTFUL" -> Ok(FactionTraitDistrustful)
    "WELCOMING" -> Ok(FactionTraitWelcoming)
    "SMUGGLERS" -> Ok(FactionTraitSmugglers)
    "SCAVENGERS" -> Ok(FactionTraitScavengers)
    "REBELLIOUS" -> Ok(FactionTraitRebellious)
    "EXILES" -> Ok(FactionTraitExiles)
    "PIRATES" -> Ok(FactionTraitPirates)
    "RAIDERS" -> Ok(FactionTraitRaiders)
    "CLAN" -> Ok(FactionTraitClan)
    "GUILD" -> Ok(FactionTraitGuild)
    "DOMINION" -> Ok(FactionTraitDominion)
    "FRINGE" -> Ok(FactionTraitFringe)
    "FORSAKEN" -> Ok(FactionTraitForsaken)
    "ISOLATED" -> Ok(FactionTraitIsolated)
    "LOCALIZED" -> Ok(FactionTraitLocalized)
    "ESTABLISHED" -> Ok(FactionTraitEstablished)
    "NOTABLE" -> Ok(FactionTraitNotable)
    "DOMINANT" -> Ok(FactionTraitDominant)
    "INESCAPABLE" -> Ok(FactionTraitInescapable)
    "INNOVATIVE" -> Ok(FactionTraitInnovative)
    "BOLD" -> Ok(FactionTraitBold)
    "VISIONARY" -> Ok(FactionTraitVisionary)
    "CURIOUS" -> Ok(FactionTraitCurious)
    "DARING" -> Ok(FactionTraitDaring)
    "EXPLORATORY" -> Ok(FactionTraitExploratory)
    "RESOURCEFUL" -> Ok(FactionTraitResourceful)
    "FLEXIBLE" -> Ok(FactionTraitFlexible)
    "COOPERATIVE" -> Ok(FactionTraitCooperative)
    "UNITED" -> Ok(FactionTraitUnited)
    "STRATEGIC" -> Ok(FactionTraitStrategic)
    "INTELLIGENT" -> Ok(FactionTraitIntelligent)
    "RESEARCH_FOCUSED" -> Ok(FactionTraitResearchFocused)
    "COLLABORATIVE" -> Ok(FactionTraitCollaborative)
    "PROGRESSIVE" -> Ok(FactionTraitProgressive)
    "MILITARISTIC" -> Ok(FactionTraitMilitaristic)
    "TECHNOLOGICALLY_ADVANCED" -> Ok(FactionTraitTechnologicallyAdvanced)
    "AGGRESSIVE" -> Ok(FactionTraitAggressive)
    "IMPERIALISTIC" -> Ok(FactionTraitImperialistic)
    "TREASURE_HUNTERS" -> Ok(FactionTraitTreasureHunters)
    "DEXTEROUS" -> Ok(FactionTraitDexterous)
    "UNPREDICTABLE" -> Ok(FactionTraitUnpredictable)
    "BRUTAL" -> Ok(FactionTraitBrutal)
    "FLEETING" -> Ok(FactionTraitFleeting)
    "ADAPTABLE" -> Ok(FactionTraitAdaptable)
    "SELF_SUFFICIENT" -> Ok(FactionTraitSelfSufficient)
    "DEFENSIVE" -> Ok(FactionTraitDefensive)
    "PROUD" -> Ok(FactionTraitProud)
    "DIVERSE" -> Ok(FactionTraitDiverse)
    "INDEPENDENT" -> Ok(FactionTraitIndependent)
    "SELF_INTERESTED" -> Ok(FactionTraitSelfInterested)
    "FRAGMENTED" -> Ok(FactionTraitFragmented)
    "COMMERCIAL" -> Ok(FactionTraitCommercial)
    "FREE_MARKETS" -> Ok(FactionTraitFreeMarkets)
    "ENTREPRENEURIAL" -> Ok(FactionTraitEntrepreneurial)
    _ -> Error(Nil)
  }
}

pub fn faction_trait_symbol_decoder() -> Decoder(FactionTraitSymbol) {
  use value <- decode.then(decode.string)
  case parse_faction_trait_symbol(value) {
    Ok(faction_trait_symbol) -> decode.success(faction_trait_symbol)
    Error(Nil) -> decode.failure(FactionTraitBureaucratic, "FactionTraitSymbol")
  }
}

pub fn faction_trait_symbol_to_string(
  faction_trait_symbol: FactionTraitSymbol,
) -> String {
  case faction_trait_symbol {
    FactionTraitBureaucratic -> "BUREAUCRATIC"
    FactionTraitSecretive -> "SECRETIVE"
    FactionTraitCapitalistic -> "CAPITALISTIC"
    FactionTraitIndustrious -> "INDUSTRIOUS"
    FactionTraitPeaceful -> "PEACEFUL"
    FactionTraitDistrustful -> "DISTRUSTFUL"
    FactionTraitWelcoming -> "WELCOMING"
    FactionTraitSmugglers -> "SMUGGLERS"
    FactionTraitScavengers -> "SCAVENGERS"
    FactionTraitRebellious -> "REBELLIOUS"
    FactionTraitExiles -> "EXILES"
    FactionTraitPirates -> "PIRATES"
    FactionTraitRaiders -> "RAIDERS"
    FactionTraitClan -> "CLAN"
    FactionTraitGuild -> "GUILD"
    FactionTraitDominion -> "DOMINION"
    FactionTraitFringe -> "FRINGE"
    FactionTraitForsaken -> "FORSAKEN"
    FactionTraitIsolated -> "ISOLATED"
    FactionTraitLocalized -> "LOCALIZED"
    FactionTraitEstablished -> "ESTABLISHED"
    FactionTraitNotable -> "NOTABLE"
    FactionTraitDominant -> "DOMINANT"
    FactionTraitInescapable -> "INESCAPABLE"
    FactionTraitInnovative -> "INNOVATIVE"
    FactionTraitBold -> "BOLD"
    FactionTraitVisionary -> "VISIONARY"
    FactionTraitCurious -> "CURIOUS"
    FactionTraitDaring -> "DARING"
    FactionTraitExploratory -> "EXPLORATORY"
    FactionTraitResourceful -> "RESOURCEFUL"
    FactionTraitFlexible -> "FLEXIBLE"
    FactionTraitCooperative -> "COOPERATIVE"
    FactionTraitUnited -> "UNITED"
    FactionTraitStrategic -> "STRATEGIC"
    FactionTraitIntelligent -> "INTELLIGENT"
    FactionTraitResearchFocused -> "RESEARCH_FOCUSED"
    FactionTraitCollaborative -> "COLLABORATIVE"
    FactionTraitProgressive -> "PROGRESSIVE"
    FactionTraitMilitaristic -> "MILITARISTIC"
    FactionTraitTechnologicallyAdvanced -> "TECHNOLOGICALLY_ADVANCED"
    FactionTraitAggressive -> "AGGRESSIVE"
    FactionTraitImperialistic -> "IMPERIALISTIC"
    FactionTraitTreasureHunters -> "TREASURE_HUNTERS"
    FactionTraitDexterous -> "DEXTEROUS"
    FactionTraitUnpredictable -> "UNPREDICTABLE"
    FactionTraitBrutal -> "BRUTAL"
    FactionTraitFleeting -> "FLEETING"
    FactionTraitAdaptable -> "ADAPTABLE"
    FactionTraitSelfSufficient -> "SELF_SUFFICIENT"
    FactionTraitDefensive -> "DEFENSIVE"
    FactionTraitProud -> "PROUD"
    FactionTraitDiverse -> "DIVERSE"
    FactionTraitIndependent -> "INDEPENDENT"
    FactionTraitSelfInterested -> "SELF_INTERESTED"
    FactionTraitFragmented -> "FRAGMENTED"
    FactionTraitCommercial -> "COMMERCIAL"
    FactionTraitFreeMarkets -> "FREE_MARKETS"
    FactionTraitEntrepreneurial -> "ENTREPRENEURIAL"
  }
}

pub fn faction_trait_symbol_to_json(
  faction_trait_symbol: FactionTraitSymbol,
) -> Json {
  json.string(faction_trait_symbol_to_string(faction_trait_symbol))
}

pub type Market {
  Market(
    symbol: MarketSymbol,
    exports: List(TradeGood),
    imports: List(TradeGood),
    exchange: List(TradeGood),
    transactions: Option(List(MarketTransaction)),
    trade_goods: Option(List(MarketTradeGood)),
  )
}

pub fn market_decoder() -> Decoder(Market) {
  use symbol <- decode.field("symbol", market_symbol_decoder())
  use exports <- decode.field("exports", decode.list(trade_good_decoder()))
  use imports <- decode.field("imports", decode.list(trade_good_decoder()))
  use exchange <- decode.field("exchange", decode.list(trade_good_decoder()))
  use transactions <- decode.optional_field(
    "transactions",
    option.None,
    decode.optional(decode.list(market_transaction_decoder())),
  )
  use trade_goods <- decode.optional_field(
    "tradeGoods",
    option.None,
    decode.optional(decode.list(market_trade_good_decoder())),
  )
  decode.success(Market(
    symbol:,
    exports:,
    imports:,
    exchange:,
    transactions:,
    trade_goods:,
  ))
}

pub fn market_to_json(market: Market) -> Json {
  let Market(
    symbol:,
    exports:,
    imports:,
    exchange:,
    transactions:,
    trade_goods:,
  ) = market
  json.object([
    #("symbol", market_symbol_to_json(symbol)),
    #("exports", json.array(exports, trade_good_to_json)),
    #("imports", json.array(imports, trade_good_to_json)),
    #("exchange", json.array(exchange, trade_good_to_json)),
    #(
      "transactions",
      json.nullable(transactions, json.array(_, market_transaction_to_json)),
    ),
    #(
      "tradeGoods",
      json.nullable(trade_goods, json.array(_, market_trade_good_to_json)),
    ),
  ])
}

pub opaque type MarketSymbol {
  MarketSymbol(symbol: String)
}

pub fn parse_market_symbol(value: String) -> Result(MarketSymbol, Nil) {
  parse_identifier(MarketSymbol, value)
}

pub fn market_symbol_decoder() -> Decoder(MarketSymbol) {
  identifier_decoder(MarketSymbol, "MarketSymbol")
}

pub fn market_symbol_to_string(market_symbol: MarketSymbol) -> String {
  market_symbol.symbol
}

pub fn market_symbol_to_json(market_symbol: MarketSymbol) -> Json {
  json.string(market_symbol_to_string(market_symbol))
}

pub type MarketTransaction {
  MarketTransaction(
    waypoint_symbol: WaypointSymbol,
    ship_symbol: ShipSymbol,
    trade_symbol: TradeSymbol,
    type_: TransactionType,
    units: Int,
    price_per_unit: Int,
    total_price: Int,
    timestamp: Timestamp,
  )
}

pub fn market_transaction_decoder() -> Decoder(MarketTransaction) {
  use waypoint_symbol <- decode.field(
    "waypointSymbol",
    waypoint_symbol_decoder(),
  )
  use ship_symbol <- decode.field("shipSymbol", ship_symbol_decoder())
  use trade_symbol <- decode.field("tradeSymbol", trade_symbol_decoder())
  use type_ <- decode.field("type", market_transaction_type_decoder())
  use units <- decode.field("units", decode.int)
  use price_per_unit <- decode.field("pricePerUnit", decode.int)
  use total_price <- decode.field("totalPrice", decode.int)
  use timestamp <- decode.field("timestamp", timestamp_decoder())
  decode.success(MarketTransaction(
    waypoint_symbol:,
    ship_symbol:,
    trade_symbol:,
    type_:,
    units:,
    price_per_unit:,
    total_price:,
    timestamp:,
  ))
}

pub fn market_transaction_to_json(market_transaction: MarketTransaction) -> Json {
  let MarketTransaction(
    waypoint_symbol:,
    ship_symbol:,
    trade_symbol:,
    type_:,
    units:,
    price_per_unit:,
    total_price:,
    timestamp:,
  ) = market_transaction
  json.object([
    #("waypointSymbol", waypoint_symbol_to_json(waypoint_symbol)),
    #("shipSymbol", ship_symbol_to_json(ship_symbol)),
    #("tradeSymbol", trade_symbol_to_json(trade_symbol)),
    #("type", market_transaction_type_to_json(type_)),
    #("units", json.int(units)),
    #("pricePerUnit", json.int(price_per_unit)),
    #("totalPrice", json.int(total_price)),
    #("timestamp", timestamp_to_json(timestamp)),
  ])
}

pub type TransactionType {
  TransactionTypePurchase
  TransactionTypeSell
}

pub fn parse_market_transaction_type(
  value: String,
) -> Result(TransactionType, Nil) {
  case value {
    "PURCHASE" -> Ok(TransactionTypePurchase)
    "SELL" -> Ok(TransactionTypeSell)
    _ -> Error(Nil)
  }
}

pub fn market_transaction_type_decoder() -> Decoder(TransactionType) {
  use value <- decode.then(decode.string)
  case parse_market_transaction_type(value) {
    Ok(transaction_type) -> decode.success(transaction_type)
    Error(Nil) -> decode.failure(TransactionTypePurchase, "TransactionType")
  }
}

pub fn market_transaction_type_to_string(
  transaction_type: TransactionType,
) -> String {
  case transaction_type {
    TransactionTypePurchase -> "PURCHASE"
    TransactionTypeSell -> "SELL"
  }
}

pub fn market_transaction_type_to_json(
  transaction_type: TransactionType,
) -> Json {
  json.string(market_transaction_type_to_string(transaction_type))
}

pub type MarketTradeGood {
  MarketTradeGood(
    symbol: TradeSymbol,
    type_: TradeGoodType,
    trade_volume: Int,
    supply: SupplyLevel,
    activity: Option(ActivityLevel),
    purchase_price: Int,
    sell_price: Int,
  )
}

pub fn market_trade_good_decoder() -> Decoder(MarketTradeGood) {
  use symbol <- decode.field("symbol", trade_symbol_decoder())
  use type_ <- decode.field("type", trade_good_type_decoder())
  use trade_volume <- decode.field("tradeVolume", decode.int)
  use supply <- decode.field("supply", supply_level_decoder())
  use activity <- decode.optional_field(
    "activity",
    option.None,
    decode.optional(activity_level_decoder()),
  )
  use purchase_price <- decode.field("purchasePrice", decode.int)
  use sell_price <- decode.field("sellPrice", decode.int)
  decode.success(MarketTradeGood(
    symbol:,
    type_:,
    trade_volume:,
    supply:,
    activity:,
    purchase_price:,
    sell_price:,
  ))
}

pub fn market_trade_good_to_json(market_trade_good: MarketTradeGood) -> Json {
  let MarketTradeGood(
    symbol:,
    type_:,
    trade_volume:,
    supply:,
    activity:,
    purchase_price:,
    sell_price:,
  ) = market_trade_good
  json.object([
    #("symbol", trade_symbol_to_json(symbol)),
    #("type", trade_good_type_to_json(type_)),
    #("tradeVolume", json.int(trade_volume)),
    #("supply", supply_level_to_json(supply)),
    #("activity", json.nullable(activity, activity_level_to_json)),
    #("purchasePrice", json.int(purchase_price)),
    #("sellPrice", json.int(sell_price)),
  ])
}

pub type TradeGoodType {
  TradeGoodImport
  TradeGoodExport
  TradeGoodExchange
}

pub fn parse_trade_good_type(value: String) -> Result(TradeGoodType, Nil) {
  case value {
    "IMPORT" -> Ok(TradeGoodImport)
    "EXPORT" -> Ok(TradeGoodExport)
    "EXCHANGE" -> Ok(TradeGoodExchange)
    _ -> Error(Nil)
  }
}

pub fn trade_good_type_decoder() -> Decoder(TradeGoodType) {
  use value <- decode.then(decode.string)
  case parse_trade_good_type(value) {
    Ok(trade_good_type) -> decode.success(trade_good_type)
    Error(Nil) -> decode.failure(TradeGoodImport, "TradeGoodType")
  }
}

pub fn trade_good_type_to_string(trade_good_type: TradeGoodType) -> String {
  case trade_good_type {
    TradeGoodImport -> "IMPORT"
    TradeGoodExport -> "EXPORT"
    TradeGoodExchange -> "EXCHANGE"
  }
}

pub fn trade_good_type_to_json(trade_good_type: TradeGoodType) -> Json {
  json.string(trade_good_type_to_string(trade_good_type))
}

pub type TradeGood {
  TradeGood(symbol: TradeSymbol, name: String, description: String)
}

pub fn trade_good_decoder() -> Decoder(TradeGood) {
  use symbol <- decode.field("symbol", trade_symbol_decoder())
  use name <- decode.field("name", decode.string)
  use description <- decode.field("description", decode.string)
  decode.success(TradeGood(symbol:, name:, description:))
}

pub fn trade_good_to_json(trade_good: TradeGood) -> Json {
  let TradeGood(symbol:, name:, description:) = trade_good
  json.object([
    #("symbol", trade_symbol_to_json(symbol)),
    #("name", json.string(name)),
    #("description", json.string(description)),
  ])
}

pub type TradeSymbol {
  TradePreciousStones
  TradeQuartzSand
  TradeSiliconCrystals
  TradeAmmoniaIce
  TradeLiquidHydrogen
  TradeLiquidNitrogen
  TradeIceWater
  TradeExoticMatter
  TradeAdvancedCircuitry
  TradeGravitonEmitters
  TradeIron
  TradeIronOre
  TradeCopper
  TradeCopperOre
  TradeAluminum
  TradeAluminumOre
  TradeSilver
  TradeSilverOre
  TradeGold
  TradeGoldOre
  TradePlatinum
  TradePlatinumOre
  TradeDiamonds
  TradeUranite
  TradeUraniteOre
  TradeMeritium
  TradeMeritiumOre
  TradeHydrocarbon
  TradeAntimatter
  TradeFabMats
  TradeFertilizers
  TradeFabrics
  TradeFood
  TradeJewelry
  TradeMachinery
  TradeFirearms
  TradeAssaultRifles
  TradeMilitaryEquipment
  TradeExplosives
  TradeLabInstruments
  TradeAmmunition
  TradeElectronics
  TradeShipPlating
  TradeShipParts
  TradeEquipment
  TradeFuel
  TradeMedicine
  TradeDrugs
  TradeClothing
  TradeMicroprocessors
  TradePlastics
  TradePolynucleotides
  TradeBiocomposites
  TradeQuantumStabilizers
  TradeNanobots
  TradeAiMainframes
  TradeQuantumDrives
  TradeRoboticDrones
  TradeCyberImplants
  TradeGeneTherapeutics
  TradeNeuralChips
  TradeMoodRegulators
  TradeViralAgents
  TradeMicroFusionGenerators
  TradeSupergrains
  TradeLaserRifles
  TradeHolographics
  TradeShipSalvage
  TradeRelicTech
  TradeNovelLifeforms
  TradeBotanicalSpecimens
  TradeCulturalArtifacts
  TradeFrameProbe
  TradeFrameDrone
  TradeFrameInterceptor
  TradeFrameRacer
  TradeFrameFighter
  TradeFrameFrigate
  TradeFrameShuttle
  TradeFrameExplorer
  TradeFrameMiner
  TradeFrameLightFreighter
  TradeFrameHeavyFreighter
  TradeFrameTransport
  TradeFrameDestroyer
  TradeFrameCruiser
  TradeFrameCarrier
  TradeFrameBulkFreighter
  TradeReactorSolarI
  TradeReactorFusionI
  TradeReactorFissionI
  TradeReactorChemicalI
  TradeReactorAntimatterI
  TradeEngineImpulseDriveI
  TradeEngineIonDriveI
  TradeEngineIonDriveII
  TradeEngineHyperDriveI
  TradeModuleMineralProcessorI
  TradeModuleGasProcessorI
  TradeModuleCargoHoldI
  TradeModuleCargoHoldII
  TradeModuleCargoHoldIII
  TradeModuleCrewQuartersI
  TradeModuleEnvoyQuartersI
  TradeModulePassengerCabinI
  TradeModuleMicroRefineryI
  TradeModuleScienceLabI
  TradeModuleJumpDriveI
  TradeModuleJumpDriveII
  TradeModuleJumpDriveIII
  TradeModuleWarpDriveI
  TradeModuleWarpDriveII
  TradeModuleWarpDriveIII
  TradeModuleShieldGeneratorI
  TradeModuleShieldGeneratorII
  TradeModuleOreRefineryI
  TradeModuleFuelRefineryI
  TradeMountGasSiphonI
  TradeMountGasSiphonII
  TradeMountGasSiphonIII
  TradeMountSurveyorI
  TradeMountSurveyorII
  TradeMountSurveyorIII
  TradeMountSensorArrayI
  TradeMountSensorArrayII
  TradeMountSensorArrayIII
  TradeMountMiningLaserI
  TradeMountMiningLaserII
  TradeMountMiningLaserIII
  TradeMountLaserCannonI
  TradeMountMissileLauncherI
  TradeMountTurretI
  TradeShipProbe
  TradeShipMiningDrone
  TradeShipSiphonDrone
  TradeShipInterceptor
  TradeShipLightHauler
  TradeShipCommandFrigate
  TradeShipExplorer
  TradeShipHeavyFreighter
  TradeShipLightShuttle
  TradeShipOreHound
  TradeShipRefiningFreighter
  TradeShipSurveyor
  TradeShipBulkFreighter
}

pub fn parse_trade_symbol(value: String) -> Result(TradeSymbol, Nil) {
  case value {
    "PRECIOUS_STONES" -> Ok(TradePreciousStones)
    "QUARTZ_SAND" -> Ok(TradeQuartzSand)
    "SILICON_CRYSTALS" -> Ok(TradeSiliconCrystals)
    "AMMONIA_ICE" -> Ok(TradeAmmoniaIce)
    "LIQUID_HYDROGEN" -> Ok(TradeLiquidHydrogen)
    "LIQUID_NITROGEN" -> Ok(TradeLiquidNitrogen)
    "ICE_WATER" -> Ok(TradeIceWater)
    "EXOTIC_MATTER" -> Ok(TradeExoticMatter)
    "ADVANCED_CIRCUITRY" -> Ok(TradeAdvancedCircuitry)
    "GRAVITON_EMITTERS" -> Ok(TradeGravitonEmitters)
    "IRON" -> Ok(TradeIron)
    "IRON_ORE" -> Ok(TradeIronOre)
    "COPPER" -> Ok(TradeCopper)
    "COPPER_ORE" -> Ok(TradeCopperOre)
    "ALUMINUM" -> Ok(TradeAluminum)
    "ALUMINUM_ORE" -> Ok(TradeAluminumOre)
    "SILVER" -> Ok(TradeSilver)
    "SILVER_ORE" -> Ok(TradeSilverOre)
    "GOLD" -> Ok(TradeGold)
    "GOLD_ORE" -> Ok(TradeGoldOre)
    "PLATINUM" -> Ok(TradePlatinum)
    "PLATINUM_ORE" -> Ok(TradePlatinumOre)
    "DIAMONDS" -> Ok(TradeDiamonds)
    "URANITE" -> Ok(TradeUranite)
    "URANITE_ORE" -> Ok(TradeUraniteOre)
    "MERITIUM" -> Ok(TradeMeritium)
    "MERITIUM_ORE" -> Ok(TradeMeritiumOre)
    "HYDROCARBON" -> Ok(TradeHydrocarbon)
    "ANTIMATTER" -> Ok(TradeAntimatter)
    "FAB_MATS" -> Ok(TradeFabMats)
    "FERTILIZERS" -> Ok(TradeFertilizers)
    "FABRICS" -> Ok(TradeFabrics)
    "FOOD" -> Ok(TradeFood)
    "JEWELRY" -> Ok(TradeJewelry)
    "MACHINERY" -> Ok(TradeMachinery)
    "FIREARMS" -> Ok(TradeFirearms)
    "ASSAULT_RIFLES" -> Ok(TradeAssaultRifles)
    "MILITARY_EQUIPMENT" -> Ok(TradeMilitaryEquipment)
    "EXPLOSIVES" -> Ok(TradeExplosives)
    "LAB_INSTRUMENTS" -> Ok(TradeLabInstruments)
    "AMMUNITION" -> Ok(TradeAmmunition)
    "ELECTRONICS" -> Ok(TradeElectronics)
    "SHIP_PLATING" -> Ok(TradeShipPlating)
    "SHIP_PARTS" -> Ok(TradeShipParts)
    "EQUIPMENT" -> Ok(TradeEquipment)
    "FUEL" -> Ok(TradeFuel)
    "MEDICINE" -> Ok(TradeMedicine)
    "DRUGS" -> Ok(TradeDrugs)
    "CLOTHING" -> Ok(TradeClothing)
    "MICROPROCESSORS" -> Ok(TradeMicroprocessors)
    "PLASTICS" -> Ok(TradePlastics)
    "POLYNUCLEOTIDES" -> Ok(TradePolynucleotides)
    "BIOCOMPOSITES" -> Ok(TradeBiocomposites)
    "QUANTUM_STABILIZERS" -> Ok(TradeQuantumStabilizers)
    "NANOBOTS" -> Ok(TradeNanobots)
    "AI_MAINFRAMES" -> Ok(TradeAiMainframes)
    "QUANTUM_DRIVES" -> Ok(TradeQuantumDrives)
    "ROBOTIC_DRONES" -> Ok(TradeRoboticDrones)
    "CYBER_IMPLANTS" -> Ok(TradeCyberImplants)
    "GENE_THERAPEUTICS" -> Ok(TradeGeneTherapeutics)
    "NEURAL_CHIPS" -> Ok(TradeNeuralChips)
    "MOOD_REGULATORS" -> Ok(TradeMoodRegulators)
    "VIRAL_AGENTS" -> Ok(TradeViralAgents)
    "MICRO_FUSION_GENERATORS" -> Ok(TradeMicroFusionGenerators)
    "SUPERGRAINS" -> Ok(TradeSupergrains)
    "LASER_RIFLES" -> Ok(TradeLaserRifles)
    "HOLOGRAPHICS" -> Ok(TradeHolographics)
    "SHIP_SALVAGE" -> Ok(TradeShipSalvage)
    "RELIC_TECH" -> Ok(TradeRelicTech)
    "NOVEL_LIFEFORMS" -> Ok(TradeNovelLifeforms)
    "BOTANICAL_SPECIMENS" -> Ok(TradeBotanicalSpecimens)
    "CULTURAL_ARTIFACTS" -> Ok(TradeCulturalArtifacts)
    "FRAME_PROBE" -> Ok(TradeFrameProbe)
    "FRAME_DRONE" -> Ok(TradeFrameDrone)
    "FRAME_INTERCEPTOR" -> Ok(TradeFrameInterceptor)
    "FRAME_RACER" -> Ok(TradeFrameRacer)
    "FRAME_FIGHTER" -> Ok(TradeFrameFighter)
    "FRAME_FRIGATE" -> Ok(TradeFrameFrigate)
    "FRAME_SHUTTLE" -> Ok(TradeFrameShuttle)
    "FRAME_EXPLORER" -> Ok(TradeFrameExplorer)
    "FRAME_MINER" -> Ok(TradeFrameMiner)
    "FRAME_LIGHT_FREIGHTER" -> Ok(TradeFrameLightFreighter)
    "FRAME_HEAVY_FREIGHTER" -> Ok(TradeFrameHeavyFreighter)
    "FRAME_TRANSPORT" -> Ok(TradeFrameTransport)
    "FRAME_DESTROYER" -> Ok(TradeFrameDestroyer)
    "FRAME_CRUISER" -> Ok(TradeFrameCruiser)
    "FRAME_CARRIER" -> Ok(TradeFrameCarrier)
    "FRAME_BULK_FREIGHTER" -> Ok(TradeFrameBulkFreighter)
    "REACTOR_SOLAR_I" -> Ok(TradeReactorSolarI)
    "REACTOR_FUSION_I" -> Ok(TradeReactorFusionI)
    "REACTOR_FISSION_I" -> Ok(TradeReactorFissionI)
    "REACTOR_CHEMICAL_I" -> Ok(TradeReactorChemicalI)
    "REACTOR_ANTIMATTER_I" -> Ok(TradeReactorAntimatterI)
    "ENGINE_IMPULSE_DRIVE_I" -> Ok(TradeEngineImpulseDriveI)
    "ENGINE_ION_DRIVE_I" -> Ok(TradeEngineIonDriveI)
    "ENGINE_ION_DRIVE_II" -> Ok(TradeEngineIonDriveII)
    "ENGINE_HYPER_DRIVE_I" -> Ok(TradeEngineHyperDriveI)
    "MODULE_MINERAL_PROCESSOR_I" -> Ok(TradeModuleMineralProcessorI)
    "MODULE_GAS_PROCESSOR_I" -> Ok(TradeModuleGasProcessorI)
    "MODULE_CARGO_HOLD_I" -> Ok(TradeModuleCargoHoldI)
    "MODULE_CARGO_HOLD_II" -> Ok(TradeModuleCargoHoldII)
    "MODULE_CARGO_HOLD_III" -> Ok(TradeModuleCargoHoldIII)
    "MODULE_CREW_QUARTERS_I" -> Ok(TradeModuleCrewQuartersI)
    "MODULE_ENVOY_QUARTERS_I" -> Ok(TradeModuleEnvoyQuartersI)
    "MODULE_PASSENGER_CABIN_I" -> Ok(TradeModulePassengerCabinI)
    "MODULE_MICRO_REFINERY_I" -> Ok(TradeModuleMicroRefineryI)
    "MODULE_SCIENCE_LAB_I" -> Ok(TradeModuleScienceLabI)
    "MODULE_JUMP_DRIVE_I" -> Ok(TradeModuleJumpDriveI)
    "MODULE_JUMP_DRIVE_II" -> Ok(TradeModuleJumpDriveII)
    "MODULE_JUMP_DRIVE_III" -> Ok(TradeModuleJumpDriveIII)
    "MODULE_WARP_DRIVE_I" -> Ok(TradeModuleWarpDriveI)
    "MODULE_WARP_DRIVE_II" -> Ok(TradeModuleWarpDriveII)
    "MODULE_WARP_DRIVE_III" -> Ok(TradeModuleWarpDriveIII)
    "MODULE_SHIELD_GENERATOR_I" -> Ok(TradeModuleShieldGeneratorI)
    "MODULE_SHIELD_GENERATOR_II" -> Ok(TradeModuleShieldGeneratorII)
    "MODULE_ORE_REFINERY_I" -> Ok(TradeModuleOreRefineryI)
    "MODULE_FUEL_REFINERY_I" -> Ok(TradeModuleFuelRefineryI)
    "MOUNT_GAS_SIPHON_I" -> Ok(TradeMountGasSiphonI)
    "MOUNT_GAS_SIPHON_II" -> Ok(TradeMountGasSiphonII)
    "MOUNT_GAS_SIPHON_III" -> Ok(TradeMountGasSiphonIII)
    "MOUNT_SURVEYOR_I" -> Ok(TradeMountSurveyorI)
    "MOUNT_SURVEYOR_II" -> Ok(TradeMountSurveyorII)
    "MOUNT_SURVEYOR_III" -> Ok(TradeMountSurveyorIII)
    "MOUNT_SENSOR_ARRAY_I" -> Ok(TradeMountSensorArrayI)
    "MOUNT_SENSOR_ARRAY_II" -> Ok(TradeMountSensorArrayII)
    "MOUNT_SENSOR_ARRAY_III" -> Ok(TradeMountSensorArrayIII)
    "MOUNT_MINING_LASER_I" -> Ok(TradeMountMiningLaserI)
    "MOUNT_MINING_LASER_II" -> Ok(TradeMountMiningLaserII)
    "MOUNT_MINING_LASER_III" -> Ok(TradeMountMiningLaserIII)
    "MOUNT_LASER_CANNON_I" -> Ok(TradeMountLaserCannonI)
    "MOUNT_MISSILE_LAUNCHER_I" -> Ok(TradeMountMissileLauncherI)
    "MOUNT_TURRET_I" -> Ok(TradeMountTurretI)
    "SHIP_PROBE" -> Ok(TradeShipProbe)
    "SHIP_MINING_DRONE" -> Ok(TradeShipMiningDrone)
    "SHIP_SIPHON_DRONE" -> Ok(TradeShipSiphonDrone)
    "SHIP_INTERCEPTOR" -> Ok(TradeShipInterceptor)
    "SHIP_LIGHT_HAULER" -> Ok(TradeShipLightHauler)
    "SHIP_COMMAND_FRIGATE" -> Ok(TradeShipCommandFrigate)
    "SHIP_EXPLORER" -> Ok(TradeShipExplorer)
    "SHIP_HEAVY_FREIGHTER" -> Ok(TradeShipHeavyFreighter)
    "SHIP_LIGHT_SHUTTLE" -> Ok(TradeShipLightShuttle)
    "SHIP_ORE_HOUND" -> Ok(TradeShipOreHound)
    "SHIP_REFINING_FREIGHTER" -> Ok(TradeShipRefiningFreighter)
    "SHIP_SURVEYOR" -> Ok(TradeShipSurveyor)
    "SHIP_BULK_FREIGHTER" -> Ok(TradeShipBulkFreighter)
    _ -> Error(Nil)
  }
}

pub fn trade_symbol_decoder() -> Decoder(TradeSymbol) {
  use value <- decode.then(decode.string)
  case parse_trade_symbol(value) {
    Ok(trade_symbol) -> decode.success(trade_symbol)
    Error(Nil) -> decode.failure(TradePreciousStones, "TradeSymbol")
  }
}

pub fn trade_symbol_to_string(trade_symbol: TradeSymbol) -> String {
  case trade_symbol {
    TradePreciousStones -> "PRECIOUS_STONES"
    TradeQuartzSand -> "QUARTZ_SAND"
    TradeSiliconCrystals -> "SILICON_CRYSTALS"
    TradeAmmoniaIce -> "AMMONIA_ICE"
    TradeLiquidHydrogen -> "LIQUID_HYDROGEN"
    TradeLiquidNitrogen -> "LIQUID_NITROGEN"
    TradeIceWater -> "ICE_WATER"
    TradeExoticMatter -> "EXOTIC_MATTER"
    TradeAdvancedCircuitry -> "ADVANCED_CIRCUITRY"
    TradeGravitonEmitters -> "GRAVITON_EMITTERS"
    TradeIron -> "IRON"
    TradeIronOre -> "IRON_ORE"
    TradeCopper -> "COPPER"
    TradeCopperOre -> "COPPER_ORE"
    TradeAluminum -> "ALUMINUM"
    TradeAluminumOre -> "ALUMINUM_ORE"
    TradeSilver -> "SILVER"
    TradeSilverOre -> "SILVER_ORE"
    TradeGold -> "GOLD"
    TradeGoldOre -> "GOLD_ORE"
    TradePlatinum -> "PLATINUM"
    TradePlatinumOre -> "PLATINUM_ORE"
    TradeDiamonds -> "DIAMONDS"
    TradeUranite -> "URANITE"
    TradeUraniteOre -> "URANITE_ORE"
    TradeMeritium -> "MERITIUM"
    TradeMeritiumOre -> "MERITIUM_ORE"
    TradeHydrocarbon -> "HYDROCARBON"
    TradeAntimatter -> "ANTIMATTER"
    TradeFabMats -> "FAB_MATS"
    TradeFertilizers -> "FERTILIZERS"
    TradeFabrics -> "FABRICS"
    TradeFood -> "FOOD"
    TradeJewelry -> "JEWELRY"
    TradeMachinery -> "MACHINERY"
    TradeFirearms -> "FIREARMS"
    TradeAssaultRifles -> "ASSAULT_RIFLES"
    TradeMilitaryEquipment -> "MILITARY_EQUIPMENT"
    TradeExplosives -> "EXPLOSIVES"
    TradeLabInstruments -> "LAB_INSTRUMENTS"
    TradeAmmunition -> "AMMUNITION"
    TradeElectronics -> "ELECTRONICS"
    TradeShipPlating -> "SHIP_PLATING"
    TradeShipParts -> "SHIP_PARTS"
    TradeEquipment -> "EQUIPMENT"
    TradeFuel -> "FUEL"
    TradeMedicine -> "MEDICINE"
    TradeDrugs -> "DRUGS"
    TradeClothing -> "CLOTHING"
    TradeMicroprocessors -> "MICROPROCESSORS"
    TradePlastics -> "PLASTICS"
    TradePolynucleotides -> "POLYNUCLEOTIDES"
    TradeBiocomposites -> "BIOCOMPOSITES"
    TradeQuantumStabilizers -> "QUANTUM_STABILIZERS"
    TradeNanobots -> "NANOBOTS"
    TradeAiMainframes -> "AI_MAINFRAMES"
    TradeQuantumDrives -> "QUANTUM_DRIVES"
    TradeRoboticDrones -> "ROBOTIC_DRONES"
    TradeCyberImplants -> "CYBER_IMPLANTS"
    TradeGeneTherapeutics -> "GENE_THERAPEUTICS"
    TradeNeuralChips -> "NEURAL_CHIPS"
    TradeMoodRegulators -> "MOOD_REGULATORS"
    TradeViralAgents -> "VIRAL_AGENTS"
    TradeMicroFusionGenerators -> "MICRO_FUSION_GENERATORS"
    TradeSupergrains -> "SUPERGRAINS"
    TradeLaserRifles -> "LASER_RIFLES"
    TradeHolographics -> "HOLOGRAPHICS"
    TradeShipSalvage -> "SHIP_SALVAGE"
    TradeRelicTech -> "RELIC_TECH"
    TradeNovelLifeforms -> "NOVEL_LIFEFORMS"
    TradeBotanicalSpecimens -> "BOTANICAL_SPECIMENS"
    TradeCulturalArtifacts -> "CULTURAL_ARTIFACTS"
    TradeFrameProbe -> "FRAME_PROBE"
    TradeFrameDrone -> "FRAME_DRONE"
    TradeFrameInterceptor -> "FRAME_INTERCEPTOR"
    TradeFrameRacer -> "FRAME_RACER"
    TradeFrameFighter -> "FRAME_FIGHTER"
    TradeFrameFrigate -> "FRAME_FRIGATE"
    TradeFrameShuttle -> "FRAME_SHUTTLE"
    TradeFrameExplorer -> "FRAME_EXPLORER"
    TradeFrameMiner -> "FRAME_MINER"
    TradeFrameLightFreighter -> "FRAME_LIGHT_FREIGHTER"
    TradeFrameHeavyFreighter -> "FRAME_HEAVY_FREIGHTER"
    TradeFrameTransport -> "FRAME_TRANSPORT"
    TradeFrameDestroyer -> "FRAME_DESTROYER"
    TradeFrameCruiser -> "FRAME_CRUISER"
    TradeFrameCarrier -> "FRAME_CARRIER"
    TradeFrameBulkFreighter -> "FRAME_BULK_FREIGHTER"
    TradeReactorSolarI -> "REACTOR_SOLAR_I"
    TradeReactorFusionI -> "REACTOR_FUSION_I"
    TradeReactorFissionI -> "REACTOR_FISSION_I"
    TradeReactorChemicalI -> "REACTOR_CHEMICAL_I"
    TradeReactorAntimatterI -> "REACTOR_ANTIMATTER_I"
    TradeEngineImpulseDriveI -> "ENGINE_IMPULSE_DRIVE_I"
    TradeEngineIonDriveI -> "ENGINE_ION_DRIVE_I"
    TradeEngineIonDriveII -> "ENGINE_ION_DRIVE_II"
    TradeEngineHyperDriveI -> "ENGINE_HYPER_DRIVE_I"
    TradeModuleMineralProcessorI -> "MODULE_MINERAL_PROCESSOR_I"
    TradeModuleGasProcessorI -> "MODULE_GAS_PROCESSOR_I"
    TradeModuleCargoHoldI -> "MODULE_CARGO_HOLD_I"
    TradeModuleCargoHoldII -> "MODULE_CARGO_HOLD_II"
    TradeModuleCargoHoldIII -> "MODULE_CARGO_HOLD_III"
    TradeModuleCrewQuartersI -> "MODULE_CREW_QUARTERS_I"
    TradeModuleEnvoyQuartersI -> "MODULE_ENVOY_QUARTERS_I"
    TradeModulePassengerCabinI -> "MODULE_PASSENGER_CABIN_I"
    TradeModuleMicroRefineryI -> "MODULE_MICRO_REFINERY_I"
    TradeModuleScienceLabI -> "MODULE_SCIENCE_LAB_I"
    TradeModuleJumpDriveI -> "MODULE_JUMP_DRIVE_I"
    TradeModuleJumpDriveII -> "MODULE_JUMP_DRIVE_II"
    TradeModuleJumpDriveIII -> "MODULE_JUMP_DRIVE_III"
    TradeModuleWarpDriveI -> "MODULE_WARP_DRIVE_I"
    TradeModuleWarpDriveII -> "MODULE_WARP_DRIVE_II"
    TradeModuleWarpDriveIII -> "MODULE_WARP_DRIVE_III"
    TradeModuleShieldGeneratorI -> "MODULE_SHIELD_GENERATOR_I"
    TradeModuleShieldGeneratorII -> "MODULE_SHIELD_GENERATOR_II"
    TradeModuleOreRefineryI -> "MODULE_ORE_REFINERY_I"
    TradeModuleFuelRefineryI -> "MODULE_FUEL_REFINERY_I"
    TradeMountGasSiphonI -> "MOUNT_GAS_SIPHON_I"
    TradeMountGasSiphonII -> "MOUNT_GAS_SIPHON_II"
    TradeMountGasSiphonIII -> "MOUNT_GAS_SIPHON_III"
    TradeMountSurveyorI -> "MOUNT_SURVEYOR_I"
    TradeMountSurveyorII -> "MOUNT_SURVEYOR_II"
    TradeMountSurveyorIII -> "MOUNT_SURVEYOR_III"
    TradeMountSensorArrayI -> "MOUNT_SENSOR_ARRAY_I"
    TradeMountSensorArrayII -> "MOUNT_SENSOR_ARRAY_II"
    TradeMountSensorArrayIII -> "MOUNT_SENSOR_ARRAY_III"
    TradeMountMiningLaserI -> "MOUNT_MINING_LASER_I"
    TradeMountMiningLaserII -> "MOUNT_MINING_LASER_II"
    TradeMountMiningLaserIII -> "MOUNT_MINING_LASER_III"
    TradeMountLaserCannonI -> "MOUNT_LASER_CANNON_I"
    TradeMountMissileLauncherI -> "MOUNT_MISSILE_LAUNCHER_I"
    TradeMountTurretI -> "MOUNT_TURRET_I"
    TradeShipProbe -> "SHIP_PROBE"
    TradeShipMiningDrone -> "SHIP_MINING_DRONE"
    TradeShipSiphonDrone -> "SHIP_SIPHON_DRONE"
    TradeShipInterceptor -> "SHIP_INTERCEPTOR"
    TradeShipLightHauler -> "SHIP_LIGHT_HAULER"
    TradeShipCommandFrigate -> "SHIP_COMMAND_FRIGATE"
    TradeShipExplorer -> "SHIP_EXPLORER"
    TradeShipHeavyFreighter -> "SHIP_HEAVY_FREIGHTER"
    TradeShipLightShuttle -> "SHIP_LIGHT_SHUTTLE"
    TradeShipOreHound -> "SHIP_ORE_HOUND"
    TradeShipRefiningFreighter -> "SHIP_REFINING_FREIGHTER"
    TradeShipSurveyor -> "SHIP_SURVEYOR"
    TradeShipBulkFreighter -> "SHIP_BULK_FREIGHTER"
  }
}

pub fn trade_symbol_to_json(trade_symbol: TradeSymbol) -> Json {
  json.string(trade_symbol_to_string(trade_symbol))
}

pub type SupplyLevel {
  SupplyLevelScarce
  SupplyLevelLimited
  SupplyLevelModerate
  SupplyLevelHigh
  SupplyLevelAbundant
}

pub fn parse_supply_level(value: String) -> Result(SupplyLevel, Nil) {
  case value {
    "SCARCE" -> Ok(SupplyLevelScarce)
    "LIMITED" -> Ok(SupplyLevelLimited)
    "MODERATE" -> Ok(SupplyLevelModerate)
    "HIGH" -> Ok(SupplyLevelHigh)
    "ABUNDANT" -> Ok(SupplyLevelAbundant)
    _ -> Error(Nil)
  }
}

pub fn supply_level_decoder() -> Decoder(SupplyLevel) {
  use value <- decode.then(decode.string)
  case parse_supply_level(value) {
    Ok(supply_level) -> decode.success(supply_level)
    Error(Nil) -> decode.failure(SupplyLevelScarce, "SupplyLevel")
  }
}

pub fn supply_level_to_string(supply_level: SupplyLevel) -> String {
  case supply_level {
    SupplyLevelScarce -> "SCARCE"
    SupplyLevelLimited -> "LIMITED"
    SupplyLevelModerate -> "MODERATE"
    SupplyLevelHigh -> "HIGH"
    SupplyLevelAbundant -> "ABUNDANT"
  }
}

pub fn supply_level_to_json(supply_level: SupplyLevel) -> Json {
  json.string(supply_level_to_string(supply_level))
}

pub type ActivityLevel {
  ActivityLevelWeak
  ActivityLevelGrowing
  ActivityLevelStrong
  ActivityLevelRestricted
}

pub fn parse_activity_level(value: String) -> Result(ActivityLevel, Nil) {
  case value {
    "WEAK" -> Ok(ActivityLevelWeak)
    "GROWING" -> Ok(ActivityLevelGrowing)
    "STRONG" -> Ok(ActivityLevelStrong)
    "RESTRICTED" -> Ok(ActivityLevelRestricted)
    _ -> Error(Nil)
  }
}

pub fn activity_level_decoder() -> Decoder(ActivityLevel) {
  use value <- decode.then(decode.string)
  case parse_activity_level(value) {
    Ok(activity_level) -> decode.success(activity_level)
    Error(Nil) -> decode.failure(ActivityLevelWeak, "ActivityLevel")
  }
}

pub fn activity_level_to_string(activity_level: ActivityLevel) -> String {
  case activity_level {
    ActivityLevelWeak -> "WEAK"
    ActivityLevelGrowing -> "GROWING"
    ActivityLevelStrong -> "STRONG"
    ActivityLevelRestricted -> "RESTRICTED"
  }
}

pub fn activity_level_to_json(activity_level: ActivityLevel) -> Json {
  json.string(activity_level_to_string(activity_level))
}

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

pub fn ship_decoder() -> Decoder(Ship) {
  use symbol <- decode.field("symbol", ship_symbol_decoder())
  use registration <- decode.field("registration", ship_registration_decoder())
  use nav <- decode.field("nav", ship_nav_decoder())
  use crew <- decode.field("crew", ship_crew_decoder())
  use frame <- decode.field("frame", ship_frame_decoder())
  use reactor <- decode.field("reactor", ship_reactor_decoder())
  use engine <- decode.field("engine", ship_engine_decoder())
  use modules <- decode.field("modules", decode.list(ship_module_decoder()))
  use mounts <- decode.field("mounts", decode.list(ship_mount_decoder()))
  use cargo <- decode.field("cargo", ship_cargo_decoder())
  use cooldown <- decode.field("cooldown", ship_cooldown_decoder())
  use fuel <- decode.field("fuel", ship_fuel_decoder())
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

pub fn ship_to_json(ship: Ship) -> Json {
  let Ship(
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
  ) = ship
  json.object([
    #("symbol", ship_symbol_to_json(symbol)),
    #("registration", ship_registration_to_json(registration)),
    #("nav", ship_nav_to_json(nav)),
    #("crew", ship_crew_to_json(crew)),
    #("frame", ship_frame_to_json(frame)),
    #("reactor", ship_reactor_to_json(reactor)),
    #("engine", ship_engine_to_json(engine)),
    #("modules", json.array(modules, ship_module_to_json)),
    #("mounts", json.array(mounts, ship_mount_to_json)),
    #("cargo", ship_cargo_to_json(cargo)),
    #("cooldown", ship_cooldown_to_json(cooldown)),
    #("fuel", ship_fuel_to_json(fuel)),
  ])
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

pub fn scanned_ship_decoder() -> Decoder(ScannedShip) {
  use symbol <- decode.field("symbol", ship_symbol_decoder())
  use registration <- decode.field("registration", ship_registration_decoder())
  use nav <- decode.field("nav", ship_nav_decoder())
  use frame <- decode.optional_field(
    "frame",
    option.None,
    decode.optional(scanned_ship_frame_decoder()),
  )
  use reactor <- decode.optional_field(
    "reactor",
    option.None,
    decode.optional(scanned_ship_reactor_decoder()),
  )
  use engine <- decode.field("engine", scanned_ship_engine_decoder())
  use mounts <- decode.optional_field(
    "mounts",
    option.None,
    decode.optional(decode.list(scanned_ship_mount_decoder())),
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

pub fn scanned_ship_to_json(scanned_ship: ScannedShip) -> Json {
  let ScannedShip(
    symbol:,
    registration:,
    nav:,
    frame:,
    reactor:,
    engine:,
    mounts:,
  ) = scanned_ship
  json.object([
    #("symbol", ship_symbol_to_json(symbol)),
    #("registration", ship_registration_to_json(registration)),
    #("nav", ship_nav_to_json(nav)),
    #("frame", json.nullable(frame, scanned_ship_frame_to_json)),
    #("reactor", json.nullable(reactor, scanned_ship_reactor_to_json)),
    #("engine", scanned_ship_engine_to_json(engine)),
    #(
      "mounts",
      json.nullable(mounts, json.array(_, scanned_ship_mount_to_json)),
    ),
  ])
}

pub opaque type ShipSymbol {
  ShipSymbol(symbol: String)
}

pub fn parse_ship_symbol(value: String) -> Result(ShipSymbol, Nil) {
  parse_identifier(ShipSymbol, value)
}

pub fn ship_symbol_decoder() -> Decoder(ShipSymbol) {
  identifier_decoder(ShipSymbol, "ShipSymbol")
}

pub fn ship_symbol_to_string(ship_symbol: ShipSymbol) -> String {
  ship_symbol.symbol
}

pub fn ship_symbol_to_json(ship_symbol: ShipSymbol) -> Json {
  json.string(ship_symbol_to_string(ship_symbol))
}

pub type ShipRegistration {
  ShipRegistration(
    name: ShipSymbol,
    faction_symbol: FactionSymbol,
    role: ShipRole,
  )
}

pub fn ship_registration_decoder() -> Decoder(ShipRegistration) {
  use name <- decode.field("name", ship_symbol_decoder())
  use faction_symbol <- decode.field("factionSymbol", faction_symbol_decoder())
  use role <- decode.field("role", ship_role_decoder())
  decode.success(ShipRegistration(name:, faction_symbol:, role:))
}

pub fn ship_registration_to_json(ship_registration: ShipRegistration) -> Json {
  let ShipRegistration(name:, faction_symbol:, role:) = ship_registration
  json.object([
    #("name", ship_symbol_to_json(name)),
    #("factionSymbol", faction_symbol_to_json(faction_symbol)),
    #("role", ship_role_to_json(role)),
  ])
}

pub type ShipRole {
  ShipRoleFabricator
  ShipRoleHarvester
  ShipRoleHauler
  ShipRoleInterceptor
  ShipRoleExcavator
  ShipRoleTransport
  ShipRoleRepair
  ShipRoleSurveyor
  ShipRoleCommand
  ShipRoleCarrier
  ShipRolePatrol
  ShipRoleSatellite
  ShipRoleExplorer
  ShipRoleRefinery
}

pub fn parse_ship_role(value: String) -> Result(ShipRole, Nil) {
  case value {
    "FABRICATOR" -> Ok(ShipRoleFabricator)
    "HARVESTER" -> Ok(ShipRoleHarvester)
    "HAULER" -> Ok(ShipRoleHauler)
    "INTERCEPTOR" -> Ok(ShipRoleInterceptor)
    "EXCAVATOR" -> Ok(ShipRoleExcavator)
    "TRANSPORT" -> Ok(ShipRoleTransport)
    "REPAIR" -> Ok(ShipRoleRepair)
    "SURVEYOR" -> Ok(ShipRoleSurveyor)
    "COMMAND" -> Ok(ShipRoleCommand)
    "CARRIER" -> Ok(ShipRoleCarrier)
    "PATROL" -> Ok(ShipRolePatrol)
    "SATELLITE" -> Ok(ShipRoleSatellite)
    "EXPLORER" -> Ok(ShipRoleExplorer)
    "REFINERY" -> Ok(ShipRoleRefinery)
    _ -> Error(Nil)
  }
}

pub fn ship_role_decoder() -> Decoder(ShipRole) {
  use value <- decode.then(decode.string)
  case parse_ship_role(value) {
    Ok(ship_role) -> decode.success(ship_role)
    Error(Nil) -> decode.failure(ShipRoleFabricator, "ShipRole")
  }
}

pub fn ship_role_to_string(ship_role: ShipRole) -> String {
  case ship_role {
    ShipRoleFabricator -> "FABRICATOR"
    ShipRoleHarvester -> "HARVESTER"
    ShipRoleHauler -> "HAULER"
    ShipRoleInterceptor -> "INTERCEPTOR"
    ShipRoleExcavator -> "EXCAVATOR"
    ShipRoleTransport -> "TRANSPORT"
    ShipRoleRepair -> "REPAIR"
    ShipRoleSurveyor -> "SURVEYOR"
    ShipRoleCommand -> "COMMAND"
    ShipRoleCarrier -> "CARRIER"
    ShipRolePatrol -> "PATROL"
    ShipRoleSatellite -> "SATELLITE"
    ShipRoleExplorer -> "EXPLORER"
    ShipRoleRefinery -> "REFINERY"
  }
}

pub fn ship_role_to_json(ship_role: ShipRole) -> Json {
  json.string(ship_role_to_string(ship_role))
}

pub type ShipType {
  ShipProbe
  ShipMiningDrone
  ShipSiphonDrone
  ShipInterceptor
  ShipLightHauler
}

pub fn parse_ship_type(value: String) -> Result(ShipType, Nil) {
  case value {
    "SHIP_PROBE" -> Ok(ShipProbe)
    "SHIP_MINING_DRONE" -> Ok(ShipMiningDrone)
    "SHIP_SIPHON_DRONE" -> Ok(ShipSiphonDrone)
    "SHIP_INTERCEPTOR" -> Ok(ShipInterceptor)
    "SHIP_LIGHT_HAULER" -> Ok(ShipLightHauler)
    _ -> Error(Nil)
  }
}

pub fn ship_type_decoder() -> Decoder(ShipType) {
  use value <- decode.then(decode.string)
  case parse_ship_type(value) {
    Ok(ship_type) -> decode.success(ship_type)
    Error(Nil) -> decode.failure(ShipProbe, "ShipType")
  }
}

pub fn ship_type_to_string(ship_type: ShipType) -> String {
  case ship_type {
    ShipProbe -> "SHIP_PROBE"
    ShipMiningDrone -> "SHIP_MINING_DRONE"
    ShipSiphonDrone -> "SHIP_SIPHON_DRONE"
    ShipInterceptor -> "SHIP_INTERCEPTOR"
    ShipLightHauler -> "SHIP_LIGHT_HAULER"
  }
}

pub fn ship_type_to_json(ship_type: ShipType) -> Json {
  json.string(ship_type_to_string(ship_type))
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

pub fn ship_nav_decoder() -> Decoder(ShipNav) {
  use system_symbol <- decode.field("systemSymbol", system_symbol_decoder())
  use waypoint_symbol <- decode.field(
    "waypointSymbol",
    waypoint_symbol_decoder(),
  )
  use route <- decode.field("route", ship_nav_route_decoder())
  use status <- decode.field("status", ship_nav_status_decoder())
  use flight_mode <- decode.field("flightMode", ship_nav_flight_mode_decoder())
  decode.success(ShipNav(
    system_symbol:,
    waypoint_symbol:,
    route:,
    status:,
    flight_mode:,
  ))
}

pub fn ship_nav_to_json(ship_nav: ShipNav) -> Json {
  let ShipNav(system_symbol:, waypoint_symbol:, route:, status:, flight_mode:) =
    ship_nav
  json.object([
    #("systemSymbol", system_symbol_to_json(system_symbol)),
    #("waypointSymbol", waypoint_symbol_to_json(waypoint_symbol)),
    #("route", ship_nav_route_to_json(route)),
    #("status", ship_nav_status_to_json(status)),
    #("flightMode", ship_nav_flight_mode_to_json(flight_mode)),
  ])
}

pub type ShipNavRoute {
  ShipNavRoute(
    destination: ShipNavRouteWaypoint,
    origin: ShipNavRouteWaypoint,
    departure_time: Timestamp,
    arrival: Timestamp,
  )
}

pub fn ship_nav_route_decoder() -> Decoder(ShipNavRoute) {
  use destination <- decode.field(
    "destination",
    ship_nav_route_waypoint_decoder(),
  )
  use origin <- decode.field("origin", ship_nav_route_waypoint_decoder())
  use departure_time <- decode.field("departureTime", timestamp_decoder())
  use arrival <- decode.field("arrival", timestamp_decoder())
  decode.success(ShipNavRoute(destination:, origin:, departure_time:, arrival:))
}

pub fn ship_nav_route_to_json(ship_nav_route: ShipNavRoute) -> Json {
  let ShipNavRoute(destination:, origin:, departure_time:, arrival:) =
    ship_nav_route
  json.object([
    #("destination", ship_nav_route_waypoint_to_json(destination)),
    #("origin", ship_nav_route_waypoint_to_json(origin)),
    #("departureTime", timestamp_to_json(departure_time)),
    #("arrival", timestamp_to_json(arrival)),
  ])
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

pub fn ship_nav_route_waypoint_decoder() -> Decoder(ShipNavRouteWaypoint) {
  use symbol <- decode.field("symbol", waypoint_symbol_decoder())
  use type_ <- decode.field("type", waypoint_type_decoder())
  use system_symbol <- decode.field("systemSymbol", system_symbol_decoder())
  use x <- decode.field("x", decode.int)
  use y <- decode.field("y", decode.int)
  decode.success(ShipNavRouteWaypoint(symbol:, type_:, system_symbol:, x:, y:))
}

pub fn ship_nav_route_waypoint_to_json(
  ship_nav_route_waypoint: ShipNavRouteWaypoint,
) -> Json {
  let ShipNavRouteWaypoint(symbol:, type_:, system_symbol:, x:, y:) =
    ship_nav_route_waypoint
  json.object([
    #("symbol", waypoint_symbol_to_json(symbol)),
    #("type", waypoint_type_to_json(type_)),
    #("systemSymbol", system_symbol_to_json(system_symbol)),
    #("x", json.int(x)),
    #("y", json.int(y)),
  ])
}

pub type ShipNavStatus {
  ShipNavInTransit
  ShipNavInOrbit
  ShipNavDocked
}

pub fn parse_ship_nav_status(value: String) -> Result(ShipNavStatus, Nil) {
  case value {
    "IN_TRANSIT" -> Ok(ShipNavInTransit)
    "IN_ORBIT" -> Ok(ShipNavInOrbit)
    "DOCKED" -> Ok(ShipNavDocked)
    _ -> Error(Nil)
  }
}

pub fn ship_nav_status_decoder() -> Decoder(ShipNavStatus) {
  use value <- decode.then(decode.string)
  case parse_ship_nav_status(value) {
    Ok(ship_nav_status) -> decode.success(ship_nav_status)
    Error(Nil) -> decode.failure(ShipNavInTransit, "ShipNavStatus")
  }
}

pub fn ship_nav_status_to_string(ship_nav_status: ShipNavStatus) -> String {
  case ship_nav_status {
    ShipNavInTransit -> "IN_TRANSIT"
    ShipNavInOrbit -> "IN_ORBIT"
    ShipNavDocked -> "DOCKED"
  }
}

pub fn ship_nav_status_to_json(ship_nav_status: ShipNavStatus) -> Json {
  json.string(ship_nav_status_to_string(ship_nav_status))
}

pub type ShipNavFlightMode {
  ShipNavFlightDrift
  ShipNavFlightStealth
  ShipNavFlightCruise
  ShipNavFlightBurn
}

pub fn parse_ship_nav_flight_mode(
  value: String,
) -> Result(ShipNavFlightMode, Nil) {
  case value {
    "DRIFT" -> Ok(ShipNavFlightDrift)
    "STEALTH" -> Ok(ShipNavFlightStealth)
    "CRUISE" -> Ok(ShipNavFlightCruise)
    "BURN" -> Ok(ShipNavFlightBurn)
    _ -> Error(Nil)
  }
}

pub fn ship_nav_flight_mode_decoder() -> Decoder(ShipNavFlightMode) {
  use value <- decode.then(decode.string)
  case parse_ship_nav_flight_mode(value) {
    Ok(ship_nav_flight_mode) -> decode.success(ship_nav_flight_mode)
    Error(Nil) -> decode.failure(ShipNavFlightDrift, "ShipNavFlightMode")
  }
}

pub fn ship_nav_flight_mode_to_string(
  ship_nav_flight_mode: ShipNavFlightMode,
) -> String {
  case ship_nav_flight_mode {
    ShipNavFlightDrift -> "DRIFT"
    ShipNavFlightStealth -> "STEALTH"
    ShipNavFlightCruise -> "CRUISE"
    ShipNavFlightBurn -> "BURN"
  }
}

pub fn ship_nav_flight_mode_to_json(
  ship_nav_flight_mode: ShipNavFlightMode,
) -> Json {
  json.string(ship_nav_flight_mode_to_string(ship_nav_flight_mode))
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

pub fn ship_crew_decoder() -> Decoder(ShipCrew) {
  use current <- decode.field("current", decode.int)
  use required <- decode.field("required", decode.int)
  use capacity <- decode.field("capacity", decode.int)
  use rotation <- decode.field("rotation", ship_crew_rotation_decoder())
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

pub fn ship_crew_to_json(ship_crew: ShipCrew) -> Json {
  let ShipCrew(current:, required:, capacity:, rotation:, morale:, wages:) =
    ship_crew
  json.object([
    #("current", json.int(current)),
    #("required", json.int(required)),
    #("capacity", json.int(capacity)),
    #("rotation", ship_crew_rotation_to_json(rotation)),
    #("morale", json.int(morale)),
    #("wages", json.int(wages)),
  ])
}

pub type CrewRotation {
  CrewRotationStrict
  CrewRotationRelaxed
}

pub fn parse_ship_crew_rotation(value: String) -> Result(CrewRotation, Nil) {
  case value {
    "STRICT" -> Ok(CrewRotationStrict)
    "RELAXED" -> Ok(CrewRotationRelaxed)
    _ -> Error(Nil)
  }
}

pub fn ship_crew_rotation_decoder() -> Decoder(CrewRotation) {
  use value <- decode.then(decode.string)
  case parse_ship_crew_rotation(value) {
    Ok(crew_rotation) -> decode.success(crew_rotation)
    Error(Nil) -> decode.failure(CrewRotationStrict, "CrewRotation")
  }
}

pub fn ship_crew_rotation_to_string(crew_rotation: CrewRotation) -> String {
  case crew_rotation {
    CrewRotationStrict -> "STRICT"
    CrewRotationRelaxed -> "RELAXED"
  }
}

pub fn ship_crew_rotation_to_json(crew_rotation: CrewRotation) -> Json {
  json.string(ship_crew_rotation_to_string(crew_rotation))
}

pub type ShipFrame {
  ShipFrame(
    symbol: ShipFrameSymbol,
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

pub fn ship_frame_decoder() -> Decoder(ShipFrame) {
  use symbol <- decode.field("symbol", ship_frame_symbol_decoder())
  use name <- decode.field("name", decode.string)
  use condition <- decode.field("condition", ship_component_condition_decoder())
  use integrity <- decode.field("integrity", ship_component_integrity_decoder())
  use description <- decode.field("description", decode.string)
  use module_slots <- decode.field("moduleSlots", decode.int)
  use mounting_points <- decode.field("mountingPoints", decode.int)
  use fuel_capacity <- decode.field("fuelCapacity", decode.int)
  use requirements <- decode.field(
    "requirements",
    ship_component_requirements_decoder(),
  )
  use quality <- decode.field("quality", ship_component_quality_decoder())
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

pub fn ship_frame_to_json(ship_frame: ShipFrame) -> Json {
  let ShipFrame(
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
  ) = ship_frame
  json.object([
    #("symbol", ship_frame_symbol_to_json(symbol)),
    #("name", json.string(name)),
    #("condition", ship_component_condition_to_json(condition)),
    #("integrity", ship_component_integrity_to_json(integrity)),
    #("description", json.string(description)),
    #("moduleSlots", json.int(module_slots)),
    #("mountingPoints", json.int(mounting_points)),
    #("fuelCapacity", json.int(fuel_capacity)),
    #("requirements", ship_component_requirements_to_json(requirements)),
    #("quality", ship_component_quality_to_json(quality)),
  ])
}

pub type ShipFrameSymbol {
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

pub fn parse_ship_frame_symbol(value: String) -> Result(ShipFrameSymbol, Nil) {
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

pub fn ship_frame_symbol_decoder() -> Decoder(ShipFrameSymbol) {
  use value <- decode.then(decode.string)
  case parse_ship_frame_symbol(value) {
    Ok(ship_frame_symbol) -> decode.success(ship_frame_symbol)
    Error(Nil) -> decode.failure(FrameProbe, "ShipFrameSymbol")
  }
}

pub fn ship_frame_symbol_to_string(ship_frame_symbol: ShipFrameSymbol) -> String {
  case ship_frame_symbol {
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

pub fn ship_frame_symbol_to_json(ship_frame_symbol: ShipFrameSymbol) -> Json {
  json.string(ship_frame_symbol_to_string(ship_frame_symbol))
}

pub type ScannedShipFrame {
  ScannedShipFrame(symbol: ShipFrameSymbol)
}

pub fn scanned_ship_frame_decoder() -> Decoder(ScannedShipFrame) {
  use symbol <- decode.field("symbol", ship_frame_symbol_decoder())
  decode.success(ScannedShipFrame(symbol:))
}

pub fn scanned_ship_frame_to_json(scanned_ship_frame: ScannedShipFrame) -> Json {
  let ScannedShipFrame(symbol:) = scanned_ship_frame
  json.object([
    #("symbol", ship_frame_symbol_to_json(symbol)),
  ])
}

pub type ShipReactor {
  ShipReactor(
    symbol: ShipReactorSymbol,
    name: String,
    condition: ShipComponentCondition,
    integrity: ShipComponentIntegrity,
    description: String,
    power_output: Int,
    requirements: ShipComponentRequirements,
    quality: ShipComponentQuality,
  )
}

pub fn ship_reactor_decoder() -> Decoder(ShipReactor) {
  use symbol <- decode.field("symbol", ship_reactor_symbol_decoder())
  use name <- decode.field("name", decode.string)
  use condition <- decode.field("condition", ship_component_condition_decoder())
  use integrity <- decode.field("integrity", ship_component_integrity_decoder())
  use description <- decode.field("description", decode.string)
  use power_output <- decode.field("powerOutput", decode.int)
  use requirements <- decode.field(
    "requirements",
    ship_component_requirements_decoder(),
  )
  use quality <- decode.field("quality", ship_component_quality_decoder())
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

pub fn ship_reactor_to_json(ship_reactor: ShipReactor) -> Json {
  let ShipReactor(
    symbol:,
    name:,
    condition:,
    integrity:,
    description:,
    power_output:,
    requirements:,
    quality:,
  ) = ship_reactor
  json.object([
    #("symbol", ship_reactor_symbol_to_json(symbol)),
    #("name", json.string(name)),
    #("condition", ship_component_condition_to_json(condition)),
    #("integrity", ship_component_integrity_to_json(integrity)),
    #("description", json.string(description)),
    #("powerOutput", json.int(power_output)),
    #("requirements", ship_component_requirements_to_json(requirements)),
    #("quality", ship_component_quality_to_json(quality)),
  ])
}

pub type ScannedShipReactor {
  ScannedShipReactor(symbol: ShipReactorSymbol)
}

pub fn scanned_ship_reactor_decoder() -> Decoder(ScannedShipReactor) {
  use symbol <- decode.field("symbol", ship_reactor_symbol_decoder())
  decode.success(ScannedShipReactor(symbol:))
}

pub fn scanned_ship_reactor_to_json(
  scanned_ship_reactor: ScannedShipReactor,
) -> Json {
  let ScannedShipReactor(symbol:) = scanned_ship_reactor
  json.object([
    #("symbol", ship_reactor_symbol_to_json(symbol)),
  ])
}

pub type ShipReactorSymbol {
  ReactorSolarI
  ReactorFusionI
  ReactorFissionI
  ReactorChemicalI
  ReactorAntimatterI
}

pub fn parse_ship_reactor_symbol(
  value: String,
) -> Result(ShipReactorSymbol, Nil) {
  case value {
    "REACTOR_SOLAR_I" -> Ok(ReactorSolarI)
    "REACTOR_FUSION_I" -> Ok(ReactorFusionI)
    "REACTOR_FISSION_I" -> Ok(ReactorFissionI)
    "REACTOR_CHEMICAL_I" -> Ok(ReactorChemicalI)
    "REACTOR_ANTIMATTER_I" -> Ok(ReactorAntimatterI)
    _ -> Error(Nil)
  }
}

pub fn ship_reactor_symbol_decoder() -> Decoder(ShipReactorSymbol) {
  use value <- decode.then(decode.string)
  case parse_ship_reactor_symbol(value) {
    Ok(ship_reactor_symbol) -> decode.success(ship_reactor_symbol)
    Error(Nil) -> decode.failure(ReactorSolarI, "ShipReactorSymbol")
  }
}

pub fn ship_reactor_symbol_to_string(
  ship_reactor_symbol: ShipReactorSymbol,
) -> String {
  case ship_reactor_symbol {
    ReactorSolarI -> "REACTOR_SOLAR_I"
    ReactorFusionI -> "REACTOR_FUSION_I"
    ReactorFissionI -> "REACTOR_FISSION_I"
    ReactorChemicalI -> "REACTOR_CHEMICAL_I"
    ReactorAntimatterI -> "REACTOR_ANTIMATTER_I"
  }
}

pub fn ship_reactor_symbol_to_json(
  ship_reactor_symbol: ShipReactorSymbol,
) -> Json {
  json.string(ship_reactor_symbol_to_string(ship_reactor_symbol))
}

pub type ShipEngine {
  ShipEngine(
    symbol: ShipEngineSymbol,
    name: String,
    condition: ShipComponentCondition,
    integrity: ShipComponentIntegrity,
    description: String,
    speed: Int,
    requirements: ShipComponentRequirements,
    quality: ShipComponentQuality,
  )
}

pub fn ship_engine_decoder() -> Decoder(ShipEngine) {
  use symbol <- decode.field("symbol", ship_engine_symbol_decoder())
  use name <- decode.field("name", decode.string)
  use condition <- decode.field("condition", ship_component_condition_decoder())
  use integrity <- decode.field("integrity", ship_component_integrity_decoder())
  use description <- decode.field("description", decode.string)
  use speed <- decode.field("speed", decode.int)
  use requirements <- decode.field(
    "requirements",
    ship_component_requirements_decoder(),
  )
  use quality <- decode.field("quality", ship_component_quality_decoder())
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

pub fn ship_engine_to_json(ship_engine: ShipEngine) -> Json {
  let ShipEngine(
    symbol:,
    name:,
    condition:,
    integrity:,
    description:,
    speed:,
    requirements:,
    quality:,
  ) = ship_engine
  json.object([
    #("symbol", ship_engine_symbol_to_json(symbol)),
    #("name", json.string(name)),
    #("condition", ship_component_condition_to_json(condition)),
    #("integrity", ship_component_integrity_to_json(integrity)),
    #("description", json.string(description)),
    #("speed", json.int(speed)),
    #("requirements", ship_component_requirements_to_json(requirements)),
    #("quality", ship_component_quality_to_json(quality)),
  ])
}

pub type ShipEngineSymbol {
  EngineImpulseDriveI
  EngineIonDriveI
  EngineIonDriveII
  EngineHyperDriveI
}

pub fn parse_ship_engine_symbol(value: String) -> Result(ShipEngineSymbol, Nil) {
  case value {
    "ENGINE_IMPULSE_DRIVE_I" -> Ok(EngineImpulseDriveI)
    "ENGINE_ION_DRIVE_I" -> Ok(EngineIonDriveI)
    "ENGINE_ION_DRIVE_II" -> Ok(EngineIonDriveII)
    "ENGINE_HYPER_DRIVE_I" -> Ok(EngineHyperDriveI)
    _ -> Error(Nil)
  }
}

pub fn ship_engine_symbol_decoder() -> Decoder(ShipEngineSymbol) {
  use value <- decode.then(decode.string)
  case parse_ship_engine_symbol(value) {
    Ok(ship_engine_symbol) -> decode.success(ship_engine_symbol)
    Error(Nil) -> decode.failure(EngineImpulseDriveI, "ShipEngineSymbol")
  }
}

pub fn ship_engine_symbol_to_string(
  ship_engine_symbol: ShipEngineSymbol,
) -> String {
  case ship_engine_symbol {
    EngineImpulseDriveI -> "ENGINE_IMPULSE_DRIVE_I"
    EngineIonDriveI -> "ENGINE_ION_DRIVE_I"
    EngineIonDriveII -> "ENGINE_ION_DRIVE_II"
    EngineHyperDriveI -> "ENGINE_HYPER_DRIVE_I"
  }
}

pub fn ship_engine_symbol_to_json(ship_engine_symbol: ShipEngineSymbol) -> Json {
  json.string(ship_engine_symbol_to_string(ship_engine_symbol))
}

pub type ScannedShipEngine {
  ScannedShipEngine(symbol: ShipEngineSymbol)
}

pub fn scanned_ship_engine_decoder() -> Decoder(ScannedShipEngine) {
  use symbol <- decode.field("symbol", ship_engine_symbol_decoder())
  decode.success(ScannedShipEngine(symbol:))
}

pub fn scanned_ship_engine_to_json(
  scanned_ship_engine: ScannedShipEngine,
) -> Json {
  let ScannedShipEngine(symbol:) = scanned_ship_engine
  json.object([
    #("symbol", ship_engine_symbol_to_json(symbol)),
  ])
}

pub type ShipModule {
  ShipModule(
    symbol: ShipModuleSymbol,
    name: String,
    description: String,
    capacity: Option(Int),
    range: Option(Int),
    requirements: ShipComponentRequirements,
  )
}

pub fn ship_module_decoder() -> Decoder(ShipModule) {
  use symbol <- decode.field("symbol", ship_module_symbol_decoder())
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
    ship_component_requirements_decoder(),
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

pub fn ship_module_to_json(ship_module: ShipModule) -> Json {
  let ShipModule(symbol:, name:, description:, capacity:, range:, requirements:) =
    ship_module
  json.object([
    #("symbol", ship_module_symbol_to_json(symbol)),
    #("name", json.string(name)),
    #("description", json.string(description)),
    #("capacity", json.nullable(capacity, json.int)),
    #("range", json.nullable(range, json.int)),
    #("requirements", ship_component_requirements_to_json(requirements)),
  ])
}

pub type ShipModuleSymbol {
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

pub fn parse_ship_module_symbol(value: String) -> Result(ShipModuleSymbol, Nil) {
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

pub fn ship_module_symbol_decoder() -> Decoder(ShipModuleSymbol) {
  use value <- decode.then(decode.string)
  case parse_ship_module_symbol(value) {
    Ok(ship_module_symbol) -> decode.success(ship_module_symbol)
    Error(Nil) -> decode.failure(ModuleMineralProcessorI, "ShipModuleSymbol")
  }
}

pub fn ship_module_symbol_to_string(
  ship_module_symbol: ShipModuleSymbol,
) -> String {
  case ship_module_symbol {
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

pub fn ship_module_symbol_to_json(ship_module_symbol: ShipModuleSymbol) -> Json {
  json.string(ship_module_symbol_to_string(ship_module_symbol))
}

pub type ShipMount {
  ShipMount(
    symbol: ShipMountSymbol,
    name: String,
    description: String,
    strength: Option(Int),
    deposits: Option(List(ShipMountDeposit)),
    requirements: ShipComponentRequirements,
  )
}

pub fn ship_mount_decoder() -> Decoder(ShipMount) {
  use symbol <- decode.field("symbol", ship_mount_symbol_decoder())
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
    decode.optional(decode.list(ship_mount_deposit_decoder())),
  )
  use requirements <- decode.field(
    "requirements",
    ship_component_requirements_decoder(),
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

pub fn ship_mount_to_json(ship_mount: ShipMount) -> Json {
  let ShipMount(
    symbol:,
    name:,
    description:,
    strength:,
    deposits:,
    requirements:,
  ) = ship_mount
  json.object([
    #("symbol", ship_mount_symbol_to_json(symbol)),
    #("name", json.string(name)),
    #("description", json.string(description)),
    #("strength", json.nullable(strength, json.int)),
    #(
      "deposits",
      json.nullable(deposits, json.array(_, ship_mount_deposit_to_json)),
    ),
    #("requirements", ship_component_requirements_to_json(requirements)),
  ])
}

pub type ScannedShipMount {
  ScannedShipMount(symbol: ShipMountSymbol)
}

pub fn scanned_ship_mount_decoder() -> Decoder(ScannedShipMount) {
  use symbol <- decode.field("symbol", ship_mount_symbol_decoder())
  decode.success(ScannedShipMount(symbol:))
}

pub fn scanned_ship_mount_to_json(scanned_ship_mount: ScannedShipMount) -> Json {
  let ScannedShipMount(symbol:) = scanned_ship_mount
  json.object([
    #("symbol", ship_mount_symbol_to_json(symbol)),
  ])
}

pub type ShipMountSymbol {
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

pub fn parse_ship_mount_symbol(value: String) -> Result(ShipMountSymbol, Nil) {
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

pub fn ship_mount_symbol_decoder() -> Decoder(ShipMountSymbol) {
  use value <- decode.then(decode.string)
  case parse_ship_mount_symbol(value) {
    Ok(ship_mount_symbol) -> decode.success(ship_mount_symbol)
    Error(Nil) -> decode.failure(MountGasSiphonI, "ShipMountSymbol")
  }
}

pub fn ship_mount_symbol_to_string(ship_mount_symbol: ShipMountSymbol) -> String {
  case ship_mount_symbol {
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

pub fn ship_mount_symbol_to_json(ship_mount_symbol: ShipMountSymbol) -> Json {
  json.string(ship_mount_symbol_to_string(ship_mount_symbol))
}

pub type ShipMountDeposit {
  DepositQuartzSand
  DepositSiliconCrystals
  DepositPreciousStones
  DepositIceWater
  DepositAmmoniaIce
  DepositIronOre
  DepositCopperOre
  DepositSilverOre
  DepositAluminumOre
  DepositGoldOre
  DepositPlatinumOre
  DepositDiamonds
  DepositUraniteOre
  DepositMeritiumOre
}

pub fn parse_ship_mount_deposit(value: String) -> Result(ShipMountDeposit, Nil) {
  case value {
    "QUARTZ_SAND" -> Ok(DepositQuartzSand)
    "SILICON_CRYSTALS" -> Ok(DepositSiliconCrystals)
    "PRECIOUS_STONES" -> Ok(DepositPreciousStones)
    "ICE_WATER" -> Ok(DepositIceWater)
    "AMMONIA_ICE" -> Ok(DepositAmmoniaIce)
    "IRON_ORE" -> Ok(DepositIronOre)
    "COPPER_ORE" -> Ok(DepositCopperOre)
    "SILVER_ORE" -> Ok(DepositSilverOre)
    "ALUMINUM_ORE" -> Ok(DepositAluminumOre)
    "GOLD_ORE" -> Ok(DepositGoldOre)
    "PLATINUM_ORE" -> Ok(DepositPlatinumOre)
    "DIAMONDS" -> Ok(DepositDiamonds)
    "URANITE_ORE" -> Ok(DepositUraniteOre)
    "MERITIUM_ORE" -> Ok(DepositMeritiumOre)
    _ -> Error(Nil)
  }
}

pub fn ship_mount_deposit_decoder() -> Decoder(ShipMountDeposit) {
  use value <- decode.then(decode.string)
  case parse_ship_mount_deposit(value) {
    Ok(ship_mount_deposit) -> decode.success(ship_mount_deposit)
    Error(Nil) -> decode.failure(DepositQuartzSand, "ShipMountDeposit")
  }
}

pub fn ship_mount_deposit_to_string(
  ship_mount_deposit: ShipMountDeposit,
) -> String {
  case ship_mount_deposit {
    DepositQuartzSand -> "QUARTZ_SAND"
    DepositSiliconCrystals -> "SILICON_CRYSTALS"
    DepositPreciousStones -> "PRECIOUS_STONES"
    DepositIceWater -> "ICE_WATER"
    DepositAmmoniaIce -> "AMMONIA_ICE"
    DepositIronOre -> "IRON_ORE"
    DepositCopperOre -> "COPPER_ORE"
    DepositSilverOre -> "SILVER_ORE"
    DepositAluminumOre -> "ALUMINUM_ORE"
    DepositGoldOre -> "GOLD_ORE"
    DepositPlatinumOre -> "PLATINUM_ORE"
    DepositDiamonds -> "DIAMONDS"
    DepositUraniteOre -> "URANITE_ORE"
    DepositMeritiumOre -> "MERITIUM_ORE"
  }
}

pub fn ship_mount_deposit_to_json(ship_mount_deposit: ShipMountDeposit) -> Json {
  json.string(ship_mount_deposit_to_string(ship_mount_deposit))
}

pub type ShipCargo {
  ShipCargo(capacity: Int, units: Int, inventory: List(ShipCargoItem))
}

pub fn ship_cargo_decoder() -> Decoder(ShipCargo) {
  use capacity <- decode.field("capacity", decode.int)
  use units <- decode.field("units", decode.int)
  use inventory <- decode.field(
    "inventory",
    decode.list(ship_cargo_item_decoder()),
  )
  decode.success(ShipCargo(capacity:, units:, inventory:))
}

pub fn ship_cargo_to_json(ship_cargo: ShipCargo) -> Json {
  let ShipCargo(capacity:, units:, inventory:) = ship_cargo
  json.object([
    #("capacity", json.int(capacity)),
    #("units", json.int(units)),
    #("inventory", json.array(inventory, ship_cargo_item_to_json)),
  ])
}

pub type ShipCargoItem {
  ShipCargoItem(
    symbol: TradeSymbol,
    name: String,
    description: String,
    units: Int,
  )
}

pub fn ship_cargo_item_decoder() -> Decoder(ShipCargoItem) {
  use symbol <- decode.field("symbol", trade_symbol_decoder())
  use name <- decode.field("name", decode.string)
  use description <- decode.field("description", decode.string)
  use units <- decode.field("units", decode.int)
  decode.success(ShipCargoItem(symbol:, name:, description:, units:))
}

pub fn ship_cargo_item_to_json(ship_cargo_item: ShipCargoItem) -> Json {
  let ShipCargoItem(symbol:, name:, description:, units:) = ship_cargo_item
  json.object([
    #("symbol", trade_symbol_to_json(symbol)),
    #("name", json.string(name)),
    #("description", json.string(description)),
    #("units", json.int(units)),
  ])
}

pub type ShipFuel {
  ShipFuel(current: Int, capacity: Int, consumed: Option(ShipFuelConsumed))
}

pub fn ship_fuel_decoder() -> Decoder(ShipFuel) {
  use current <- decode.field("current", decode.int)
  use capacity <- decode.field("capacity", decode.int)
  use consumed <- decode.optional_field(
    "consumed",
    option.None,
    decode.optional(ship_fuel_consumed_decoder()),
  )
  decode.success(ShipFuel(current:, capacity:, consumed:))
}

pub fn ship_fuel_to_json(ship_fuel: ShipFuel) -> Json {
  let ShipFuel(current:, capacity:, consumed:) = ship_fuel
  json.object([
    #("current", json.int(current)),
    #("capacity", json.int(capacity)),
    #("consumed", json.nullable(consumed, ship_fuel_consumed_to_json)),
  ])
}

pub type ShipFuelConsumed {
  ShipFuelConsumed(amount: Int, timestamp: Timestamp)
}

pub fn ship_fuel_consumed_decoder() -> Decoder(ShipFuelConsumed) {
  use amount <- decode.field("amount", decode.int)
  use timestamp <- decode.field("timestamp", timestamp_decoder())
  decode.success(ShipFuelConsumed(amount:, timestamp:))
}

pub fn ship_fuel_consumed_to_json(ship_fuel_consumed: ShipFuelConsumed) -> Json {
  let ShipFuelConsumed(amount:, timestamp:) = ship_fuel_consumed
  json.object([
    #("amount", json.int(amount)),
    #("timestamp", timestamp_to_json(timestamp)),
  ])
}

pub type ShipComponentType {
  ComponentFrame
  ComponentReactor
  ComponentEngine
}

pub fn parse_ship_component_type(
  value: String,
) -> Result(ShipComponentType, Nil) {
  case value {
    "FRAME" -> Ok(ComponentFrame)
    "REACTOR" -> Ok(ComponentReactor)
    "ENGINE" -> Ok(ComponentEngine)
    _ -> Error(Nil)
  }
}

pub fn ship_component_type_decoder() -> Decoder(ShipComponentType) {
  use value <- decode.then(decode.string)
  case parse_ship_component_type(value) {
    Ok(ship_component) -> decode.success(ship_component)
    Error(Nil) -> decode.failure(ComponentFrame, "ShipComponentType")
  }
}

pub fn ship_component_type_to_string(
  ship_component_type: ShipComponentType,
) -> String {
  case ship_component_type {
    ComponentFrame -> "FRAME"
    ComponentReactor -> "REACTOR"
    ComponentEngine -> "ENGINE"
  }
}

pub fn ship_component_type_to_json(
  ship_component_type: ShipComponentType,
) -> Json {
  json.string(ship_component_type_to_string(ship_component_type))
}

pub opaque type ShipComponentCondition {
  ShipComponentCondition(condition: Float)
}

pub fn parse_ship_component_condition(
  value: Float,
) -> Result(ShipComponentCondition, Nil) {
  case value >=. 0.0 && value <=. 1.0 {
    True -> Ok(ShipComponentCondition(value))
    False -> Error(Nil)
  }
}

pub fn ship_component_condition_decoder() -> Decoder(ShipComponentCondition) {
  use value <- decode.then(
    decode.one_of(decode.float, [
      decode.then(decode.int, fn(i) { decode.success(int.to_float(i)) }),
    ]),
  )
  case parse_ship_component_condition(value) {
    Ok(ship_component_condition) -> decode.success(ship_component_condition)
    Error(Nil) ->
      decode.failure(ShipComponentCondition(0.0), "ShipComponentCondition")
  }
}

pub fn ship_component_condition_to_float(
  ship_component_condition: ShipComponentCondition,
) -> Float {
  ship_component_condition.condition
}

pub fn ship_component_condition_to_json(
  ship_component_condition: ShipComponentCondition,
) -> Json {
  json.float(ship_component_condition_to_float(ship_component_condition))
}

pub opaque type ShipComponentIntegrity {
  ShipComponentIntegrity(value: Float)
}

pub fn parse_ship_component_integrity(
  value: Float,
) -> Result(ShipComponentIntegrity, Nil) {
  case value >=. 0.0 && value <=. 1.0 {
    True -> Ok(ShipComponentIntegrity(value:))
    False -> Error(Nil)
  }
}

pub fn ship_component_integrity_decoder() -> Decoder(ShipComponentIntegrity) {
  use value <- decode.then(
    decode.one_of(decode.float, [
      decode.then(decode.int, fn(i) { decode.success(int.to_float(i)) }),
    ]),
  )
  case parse_ship_component_integrity(value) {
    Ok(ship_component_integrity) -> decode.success(ship_component_integrity)
    Error(Nil) ->
      decode.failure(ShipComponentIntegrity(0.0), "ShipComponentIntegrity")
  }
}

pub fn ship_component_integrity_to_float(
  ship_component_integrity: ShipComponentIntegrity,
) -> Float {
  ship_component_integrity.value
}

pub fn ship_component_integrity_to_json(
  ship_component_integrity: ShipComponentIntegrity,
) -> Json {
  json.float(ship_component_integrity_to_float(ship_component_integrity))
}

pub type ShipComponentRequirements {
  ShipComponentRequirements(
    power: Option(Int),
    crew: Option(Int),
    slots: Option(Int),
  )
}

pub fn ship_component_requirements_decoder() -> Decoder(
  ShipComponentRequirements,
) {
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

pub fn ship_component_requirements_to_json(
  ship_component_requirements: ShipComponentRequirements,
) -> Json {
  let ShipComponentRequirements(power:, crew:, slots:) =
    ship_component_requirements
  json.object([
    #("power", json.nullable(power, json.int)),
    #("crew", json.nullable(crew, json.int)),
    #("slots", json.nullable(slots, json.int)),
  ])
}

pub opaque type ShipComponentQuality {
  ShipComponentQuality(value: Int)
}

pub fn parse_ship_component_quality(
  value: Int,
) -> Result(ShipComponentQuality, Nil) {
  Ok(ShipComponentQuality(value:))
}

pub fn ship_component_quality_decoder() -> Decoder(ShipComponentQuality) {
  use value <- decode.then(decode.int)
  case parse_ship_component_quality(value) {
    Ok(ship_component_quality) -> decode.success(ship_component_quality)
    Error(Nil) ->
      decode.failure(ShipComponentQuality(0), "ShipComponentQuality")
  }
}

pub fn ship_component_quality_to_int(
  ship_component_quality: ShipComponentQuality,
) -> Int {
  let ShipComponentQuality(value) = ship_component_quality
  value
}

pub fn ship_component_quality_to_json(
  ship_component_quality: ShipComponentQuality,
) -> Json {
  json.int(ship_component_quality_to_int(ship_component_quality))
}

pub type ShipConditionEvent {
  ShipConditionEvent(
    symbol: ShipConditionEventSymbol,
    component: ShipComponentType,
    name: String,
    description: String,
  )
}

pub fn ship_condition_event_decoder() -> Decoder(ShipConditionEvent) {
  use symbol <- decode.field("symbol", ship_condition_event_symbol_decoder())
  use component <- decode.field("component", ship_component_type_decoder())
  use name <- decode.field("name", decode.string)
  use description <- decode.field("description", decode.string)
  decode.success(ShipConditionEvent(symbol:, component:, name:, description:))
}

pub fn ship_condition_event_to_json(
  ship_condition_event: ShipConditionEvent,
) -> Json {
  let ShipConditionEvent(symbol:, component:, name:, description:) =
    ship_condition_event
  json.object([
    #("symbol", ship_condition_event_symbol_to_json(symbol)),
    #("component", ship_component_type_to_json(component)),
    #("name", json.string(name)),
    #("description", json.string(description)),
  ])
}

pub type ShipConditionEventSymbol {
  EventReactorOverload
  EventEnergySpikeFromMineral
  EventSolarFlareInterference
  EventCoolantLeak
  EventPowerDistributionFluctuation
  EventMagneticFieldDisruption
  EventHullMicrometeoriteStrikes
  EventStructuralStressFractures
  EventCorrosiveMineralContamination
  EventThermalExpansionMismatch
  EventVibrationDamageFromDrilling
  EventElectromagneticFieldInterference
  EventImpactWithExtractedDebris
  EventFuelEfficiencyDegradation
  EventCoolantSystemAgeing
  EventDustMicroabrasions
  EventThrusterNozzleWear
  EventExhaustPortClogging
  EventBearingLubricationFade
  EventSensorCalibrationDrift
  EventHullMicrometeoriteDamage
  EventSpaceDebrisCollision
  EventThermalStress
  EventVibrationOverload
  EventPressureDifferentialStress
  EventElectromagneticSurgeEffects
  EventAtmosphericEntryHeat
}

pub fn parse_ship_condition_event_symbol(
  value: String,
) -> Result(ShipConditionEventSymbol, Nil) {
  case value {
    "REACTOR_OVERLOAD" -> Ok(EventReactorOverload)
    "ENERGY_SPIKE_FROM_MINERAL" -> Ok(EventEnergySpikeFromMineral)
    "SOLAR_FLARE_INTERFERENCE" -> Ok(EventSolarFlareInterference)
    "COOLANT_LEAK" -> Ok(EventCoolantLeak)
    "POWER_DISTRIBUTION_FLUCTUATION" -> Ok(EventPowerDistributionFluctuation)
    "MAGNETIC_FIELD_DISRUPTION" -> Ok(EventMagneticFieldDisruption)
    "HULL_MICROMETEORITE_STRIKES" -> Ok(EventHullMicrometeoriteStrikes)
    "STRUCTURAL_STRESS_FRACTURES" -> Ok(EventStructuralStressFractures)
    "CORROSIVE_MINERAL_CONTAMINATION" -> Ok(EventCorrosiveMineralContamination)
    "THERMAL_EXPANSION_MISMATCH" -> Ok(EventThermalExpansionMismatch)
    "VIBRATION_DAMAGE_FROM_DRILLING" -> Ok(EventVibrationDamageFromDrilling)
    "ELECTROMAGNETIC_FIELD_INTERFERENCE" ->
      Ok(EventElectromagneticFieldInterference)
    "IMPACT_WITH_EXTRACTED_DEBRIS" -> Ok(EventImpactWithExtractedDebris)
    "FUEL_EFFICIENCY_DEGRADATION" -> Ok(EventFuelEfficiencyDegradation)
    "COOLANT_SYSTEM_AGEING" -> Ok(EventCoolantSystemAgeing)
    "DUST_MICROABRASIONS" -> Ok(EventDustMicroabrasions)
    "THRUSTER_NOZZLE_WEAR" -> Ok(EventThrusterNozzleWear)
    "EXHAUST_PORT_CLOGGING" -> Ok(EventExhaustPortClogging)
    "BEARING_LUBRICATION_FADE" -> Ok(EventBearingLubricationFade)
    "SENSOR_CALIBRATION_DRIFT" -> Ok(EventSensorCalibrationDrift)
    "HULL_MICROMETEORITE_DAMAGE" -> Ok(EventHullMicrometeoriteDamage)
    "SPACE_DEBRIS_COLLISION" -> Ok(EventSpaceDebrisCollision)
    "THERMAL_STRESS" -> Ok(EventThermalStress)
    "VIBRATION_OVERLOAD" -> Ok(EventVibrationOverload)
    "PRESSURE_DIFFERENTIAL_STRESS" -> Ok(EventPressureDifferentialStress)
    "ELECTROMAGNETIC_SURGE_EFFECTS" -> Ok(EventElectromagneticSurgeEffects)
    "ATMOSPHERIC_ENTRY_HEAT" -> Ok(EventAtmosphericEntryHeat)
    _ -> Error(Nil)
  }
}

pub fn ship_condition_event_symbol_decoder() -> Decoder(
  ShipConditionEventSymbol,
) {
  use value <- decode.then(decode.string)
  case parse_ship_condition_event_symbol(value) {
    Ok(ship_condition_event_symbol) ->
      decode.success(ship_condition_event_symbol)
    Error(Nil) ->
      decode.failure(EventReactorOverload, "ShipConditionEventSymbol")
  }
}

pub fn ship_condition_event_symbol_to_string(
  ship_condition_event_symbol: ShipConditionEventSymbol,
) -> String {
  case ship_condition_event_symbol {
    EventReactorOverload -> "REACTOR_OVERLOAD"
    EventEnergySpikeFromMineral -> "ENERGY_SPIKE_FROM_MINERAL"
    EventSolarFlareInterference -> "SOLAR_FLARE_INTERFERENCE"
    EventCoolantLeak -> "COOLANT_LEAK"
    EventPowerDistributionFluctuation -> "POWER_DISTRIBUTION_FLUCTUATION"
    EventMagneticFieldDisruption -> "MAGNETIC_FIELD_DISRUPTION"
    EventHullMicrometeoriteStrikes -> "HULL_MICROMETEORITE_STRIKES"
    EventStructuralStressFractures -> "STRUCTURAL_STRESS_FRACTURES"
    EventCorrosiveMineralContamination -> "CORROSIVE_MINERAL_CONTAMINATION"
    EventThermalExpansionMismatch -> "THERMAL_EXPANSION_MISMATCH"
    EventVibrationDamageFromDrilling -> "VIBRATION_DAMAGE_FROM_DRILLING"
    EventElectromagneticFieldInterference ->
      "ELECTROMAGNETIC_FIELD_INTERFERENCE"
    EventImpactWithExtractedDebris -> "IMPACT_WITH_EXTRACTED_DEBRIS"
    EventFuelEfficiencyDegradation -> "FUEL_EFFICIENCY_DEGRADATION"
    EventCoolantSystemAgeing -> "COOLANT_SYSTEM_AGEING"
    EventDustMicroabrasions -> "DUST_MICROABRASIONS"
    EventThrusterNozzleWear -> "THRUSTER_NOZZLE_WEAR"
    EventExhaustPortClogging -> "EXHAUST_PORT_CLOGGING"
    EventBearingLubricationFade -> "BEARING_LUBRICATION_FADE"
    EventSensorCalibrationDrift -> "SENSOR_CALIBRATION_DRIFT"
    EventHullMicrometeoriteDamage -> "HULL_MICROMETEORITE_DAMAGE"
    EventSpaceDebrisCollision -> "SPACE_DEBRIS_COLLISION"
    EventThermalStress -> "THERMAL_STRESS"
    EventVibrationOverload -> "VIBRATION_OVERLOAD"
    EventPressureDifferentialStress -> "PRESSURE_DIFFERENTIAL_STRESS"
    EventElectromagneticSurgeEffects -> "ELECTROMAGNETIC_SURGE_EFFECTS"
    EventAtmosphericEntryHeat -> "ATMOSPHERIC_ENTRY_HEAT"
  }
}

pub fn ship_condition_event_symbol_to_json(
  ship_condition_event_symbol: ShipConditionEventSymbol,
) -> Json {
  json.string(ship_condition_event_symbol_to_string(ship_condition_event_symbol))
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

pub fn ship_modification_transaction_decoder() -> Decoder(
  ShipModificationTransaction,
) {
  use waypoint_symbol <- decode.field(
    "waypointSymbol",
    waypoint_symbol_decoder(),
  )
  use ship_symbol <- decode.field("shipSymbol", ship_symbol_decoder())
  use trade_symbol <- decode.field("tradeSymbol", trade_symbol_decoder())
  use total_price <- decode.field("totalPrice", decode.int)
  use timestamp <- decode.field("timestamp", timestamp_decoder())
  decode.success(ShipModificationTransaction(
    waypoint_symbol:,
    ship_symbol:,
    trade_symbol:,
    total_price:,
    timestamp:,
  ))
}

pub fn ship_modification_transaction_to_json(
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
    #("waypointSymbol", waypoint_symbol_to_json(waypoint_symbol)),
    #("shipSymbol", ship_symbol_to_json(ship_symbol)),
    #("tradeSymbol", trade_symbol_to_json(trade_symbol)),
    #("totalPrice", json.int(total_price)),
    #("timestamp", timestamp_to_json(timestamp)),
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

pub fn ship_scrap_transaction_decoder() -> Decoder(ShipScrapTransaction) {
  use waypoint_symbol <- decode.field(
    "waypointSymbol",
    waypoint_symbol_decoder(),
  )
  use ship_symbol <- decode.field("shipSymbol", ship_symbol_decoder())
  use total_price <- decode.field("totalPrice", decode.int)
  use timestamp <- decode.field("timestamp", timestamp_decoder())
  decode.success(ShipScrapTransaction(
    waypoint_symbol:,
    ship_symbol:,
    total_price:,
    timestamp:,
  ))
}

pub fn ship_scrap_transaction_to_json(
  ship_scrap_transaction: ShipScrapTransaction,
) -> Json {
  let ShipScrapTransaction(
    waypoint_symbol:,
    ship_symbol:,
    total_price:,
    timestamp:,
  ) = ship_scrap_transaction
  json.object([
    #("waypointSymbol", waypoint_symbol_to_json(waypoint_symbol)),
    #("shipSymbol", ship_symbol_to_json(ship_symbol)),
    #("totalPrice", json.int(total_price)),
    #("timestamp", timestamp_to_json(timestamp)),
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

pub fn ship_repair_transaction_decoder() -> Decoder(ShipRepairTransaction) {
  use waypoint_symbol <- decode.field(
    "waypointSymbol",
    waypoint_symbol_decoder(),
  )
  use ship_symbol <- decode.field("shipSymbol", ship_symbol_decoder())
  use total_price <- decode.field("totalPrice", decode.int)
  use timestamp <- decode.field("timestamp", timestamp_decoder())
  decode.success(ShipRepairTransaction(
    waypoint_symbol:,
    ship_symbol:,
    total_price:,
    timestamp:,
  ))
}

pub fn ship_repair_transaction_to_json(
  ship_repair_transaction: ShipRepairTransaction,
) -> Json {
  let ShipRepairTransaction(
    waypoint_symbol:,
    ship_symbol:,
    total_price:,
    timestamp:,
  ) = ship_repair_transaction
  json.object([
    #("waypointSymbol", waypoint_symbol_to_json(waypoint_symbol)),
    #("shipSymbol", ship_symbol_to_json(ship_symbol)),
    #("totalPrice", json.int(total_price)),
    #("timestamp", timestamp_to_json(timestamp)),
  ])
}

pub type ShipRefinementProduce {
  RefinementProduceIron
  RefinementProduceCopper
  RefinementProduceSilver
  RefinementProduceGold
  RefinementProduceAluminum
  RefinementProducePlatinum
  RefinementProduceUranite
  RefinementProduceMeritium
  RefinementProduceFuel
}

pub fn parse_ship_refinement_produce(
  value: String,
) -> Result(ShipRefinementProduce, Nil) {
  case value {
    "IRON" -> Ok(RefinementProduceIron)
    "COPPER" -> Ok(RefinementProduceCopper)
    "SILVER" -> Ok(RefinementProduceSilver)
    "GOLD" -> Ok(RefinementProduceGold)
    "ALUMINUM" -> Ok(RefinementProduceAluminum)
    "PLATINUM" -> Ok(RefinementProducePlatinum)
    "URANITE" -> Ok(RefinementProduceUranite)
    "MERITIUM" -> Ok(RefinementProduceMeritium)
    "FUEL" -> Ok(RefinementProduceFuel)
    _ -> Error(Nil)
  }
}

pub fn ship_refinement_produce_decoder() -> Decoder(ShipRefinementProduce) {
  use value <- decode.then(decode.string)
  case parse_ship_refinement_produce(value) {
    Ok(ship_refinement_produce) -> decode.success(ship_refinement_produce)
    Error(Nil) -> decode.failure(RefinementProduceIron, "ShipRefinementProduce")
  }
}

pub fn ship_refinement_produce_to_string(
  ship_refinement_produce: ShipRefinementProduce,
) -> String {
  case ship_refinement_produce {
    RefinementProduceIron -> "IRON"
    RefinementProduceCopper -> "COPPER"
    RefinementProduceSilver -> "SILVER"
    RefinementProduceGold -> "GOLD"
    RefinementProduceAluminum -> "ALUMINUM"
    RefinementProducePlatinum -> "PLATINUM"
    RefinementProduceUranite -> "URANITE"
    RefinementProduceMeritium -> "MERITIUM"
    RefinementProduceFuel -> "FUEL"
  }
}

pub fn ship_refinement_produce_to_json(
  ship_refinement_produce: ShipRefinementProduce,
) -> Json {
  json.string(ship_refinement_produce_to_string(ship_refinement_produce))
}

pub type ShipRefinementYield {
  ShipRefinementYield(trade_symbol: TradeSymbol, units: Int)
}

pub fn ship_refinement_yield_decoder() -> Decoder(ShipRefinementYield) {
  use trade_symbol <- decode.field("tradeSymbol", trade_symbol_decoder())
  use units <- decode.field("units", decode.int)
  decode.success(ShipRefinementYield(trade_symbol:, units:))
}

pub fn ship_refinement_yield_to_json(
  ship_refinement_yield: ShipRefinementYield,
) -> Json {
  let ShipRefinementYield(trade_symbol:, units:) = ship_refinement_yield
  json.object([
    #("tradeSymbol", trade_symbol_to_json(trade_symbol)),
    #("units", json.int(units)),
  ])
}

pub type Siphon {
  Siphon(ship_symbol: ShipSymbol, yield: SiphonYield)
}

pub fn siphon_decoder() -> Decoder(Siphon) {
  use ship_symbol <- decode.field("shipSymbol", ship_symbol_decoder())
  use yield <- decode.field("yield", siphon_yield_decoder())
  decode.success(Siphon(ship_symbol:, yield:))
}

pub fn siphon_to_json(siphon: Siphon) -> Json {
  let Siphon(ship_symbol:, yield:) = siphon
  json.object([
    #("shipSymbol", ship_symbol_to_json(ship_symbol)),
    #("yield", siphon_yield_to_json(yield)),
  ])
}

pub type SiphonYield {
  SiphonYield(symbol: TradeSymbol, units: Int)
}

pub fn siphon_yield_decoder() -> Decoder(SiphonYield) {
  use symbol <- decode.field("symbol", trade_symbol_decoder())
  use units <- decode.field("units", decode.int)
  decode.success(SiphonYield(symbol:, units:))
}

pub fn siphon_yield_to_json(siphon_yield: SiphonYield) -> Json {
  let SiphonYield(symbol:, units:) = siphon_yield
  json.object([
    #("symbol", trade_symbol_to_json(symbol)),
    #("units", json.int(units)),
  ])
}

pub type Extraction {
  Extraction(ship_symbol: ShipSymbol, yield: ExtractionYield)
}

pub fn extraction_decoder() -> Decoder(Extraction) {
  use ship_symbol <- decode.field("shipSymbol", ship_symbol_decoder())
  use yield <- decode.field("yield", extraction_yield_decoder())
  decode.success(Extraction(ship_symbol:, yield:))
}

pub fn extraction_to_json(extraction: Extraction) -> Json {
  let Extraction(ship_symbol:, yield:) = extraction
  json.object([
    #("shipSymbol", ship_symbol_to_json(ship_symbol)),
    #("yield", extraction_yield_to_json(yield)),
  ])
}

pub type ExtractionYield {
  ExtractionYield(symbol: TradeSymbol, units: Int)
}

pub fn extraction_yield_decoder() -> Decoder(ExtractionYield) {
  use symbol <- decode.field("symbol", trade_symbol_decoder())
  use units <- decode.field("units", decode.int)
  decode.success(ExtractionYield(symbol:, units:))
}

pub fn extraction_yield_to_json(extraction_yield: ExtractionYield) -> Json {
  let ExtractionYield(symbol:, units:) = extraction_yield
  json.object([
    #("symbol", trade_symbol_to_json(symbol)),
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
  use symbol <- decode.field("symbol", waypoint_symbol_decoder())
  use deposits <- decode.field(
    "deposits",
    decode.list(survey_deposit_decoder()),
  )
  use expiration <- decode.field("expiration", timestamp_decoder())
  use size <- decode.field("size", survey_size_decoder())
  decode.success(Survey(signature:, symbol:, deposits:, expiration:, size:))
}

pub fn survey_to_json(survey: Survey) -> Json {
  let Survey(signature:, symbol:, deposits:, expiration:, size:) = survey
  json.object([
    #("signature", survey_signature_to_json(signature)),
    #("symbol", waypoint_symbol_to_json(symbol)),
    #("deposits", json.array(deposits, survey_deposit_to_json)),
    #("expiration", timestamp_to_json(expiration)),
    #("size", survey_size_to_json(size)),
  ])
}

pub opaque type SurveySignature {
  SurveySignature(signature: String)
}

pub fn parse_survey_signature(value: String) -> Result(SurveySignature, Nil) {
  parse_identifier(SurveySignature, value)
}

pub fn survey_signature_decoder() -> Decoder(SurveySignature) {
  identifier_decoder(SurveySignature, "SurveySignature")
}

pub fn survey_signature_to_string(survey_signature: SurveySignature) -> String {
  survey_signature.signature
}

pub fn survey_signature_to_json(survey_signature: SurveySignature) -> Json {
  json.string(survey_signature_to_string(survey_signature))
}

pub type SurveyDeposit {
  SurveyDeposit(symbol: TradeSymbol)
}

pub fn survey_deposit_decoder() -> Decoder(SurveyDeposit) {
  use symbol <- decode.field("symbol", trade_symbol_decoder())
  decode.success(SurveyDeposit(symbol:))
}

pub fn survey_deposit_to_json(survey_deposit: SurveyDeposit) -> Json {
  let SurveyDeposit(symbol:) = survey_deposit
  json.object([
    #("symbol", trade_symbol_to_json(symbol)),
  ])
}

pub type SurveySize {
  SurveySizeSmall
  SurveySizeModerate
  SurveySizeLarge
}

pub fn parse_survey_size(value: String) -> Result(SurveySize, Nil) {
  case value {
    "SMALL" -> Ok(SurveySizeSmall)
    "MODERATE" -> Ok(SurveySizeModerate)
    "LARGE" -> Ok(SurveySizeLarge)
    _ -> Error(Nil)
  }
}

pub fn survey_size_decoder() -> Decoder(SurveySize) {
  use value <- decode.then(decode.string)
  case parse_survey_size(value) {
    Ok(survey_size) -> decode.success(survey_size)
    Error(Nil) -> decode.failure(SurveySizeSmall, "SurveySize")
  }
}

pub fn survey_size_to_string(survey_size: SurveySize) -> String {
  case survey_size {
    SurveySizeSmall -> "SMALL"
    SurveySizeModerate -> "MODERATE"
    SurveySizeLarge -> "LARGE"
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

pub fn ship_cooldown_decoder() -> Decoder(ShipCooldown) {
  use ship_symbol <- decode.field("shipSymbol", ship_symbol_decoder())
  use total_seconds <- decode.field("totalSeconds", decode.int)
  use remaining_seconds <- decode.field("remainingSeconds", decode.int)
  use expiration <- decode.optional_field(
    "expiration",
    option.None,
    decode.optional(timestamp_decoder()),
  )
  decode.success(ShipCooldown(
    ship_symbol:,
    total_seconds:,
    remaining_seconds:,
    expiration:,
  ))
}

pub fn ship_cooldown_to_json(ship_cooldown: ShipCooldown) -> Json {
  let ShipCooldown(
    ship_symbol:,
    total_seconds:,
    remaining_seconds:,
    expiration:,
  ) = ship_cooldown
  json.object([
    #("shipSymbol", ship_symbol_to_json(ship_symbol)),
    #("totalSeconds", json.int(total_seconds)),
    #("remainingSeconds", json.int(remaining_seconds)),
    #("expiration", json.nullable(expiration, timestamp_to_json)),
  ])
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

pub fn system_decoder() -> Decoder(System) {
  use constellation <- decode.optional_field(
    "constellation",
    option.None,
    decode.optional(constellation_symbol_decoder()),
  )
  use symbol <- decode.field("symbol", system_symbol_decoder())
  use sector_symbol <- decode.field("sectorSymbol", sector_symbol_decoder())
  use type_ <- decode.field("type", system_type_decoder())
  use x <- decode.field("x", decode.int)
  use y <- decode.field("y", decode.int)
  use waypoints <- decode.field(
    "waypoints",
    decode.list(system_waypoint_decoder()),
  )
  use factions <- decode.field(
    "factions",
    decode.list(system_faction_decoder()),
  )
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

pub fn system_to_json(system: System) -> Json {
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
    #("symbol", system_symbol_to_json(symbol)),
    #("sectorSymbol", sector_symbol_to_json(sector_symbol)),
    #("type", system_type_to_json(type_)),
    #("x", json.int(x)),
    #("y", json.int(y)),
    #("waypoints", json.array(waypoints, system_waypoint_to_json)),
    #("factions", json.array(factions, system_faction_to_json)),
    #("name", json.nullable(name, json.string)),
  ])
}

pub opaque type SystemSymbol {
  SystemSymbol(symbol: String)
}

pub fn parse_system_symbol(value: String) -> Result(SystemSymbol, Nil) {
  parse_identifier(SystemSymbol, value)
}

pub fn system_symbol_decoder() -> Decoder(SystemSymbol) {
  identifier_decoder(SystemSymbol, "SystemSymbol")
}

pub fn system_symbol_to_string(system_symbol: SystemSymbol) -> String {
  system_symbol.symbol
}

pub fn system_symbol_to_json(system_symbol: SystemSymbol) -> Json {
  json.string(system_symbol_to_string(system_symbol))
}

pub opaque type ConstellationSymbol {
  ConstellationSymbol(symbol: String)
}

pub fn parse_constellation_symbol(
  value: String,
) -> Result(ConstellationSymbol, Nil) {
  parse_identifier(ConstellationSymbol, value)
}

pub fn constellation_symbol_decoder() -> Decoder(ConstellationSymbol) {
  identifier_decoder(ConstellationSymbol, "ConstellationSymbol")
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
  parse_identifier(SectorSymbol, value)
}

pub fn sector_symbol_decoder() -> Decoder(SectorSymbol) {
  identifier_decoder(SectorSymbol, "SectorSymbol")
}

pub fn sector_symbol_to_string(sector_symbol: SectorSymbol) -> String {
  sector_symbol.symbol
}

pub fn sector_symbol_to_json(sector_symbol: SectorSymbol) -> Json {
  json.string(sector_symbol_to_string(sector_symbol))
}

pub type SystemType {
  SystemNeutronStar
  SystemRedStar
  SystemOrangeStar
  SystemBlueStar
  SystemYoungStar
  SystemWhiteDwarf
  SystemBlackHole
  SystemHypergiant
  SystemNebula
  SystemUnstable
}

pub fn parse_system_type(value: String) -> Result(SystemType, Nil) {
  case value {
    "NEUTRON_STAR" -> Ok(SystemNeutronStar)
    "RED_STAR" -> Ok(SystemRedStar)
    "ORANGE_STAR" -> Ok(SystemOrangeStar)
    "BLUE_STAR" -> Ok(SystemBlueStar)
    "YOUNG_STAR" -> Ok(SystemYoungStar)
    "WHITE_DWARF" -> Ok(SystemWhiteDwarf)
    "BLACK_HOLE" -> Ok(SystemBlackHole)
    "HYPERGIANT" -> Ok(SystemHypergiant)
    "NEBULA" -> Ok(SystemNebula)
    "UNSTABLE" -> Ok(SystemUnstable)
    _ -> Error(Nil)
  }
}

pub fn system_type_decoder() -> Decoder(SystemType) {
  use value <- decode.then(decode.string)
  case parse_system_type(value) {
    Ok(system_type) -> decode.success(system_type)
    Error(Nil) -> decode.failure(SystemNeutronStar, "SystemType")
  }
}

pub fn system_type_to_string(system_type: SystemType) -> String {
  case system_type {
    SystemNeutronStar -> "NEUTRON_STAR"
    SystemRedStar -> "RED_STAR"
    SystemOrangeStar -> "ORANGE_STAR"
    SystemBlueStar -> "BLUE_STAR"
    SystemYoungStar -> "YOUNG_STAR"
    SystemWhiteDwarf -> "WHITE_DWARF"
    SystemBlackHole -> "BLACK_HOLE"
    SystemHypergiant -> "HYPERGIANT"
    SystemNebula -> "NEBULA"
    SystemUnstable -> "UNSTABLE"
  }
}

pub fn system_type_to_json(system_type: SystemType) -> Json {
  json.string(system_type_to_string(system_type))
}

pub type SystemFaction {
  SystemFaction(symbol: FactionSymbol)
}

pub fn system_faction_decoder() -> Decoder(SystemFaction) {
  use symbol <- decode.field("symbol", faction_symbol_decoder())
  decode.success(SystemFaction(symbol:))
}

pub fn system_faction_to_json(system_faction: SystemFaction) -> Json {
  let SystemFaction(symbol:) = system_faction
  json.object([
    #("symbol", faction_symbol_to_json(symbol)),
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

pub fn system_waypoint_decoder() -> Decoder(SystemWaypoint) {
  use symbol <- decode.field("symbol", waypoint_symbol_decoder())
  use type_ <- decode.field("type", waypoint_type_decoder())
  use x <- decode.field("x", decode.int)
  use y <- decode.field("y", decode.int)
  use orbitals <- decode.field(
    "orbitals",
    decode.list(waypoint_orbital_decoder()),
  )
  use orbits <- decode.optional_field(
    "orbits",
    option.None,
    decode.optional(waypoint_symbol_decoder()),
  )
  decode.success(SystemWaypoint(symbol:, type_:, x:, y:, orbitals:, orbits:))
}

pub fn system_waypoint_to_json(system_waypoint: SystemWaypoint) -> Json {
  let SystemWaypoint(symbol:, type_:, x:, y:, orbitals:, orbits:) =
    system_waypoint
  json.object([
    #("symbol", waypoint_symbol_to_json(symbol)),
    #("type", waypoint_type_to_json(type_)),
    #("x", json.int(x)),
    #("y", json.int(y)),
    #("orbitals", json.array(orbitals, waypoint_orbital_to_json)),
    #("orbits", json.nullable(orbits, waypoint_symbol_to_json)),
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

pub fn scanned_system_decoder() -> Decoder(ScannedSystem) {
  use symbol <- decode.field("symbol", system_symbol_decoder())
  use sector_symbol <- decode.field("sectorSymbol", sector_symbol_decoder())
  use type_ <- decode.field("type", system_type_decoder())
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

pub fn scanned_system_to_json(scanned_system: ScannedSystem) -> Json {
  let ScannedSystem(symbol:, sector_symbol:, type_:, x:, y:, distance:) =
    scanned_system
  json.object([
    #("symbol", system_symbol_to_json(symbol)),
    #("sectorSymbol", sector_symbol_to_json(sector_symbol)),
    #("type", system_type_to_json(type_)),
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
  use ship_types <- decode.field("shipTypes", decode.list(ship_type_decoder()))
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

pub fn shipyard_to_json(shipyard: Shipyard) -> Json {
  let Shipyard(symbol:, ship_types:, transactions:, ships:, modifications_fee:) =
    shipyard
  json.object([
    #("symbol", shipyard_symbol_to_json(symbol)),
    #("shipTypes", json.array(ship_types, ship_type_to_json)),
    #(
      "transactions",
      json.nullable(transactions, json.array(_, shipyard_transaction_to_json)),
    ),
    #("ships", json.nullable(ships, json.array(_, shipyard_ship_to_json))),
    #("modificationsFee", json.int(modifications_fee)),
  ])
}

pub opaque type ShipyardSymbol {
  ShipyardSymbol(symbol: String)
}

pub fn parse_shipyard_symbol(value: String) -> Result(ShipyardSymbol, Nil) {
  parse_identifier(ShipyardSymbol, value)
}

pub fn shipyard_symbol_decoder() -> Decoder(ShipyardSymbol) {
  identifier_decoder(ShipyardSymbol, "ShipyardSymbol")
}

pub fn shipyard_symbol_to_string(shipyard_symbol: ShipyardSymbol) -> String {
  shipyard_symbol.symbol
}

pub fn shipyard_symbol_to_json(shipyard_symbol: ShipyardSymbol) -> Json {
  json.string(shipyard_symbol_to_string(shipyard_symbol))
}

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
    waypoint_symbol_decoder(),
  )
  use ship_type <- decode.field("shipType", ship_type_decoder())
  use price <- decode.field("price", decode.int)
  use agent_symbol <- decode.field("agentSymbol", agent_symbol_decoder())
  use timestamp <- decode.field("timestamp", timestamp_decoder())
  decode.success(ShipyardTransaction(
    waypoint_symbol:,
    ship_type:,
    price:,
    agent_symbol:,
    timestamp:,
  ))
}

pub fn shipyard_transaction_to_json(
  shipyard_transaction: ShipyardTransaction,
) -> Json {
  let ShipyardTransaction(
    waypoint_symbol:,
    ship_type:,
    price:,
    agent_symbol:,
    timestamp:,
  ) = shipyard_transaction
  json.object([
    #("waypointSymbol", waypoint_symbol_to_json(waypoint_symbol)),
    #("shipType", ship_type_to_json(ship_type)),
    #("price", json.int(price)),
    #("agentSymbol", agent_symbol_to_json(agent_symbol)),
    #("timestamp", timestamp_to_json(timestamp)),
  ])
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
  use type_ <- decode.field("type", ship_type_decoder())
  use name <- decode.field("name", decode.string)
  use description <- decode.field("description", decode.string)
  use activity <- decode.optional_field(
    "activity",
    option.None,
    decode.optional(activity_level_decoder()),
  )
  use supply <- decode.field("supply", supply_level_decoder())
  use purchase_price <- decode.field("purchasePrice", decode.int)
  use frame <- decode.field("frame", ship_frame_decoder())
  use reactor <- decode.field("reactor", ship_reactor_decoder())
  use engine <- decode.field("engine", ship_engine_decoder())
  use modules <- decode.field("modules", decode.list(ship_module_decoder()))
  use mounts <- decode.field("mounts", decode.list(ship_mount_decoder()))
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

pub fn shipyard_ship_to_json(shipyard_ship: ShipyardShip) -> Json {
  let ShipyardShip(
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
  ) = shipyard_ship
  json.object([
    #("type", ship_type_to_json(type_)),
    #("name", json.string(name)),
    #("description", json.string(description)),
    #("activity", json.nullable(activity, activity_level_to_json)),
    #("supply", supply_level_to_json(supply)),
    #("purchasePrice", json.int(purchase_price)),
    #("frame", ship_frame_to_json(frame)),
    #("reactor", ship_reactor_to_json(reactor)),
    #("engine", ship_engine_to_json(engine)),
    #("modules", json.array(modules, ship_module_to_json)),
    #("mounts", json.array(mounts, ship_mount_to_json)),
    #("crew", shipyard_ship_crew_to_json(crew)),
  ])
}

pub type ShipyardShipCrew {
  ShipyardShipCrew(required: Int, capacity: Int)
}

pub fn shipyard_ship_crew_decoder() -> Decoder(ShipyardShipCrew) {
  use required <- decode.field("required", decode.int)
  use capacity <- decode.field("capacity", decode.int)
  decode.success(ShipyardShipCrew(required:, capacity:))
}

pub fn shipyard_ship_crew_to_json(shipyard_ship_crew: ShipyardShipCrew) -> Json {
  let ShipyardShipCrew(required:, capacity:) = shipyard_ship_crew
  json.object([
    #("required", json.int(required)),
    #("capacity", json.int(capacity)),
  ])
}

pub type JumpGate {
  JumpGate(symbol: WaypointSymbol, connections: List(WaypointSymbol))
}

pub fn jump_gate_decoder() -> Decoder(JumpGate) {
  use symbol <- decode.field("symbol", waypoint_symbol_decoder())
  use connections <- decode.field(
    "connections",
    decode.list(waypoint_symbol_decoder()),
  )
  decode.success(JumpGate(symbol:, connections:))
}

pub fn jump_gate_to_json(jump_gate: JumpGate) -> Json {
  let JumpGate(symbol:, connections:) = jump_gate
  json.object([
    #("symbol", waypoint_symbol_to_json(symbol)),
    #("connections", json.array(connections, waypoint_symbol_to_json)),
  ])
}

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
    chart: Option(Chart),
    is_under_construction: Bool,
  )
}

pub fn waypoint_decoder() -> Decoder(Waypoint) {
  use symbol <- decode.field("symbol", waypoint_symbol_decoder())
  use type_ <- decode.field("type", waypoint_type_decoder())
  use system_symbol <- decode.field("systemSymbol", system_symbol_decoder())
  use x <- decode.field("x", decode.int)
  use y <- decode.field("y", decode.int)
  use orbitals <- decode.field(
    "orbitals",
    decode.list(waypoint_orbital_decoder()),
  )
  use orbits <- decode.optional_field(
    "orbits",
    option.None,
    decode.optional(waypoint_symbol_decoder()),
  )
  use chart <- decode.optional_field(
    "chart",
    option.None,
    decode.optional(chart_decoder()),
  )
  use faction <- decode.optional_field(
    "faction",
    option.None,
    decode.optional(waypoint_faction_decoder()),
  )
  use traits <- decode.field("traits", decode.list(waypoint_trait_decoder()))
  use modifiers <- decode.optional_field(
    "modifiers",
    option.None,
    decode.optional(decode.list(waypoint_modifier_decoder())),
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

pub fn waypoint_to_json(waypoint: Waypoint) -> Json {
  let Waypoint(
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
  ) = waypoint
  json.object([
    #("symbol", waypoint_symbol_to_json(symbol)),
    #("type", waypoint_type_to_json(type_)),
    #("systemSymbol", system_symbol_to_json(system_symbol)),
    #("x", json.int(x)),
    #("y", json.int(y)),
    #("orbitals", json.array(orbitals, waypoint_orbital_to_json)),
    #("orbits", json.nullable(orbits, waypoint_symbol_to_json)),
    #("faction", json.nullable(faction, waypoint_faction_to_json)),
    #("traits", json.array(traits, waypoint_trait_to_json)),
    #(
      "modifiers",
      json.nullable(modifiers, json.array(_, waypoint_modifier_to_json)),
    ),
    #("chart", json.nullable(chart, chart_to_json)),
    #("isUnderConstruction", json.bool(is_under_construction)),
  ])
}

pub opaque type WaypointSymbol {
  WaypointSymbol(symbol: String)
}

pub fn parse_waypoint_symbol(value: String) -> Result(WaypointSymbol, Nil) {
  parse_identifier(WaypointSymbol, value)
}

pub fn waypoint_symbol_decoder() -> Decoder(WaypointSymbol) {
  identifier_decoder(WaypointSymbol, "WaypointSymbol")
}

pub fn waypoint_symbol_to_string(waypoint_symbol: WaypointSymbol) -> String {
  waypoint_symbol.symbol
}

pub fn waypoint_symbol_to_json(waypoint_symbol: WaypointSymbol) -> Json {
  json.string(waypoint_symbol_to_string(waypoint_symbol))
}

pub type WaypointType {
  WaypointPlanet
  WaypointGasGiant
  WaypointMoon
  WaypointOrbitalStation
  WaypointJumpGate
  WaypointAsteroidField
  WaypointAsteroid
  WaypointEngineeredAsteroid
  WaypointAsteroidBase
  WaypointNebula
  WaypointDebrisField
  WaypointGravityWell
  WaypointArtificialGravityWell
  WaypointFuelStation
}

pub fn parse_waypoint_type(value: String) -> Result(WaypointType, Nil) {
  case value {
    "PLANET" -> Ok(WaypointPlanet)
    "GAS_GIANT" -> Ok(WaypointGasGiant)
    "MOON" -> Ok(WaypointMoon)
    "ORBITAL_STATION" -> Ok(WaypointOrbitalStation)
    "JUMP_GATE" -> Ok(WaypointJumpGate)
    "ASTEROID_FIELD" -> Ok(WaypointAsteroidField)
    "ASTEROID" -> Ok(WaypointAsteroid)
    "ENGINEERED_ASTEROID" -> Ok(WaypointEngineeredAsteroid)
    "ASTEROID_BASE" -> Ok(WaypointAsteroidBase)
    "NEBULA" -> Ok(WaypointNebula)
    "DEBRIS_FIELD" -> Ok(WaypointDebrisField)
    "GRAVITY_WELL" -> Ok(WaypointGravityWell)
    "ARTIFICIAL_GRAVITY_WELL" -> Ok(WaypointArtificialGravityWell)
    "FUEL_STATION" -> Ok(WaypointFuelStation)
    _ -> Error(Nil)
  }
}

pub fn waypoint_type_decoder() -> Decoder(WaypointType) {
  use value <- decode.then(decode.string)
  case parse_waypoint_type(value) {
    Ok(waypoint_type) -> decode.success(waypoint_type)
    Error(Nil) -> decode.failure(WaypointPlanet, "WaypointType")
  }
}

pub fn waypoint_type_to_string(waypoint_type: WaypointType) -> String {
  case waypoint_type {
    WaypointPlanet -> "PLANET"
    WaypointGasGiant -> "GAS_GIANT"
    WaypointMoon -> "MOON"
    WaypointOrbitalStation -> "ORBITAL_STATION"
    WaypointJumpGate -> "JUMP_GATE"
    WaypointAsteroidField -> "ASTEROID_FIELD"
    WaypointAsteroid -> "ASTEROID"
    WaypointEngineeredAsteroid -> "ENGINEERED_ASTEROID"
    WaypointAsteroidBase -> "ASTEROID_BASE"
    WaypointNebula -> "NEBULA"
    WaypointDebrisField -> "DEBRIS_FIELD"
    WaypointGravityWell -> "GRAVITY_WELL"
    WaypointArtificialGravityWell -> "ARTIFICIAL_GRAVITY_WELL"
    WaypointFuelStation -> "FUEL_STATION"
  }
}

pub fn waypoint_type_to_json(waypoint_type: WaypointType) -> Json {
  json.string(waypoint_type_to_string(waypoint_type))
}

pub type WaypointFaction {
  WaypointFaction(symbol: FactionSymbol)
}

pub fn waypoint_faction_decoder() -> Decoder(WaypointFaction) {
  use symbol <- decode.field("symbol", faction_symbol_decoder())
  decode.success(WaypointFaction(symbol:))
}

pub fn waypoint_faction_to_json(waypoint_faction: WaypointFaction) -> Json {
  let WaypointFaction(symbol:) = waypoint_faction
  json.object([
    #("symbol", faction_symbol_to_json(symbol)),
  ])
}

pub type WaypointTrait {
  WaypointTrait(symbol: WaypointTraitSymbol, name: String, description: String)
}

pub fn waypoint_trait_decoder() -> Decoder(WaypointTrait) {
  use symbol <- decode.field("symbol", waypoint_trait_symbol_decoder())
  use name <- decode.field("name", decode.string)
  use description <- decode.field("description", decode.string)
  decode.success(WaypointTrait(symbol:, name:, description:))
}

pub fn waypoint_trait_to_json(waypoint_trait: WaypointTrait) -> Json {
  let WaypointTrait(symbol:, name:, description:) = waypoint_trait
  json.object([
    #("symbol", waypoint_trait_symbol_to_json(symbol)),
    #("name", json.string(name)),
    #("description", json.string(description)),
  ])
}

pub type WaypointTraitSymbol {
  WaypointTraitUncharted
  WaypointTraitUnderConstruction
  WaypointTraitMarketplace
  WaypointTraitShipyard
  WaypointTraitOutpost
  WaypointTraitScatteredSettlements
  WaypointTraitSprawlingCities
  WaypointTraitMegaStructures
  WaypointTraitPirateBase
  WaypointTraitOvercrowded
  WaypointTraitHighTech
  WaypointTraitCorrupt
  WaypointTraitBureaucratic
  WaypointTraitTradingHub
  WaypointTraitIndustrial
  WaypointTraitBlackMarket
  WaypointTraitResearchFacility
  WaypointTraitMilitaryBase
  WaypointTraitSurveillanceOutpost
  WaypointTraitExplorationOutpost
  WaypointTraitMineralDeposits
  WaypointTraitCommonMetalDeposits
  WaypointTraitPreciousMetalDeposits
  WaypointTraitRareMetalDeposits
  WaypointTraitMethanePools
  WaypointTraitIceCrystals
  WaypointTraitExplosiveGases
  WaypointTraitStrongMagnetosphere
  WaypointTraitVibrantAuroras
  WaypointTraitSaltFlats
  WaypointTraitCanyons
  WaypointTraitPerpetualDaylight
  WaypointTraitPerpetualOvercast
  WaypointTraitDrySeabeds
  WaypointTraitMagmaSeas
  WaypointTraitSupervolcanoes
  WaypointTraitAshClouds
  WaypointTraitVastRuins
  WaypointTraitMutatedFlora
  WaypointTraitTerraformed
  WaypointTraitExtremeTemperatures
  WaypointTraitExtremePressure
  WaypointTraitDiverseLife
  WaypointTraitScarceLife
  WaypointTraitFossils
  WaypointTraitWeakGravity
  WaypointTraitStrongGravity
  WaypointTraitCrushingGravity
  WaypointTraitToxicAtmosphere
  WaypointTraitCorrosiveAtmosphere
  WaypointTraitBreathableAtmosphere
  WaypointTraitThinAtmosphere
  WaypointTraitJovian
  WaypointTraitRocky
  WaypointTraitVolcanic
  WaypointTraitFrozen
  WaypointTraitSwamp
  WaypointTraitBarren
  WaypointTraitTemperate
  WaypointTraitJungle
  WaypointTraitOcean
  WaypointTraitRadioactive
  WaypointTraitMicroGravityAnomalies
  WaypointTraitDebrisCluster
  WaypointTraitDeepCraters
  WaypointTraitShallowCraters
  WaypointTraitUnstableComposition
  WaypointTraitHollowedInterior
  WaypointTraitStripped
}

pub fn parse_waypoint_trait_symbol(
  value: String,
) -> Result(WaypointTraitSymbol, Nil) {
  case value {
    "UNCHARTED" -> Ok(WaypointTraitUncharted)
    "UNDER_CONSTRUCTION" -> Ok(WaypointTraitUnderConstruction)
    "MARKETPLACE" -> Ok(WaypointTraitMarketplace)
    "SHIPYARD" -> Ok(WaypointTraitShipyard)
    "OUTPOST" -> Ok(WaypointTraitOutpost)
    "SCATTERED_SETTLEMENTS" -> Ok(WaypointTraitScatteredSettlements)
    "SPRAWLING_CITIES" -> Ok(WaypointTraitSprawlingCities)
    "MEGA_STRUCTURES" -> Ok(WaypointTraitMegaStructures)
    "PIRATE_BASE" -> Ok(WaypointTraitPirateBase)
    "OVERCROWDED" -> Ok(WaypointTraitOvercrowded)
    "HIGH_TECH" -> Ok(WaypointTraitHighTech)
    "CORRUPT" -> Ok(WaypointTraitCorrupt)
    "BUREAUCRATIC" -> Ok(WaypointTraitBureaucratic)
    "TRADING_HUB" -> Ok(WaypointTraitTradingHub)
    "INDUSTRIAL" -> Ok(WaypointTraitIndustrial)
    "BLACK_MARKET" -> Ok(WaypointTraitBlackMarket)
    "RESEARCH_FACILITY" -> Ok(WaypointTraitResearchFacility)
    "MILITARY_BASE" -> Ok(WaypointTraitMilitaryBase)
    "SURVEILLANCE_OUTPOST" -> Ok(WaypointTraitSurveillanceOutpost)
    "EXPLORATION_OUTPOST" -> Ok(WaypointTraitExplorationOutpost)
    "MINERAL_DEPOSITS" -> Ok(WaypointTraitMineralDeposits)
    "COMMON_METAL_DEPOSITS" -> Ok(WaypointTraitCommonMetalDeposits)
    "PRECIOUS_METAL_DEPOSITS" -> Ok(WaypointTraitPreciousMetalDeposits)
    "RARE_METAL_DEPOSITS" -> Ok(WaypointTraitRareMetalDeposits)
    "METHANE_POOLS" -> Ok(WaypointTraitMethanePools)
    "ICE_CRYSTALS" -> Ok(WaypointTraitIceCrystals)
    "EXPLOSIVE_GASES" -> Ok(WaypointTraitExplosiveGases)
    "STRONG_MAGNETOSPHERE" -> Ok(WaypointTraitStrongMagnetosphere)
    "VIBRANT_AURORAS" -> Ok(WaypointTraitVibrantAuroras)
    "SALT_FLATS" -> Ok(WaypointTraitSaltFlats)
    "CANYONS" -> Ok(WaypointTraitCanyons)
    "PERPETUAL_DAYLIGHT" -> Ok(WaypointTraitPerpetualDaylight)
    "PERPETUAL_OVERCAST" -> Ok(WaypointTraitPerpetualOvercast)
    "DRY_SEABEDS" -> Ok(WaypointTraitDrySeabeds)
    "MAGMA_SEAS" -> Ok(WaypointTraitMagmaSeas)
    "SUPERVOLCANOES" -> Ok(WaypointTraitSupervolcanoes)
    "ASH_CLOUDS" -> Ok(WaypointTraitAshClouds)
    "VAST_RUINS" -> Ok(WaypointTraitVastRuins)
    "MUTATED_FLORA" -> Ok(WaypointTraitMutatedFlora)
    "TERRAFORMED" -> Ok(WaypointTraitTerraformed)
    "EXTREME_TEMPERATURES" -> Ok(WaypointTraitExtremeTemperatures)
    "EXTREME_PRESSURE" -> Ok(WaypointTraitExtremePressure)
    "DIVERSE_LIFE" -> Ok(WaypointTraitDiverseLife)
    "SCARCE_LIFE" -> Ok(WaypointTraitScarceLife)
    "FOSSILS" -> Ok(WaypointTraitFossils)
    "WEAK_GRAVITY" -> Ok(WaypointTraitWeakGravity)
    "STRONG_GRAVITY" -> Ok(WaypointTraitStrongGravity)
    "CRUSHING_GRAVITY" -> Ok(WaypointTraitCrushingGravity)
    "TOXIC_ATMOSPHERE" -> Ok(WaypointTraitToxicAtmosphere)
    "CORROSIVE_ATMOSPHERE" -> Ok(WaypointTraitCorrosiveAtmosphere)
    "BREATHABLE_ATMOSPHERE" -> Ok(WaypointTraitBreathableAtmosphere)
    "THIN_ATMOSPHERE" -> Ok(WaypointTraitThinAtmosphere)
    "JOVIAN" -> Ok(WaypointTraitJovian)
    "ROCKY" -> Ok(WaypointTraitRocky)
    "VOLCANIC" -> Ok(WaypointTraitVolcanic)
    "FROZEN" -> Ok(WaypointTraitFrozen)
    "SWAMP" -> Ok(WaypointTraitSwamp)
    "BARREN" -> Ok(WaypointTraitBarren)
    "TEMPERATE" -> Ok(WaypointTraitTemperate)
    "JUNGLE" -> Ok(WaypointTraitJungle)
    "OCEAN" -> Ok(WaypointTraitOcean)
    "RADIOACTIVE" -> Ok(WaypointTraitRadioactive)
    "MICRO_GRAVITY_ANOMALIES" -> Ok(WaypointTraitMicroGravityAnomalies)
    "DEBRIS_CLUSTER" -> Ok(WaypointTraitDebrisCluster)
    "DEEP_CRATERS" -> Ok(WaypointTraitDeepCraters)
    "SHALLOW_CRATERS" -> Ok(WaypointTraitShallowCraters)
    "UNSTABLE_COMPOSITION" -> Ok(WaypointTraitUnstableComposition)
    "HOLLOWED_INTERIOR" -> Ok(WaypointTraitHollowedInterior)
    "STRIPPED" -> Ok(WaypointTraitStripped)
    _ -> Error(Nil)
  }
}

pub fn waypoint_trait_symbol_decoder() -> Decoder(WaypointTraitSymbol) {
  use value <- decode.then(decode.string)
  case parse_waypoint_trait_symbol(value) {
    Ok(waypoint_trait_symbol) -> decode.success(waypoint_trait_symbol)
    Error(Nil) -> decode.failure(WaypointTraitUncharted, "WaypointTraitSymbol")
  }
}

pub fn waypoint_trait_symbol_to_string(
  waypoint_trait_symbol: WaypointTraitSymbol,
) -> String {
  case waypoint_trait_symbol {
    WaypointTraitUncharted -> "UNCHARTED"
    WaypointTraitUnderConstruction -> "UNDER_CONSTRUCTION"
    WaypointTraitMarketplace -> "MARKETPLACE"
    WaypointTraitShipyard -> "SHIPYARD"
    WaypointTraitOutpost -> "OUTPOST"
    WaypointTraitScatteredSettlements -> "SCATTERED_SETTLEMENTS"
    WaypointTraitSprawlingCities -> "SPRAWLING_CITIES"
    WaypointTraitMegaStructures -> "MEGA_STRUCTURES"
    WaypointTraitPirateBase -> "PIRATE_BASE"
    WaypointTraitOvercrowded -> "OVERCROWDED"
    WaypointTraitHighTech -> "HIGH_TECH"
    WaypointTraitCorrupt -> "CORRUPT"
    WaypointTraitBureaucratic -> "BUREAUCRATIC"
    WaypointTraitTradingHub -> "TRADING_HUB"
    WaypointTraitIndustrial -> "INDUSTRIAL"
    WaypointTraitBlackMarket -> "BLACK_MARKET"
    WaypointTraitResearchFacility -> "RESEARCH_FACILITY"
    WaypointTraitMilitaryBase -> "MILITARY_BASE"
    WaypointTraitSurveillanceOutpost -> "SURVEILLANCE_OUTPOST"
    WaypointTraitExplorationOutpost -> "EXPLORATION_OUTPOST"
    WaypointTraitMineralDeposits -> "MINERAL_DEPOSITS"
    WaypointTraitCommonMetalDeposits -> "COMMON_METAL_DEPOSITS"
    WaypointTraitPreciousMetalDeposits -> "PRECIOUS_METAL_DEPOSITS"
    WaypointTraitRareMetalDeposits -> "RARE_METAL_DEPOSITS"
    WaypointTraitMethanePools -> "METHANE_POOLS"
    WaypointTraitIceCrystals -> "ICE_CRYSTALS"
    WaypointTraitExplosiveGases -> "EXPLOSIVE_GASES"
    WaypointTraitStrongMagnetosphere -> "STRONG_MAGNETOSPHERE"
    WaypointTraitVibrantAuroras -> "VIBRANT_AURORAS"
    WaypointTraitSaltFlats -> "SALT_FLATS"
    WaypointTraitCanyons -> "CANYONS"
    WaypointTraitPerpetualDaylight -> "PERPETUAL_DAYLIGHT"
    WaypointTraitPerpetualOvercast -> "PERPETUAL_OVERCAST"
    WaypointTraitDrySeabeds -> "DRY_SEABEDS"
    WaypointTraitMagmaSeas -> "MAGMA_SEAS"
    WaypointTraitSupervolcanoes -> "SUPERVOLCANOES"
    WaypointTraitAshClouds -> "ASH_CLOUDS"
    WaypointTraitVastRuins -> "VAST_RUINS"
    WaypointTraitMutatedFlora -> "MUTATED_FLORA"
    WaypointTraitTerraformed -> "TERRAFORMED"
    WaypointTraitExtremeTemperatures -> "EXTREME_TEMPERATURES"
    WaypointTraitExtremePressure -> "EXTREME_PRESSURE"
    WaypointTraitDiverseLife -> "DIVERSE_LIFE"
    WaypointTraitScarceLife -> "SCARCE_LIFE"
    WaypointTraitFossils -> "FOSSILS"
    WaypointTraitWeakGravity -> "WEAK_GRAVITY"
    WaypointTraitStrongGravity -> "STRONG_GRAVITY"
    WaypointTraitCrushingGravity -> "CRUSHING_GRAVITY"
    WaypointTraitToxicAtmosphere -> "TOXIC_ATMOSPHERE"
    WaypointTraitCorrosiveAtmosphere -> "CORROSIVE_ATMOSPHERE"
    WaypointTraitBreathableAtmosphere -> "BREATHABLE_ATMOSPHERE"
    WaypointTraitThinAtmosphere -> "THIN_ATMOSPHERE"
    WaypointTraitJovian -> "JOVIAN"
    WaypointTraitRocky -> "ROCKY"
    WaypointTraitVolcanic -> "VOLCANIC"
    WaypointTraitFrozen -> "FROZEN"
    WaypointTraitSwamp -> "SWAMP"
    WaypointTraitBarren -> "BARREN"
    WaypointTraitTemperate -> "TEMPERATE"
    WaypointTraitJungle -> "JUNGLE"
    WaypointTraitOcean -> "OCEAN"
    WaypointTraitRadioactive -> "RADIOACTIVE"
    WaypointTraitMicroGravityAnomalies -> "MICRO_GRAVITY_ANOMALIES"
    WaypointTraitDebrisCluster -> "DEBRIS_CLUSTER"
    WaypointTraitDeepCraters -> "DEEP_CRATERS"
    WaypointTraitShallowCraters -> "SHALLOW_CRATERS"
    WaypointTraitUnstableComposition -> "UNSTABLE_COMPOSITION"
    WaypointTraitHollowedInterior -> "HOLLOWED_INTERIOR"
    WaypointTraitStripped -> "STRIPPED"
  }
}

pub fn waypoint_trait_symbol_to_json(
  waypoint_trait_symbol: WaypointTraitSymbol,
) -> Json {
  json.string(waypoint_trait_symbol_to_string(waypoint_trait_symbol))
}

pub type WaypointModifier {
  WaypointModifier(
    symbol: WaypointModifierSymbol,
    name: String,
    description: String,
  )
}

pub fn waypoint_modifier_decoder() -> Decoder(WaypointModifier) {
  use symbol <- decode.field("symbol", waypoint_modifier_symbol_decoder())
  use name <- decode.field("name", decode.string)
  use description <- decode.field("description", decode.string)
  decode.success(WaypointModifier(symbol:, name:, description:))
}

pub fn waypoint_modifier_to_json(waypoint_modifier: WaypointModifier) -> Json {
  let WaypointModifier(symbol:, name:, description:) = waypoint_modifier
  json.object([
    #("symbol", waypoint_modifier_symbol_to_json(symbol)),
    #("name", json.string(name)),
    #("description", json.string(description)),
  ])
}

pub type WaypointModifierSymbol {
  WaypointModifierStripped
  WaypointModifierUnstable
  WaypointModifierRadiationLeak
  WaypointModifierCriticalLimit
  WaypointModifierCivilUnrest
}

pub fn parse_waypoint_modifier_symbol(
  value: String,
) -> Result(WaypointModifierSymbol, Nil) {
  case value {
    "STRIPPED" -> Ok(WaypointModifierStripped)
    "UNSTABLE" -> Ok(WaypointModifierUnstable)
    "RADIATION_LEAK" -> Ok(WaypointModifierRadiationLeak)
    "CRITICAL_LIMIT" -> Ok(WaypointModifierCriticalLimit)
    "CIVIL_UNREST" -> Ok(WaypointModifierCivilUnrest)
    _ -> Error(Nil)
  }
}

pub fn waypoint_modifier_symbol_decoder() -> Decoder(WaypointModifierSymbol) {
  use value <- decode.then(decode.string)
  case parse_waypoint_modifier_symbol(value) {
    Ok(waypoint_modifier_symbol) -> decode.success(waypoint_modifier_symbol)
    Error(Nil) ->
      decode.failure(WaypointModifierStripped, "WaypointModifierSymbol")
  }
}

pub fn waypoint_modifier_symbol_to_string(
  waypoint_modifier_symbol: WaypointModifierSymbol,
) -> String {
  case waypoint_modifier_symbol {
    WaypointModifierStripped -> "STRIPPED"
    WaypointModifierUnstable -> "UNSTABLE"
    WaypointModifierRadiationLeak -> "RADIATION_LEAK"
    WaypointModifierCriticalLimit -> "CRITICAL_LIMIT"
    WaypointModifierCivilUnrest -> "CIVIL_UNREST"
  }
}

pub fn waypoint_modifier_symbol_to_json(
  waypoint_modifier_symbol: WaypointModifierSymbol,
) -> Json {
  json.string(waypoint_modifier_symbol_to_string(waypoint_modifier_symbol))
}

pub type WaypointOrbital {
  WaypointOrbital(symbol: WaypointSymbol)
}

pub fn waypoint_orbital_decoder() -> Decoder(WaypointOrbital) {
  use symbol <- decode.field("symbol", waypoint_symbol_decoder())
  decode.success(WaypointOrbital(symbol:))
}

pub fn waypoint_orbital_to_json(waypoint_orbital: WaypointOrbital) -> Json {
  let WaypointOrbital(symbol:) = waypoint_orbital
  json.object([
    #("symbol", waypoint_symbol_to_json(symbol)),
  ])
}

pub type Chart {
  Chart(
    waypoint_symbol: WaypointSymbol,
    submitted_by: AgentSymbol,
    submitted_on: Timestamp,
  )
}

pub fn chart_decoder() -> Decoder(Chart) {
  use waypoint_symbol <- decode.field(
    "waypointSymbol",
    waypoint_symbol_decoder(),
  )
  use submitted_by <- decode.field("submittedBy", agent_symbol_decoder())
  use submitted_on <- decode.field("submittedOn", timestamp_decoder())
  decode.success(Chart(waypoint_symbol:, submitted_by:, submitted_on:))
}

pub fn chart_to_json(chart: Chart) -> Json {
  let Chart(waypoint_symbol:, submitted_by:, submitted_on:) = chart
  json.object([
    #("waypointSymbol", waypoint_symbol_to_json(waypoint_symbol)),
    #("submittedBy", agent_symbol_to_json(submitted_by)),
    #("submittedOn", timestamp_to_json(submitted_on)),
  ])
}

pub type ChartTransaction {
  ChartTransaction(
    waypoint_symbol: WaypointSymbol,
    ship_symbol: ShipSymbol,
    total_price: Int,
    timestamp: Timestamp,
  )
}

pub fn chart_transaction_decoder() -> Decoder(ChartTransaction) {
  use waypoint_symbol <- decode.field(
    "waypointSymbol",
    waypoint_symbol_decoder(),
  )
  use ship_symbol <- decode.field("shipSymbol", ship_symbol_decoder())
  use total_price <- decode.field("totalPrice", decode.int)
  use timestamp <- decode.field("timestamp", timestamp_decoder())
  decode.success(ChartTransaction(
    waypoint_symbol:,
    ship_symbol:,
    total_price:,
    timestamp:,
  ))
}

pub fn chart_transaction_to_json(chart_transaction: ChartTransaction) -> Json {
  let ChartTransaction(waypoint_symbol:, ship_symbol:, total_price:, timestamp:) =
    chart_transaction
  json.object([
    #("waypointSymbol", waypoint_symbol_to_json(waypoint_symbol)),
    #("shipSymbol", ship_symbol_to_json(ship_symbol)),
    #("totalPrice", json.int(total_price)),
    #("timestamp", timestamp_to_json(timestamp)),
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
    chart: Option(Chart),
  )
}

pub fn scanned_waypoint_decoder() -> Decoder(ScannedWaypoint) {
  use symbol <- decode.field("symbol", waypoint_symbol_decoder())
  use type_ <- decode.field("type", waypoint_type_decoder())
  use system_symbol <- decode.field("systemSymbol", system_symbol_decoder())
  use x <- decode.field("x", decode.int)
  use y <- decode.field("y", decode.int)
  use orbitals <- decode.field(
    "orbitals",
    decode.list(waypoint_orbital_decoder()),
  )
  use faction <- decode.optional_field(
    "faction",
    option.None,
    decode.optional(waypoint_faction_decoder()),
  )
  use traits <- decode.field("traits", decode.list(waypoint_trait_decoder()))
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

pub fn scanned_waypoint_to_json(scanned_waypoint: ScannedWaypoint) -> Json {
  let ScannedWaypoint(
    symbol:,
    type_:,
    system_symbol:,
    x:,
    y:,
    orbitals:,
    faction:,
    traits:,
    chart:,
  ) = scanned_waypoint
  json.object([
    #("symbol", waypoint_symbol_to_json(symbol)),
    #("type", waypoint_type_to_json(type_)),
    #("systemSymbol", system_symbol_to_json(system_symbol)),
    #("x", json.int(x)),
    #("y", json.int(y)),
    #("orbitals", json.array(orbitals, waypoint_orbital_to_json)),
    #("faction", json.nullable(faction, waypoint_faction_to_json)),
    #("traits", json.array(traits, waypoint_trait_to_json)),
    #("chart", json.nullable(chart, chart_to_json)),
  ])
}

pub type WaypointConstruction {
  WaypointConstruction(
    symbol: WaypointSymbol,
    materials: List(WaypointConstructionMaterial),
    is_complete: Bool,
  )
}

pub fn waypoint_construction_decoder() -> Decoder(WaypointConstruction) {
  use symbol <- decode.field("symbol", waypoint_symbol_decoder())
  use materials <- decode.field(
    "materials",
    decode.list(waypoint_construction_material_decoder()),
  )
  use is_complete <- decode.field("isComplete", decode.bool)
  decode.success(WaypointConstruction(symbol:, materials:, is_complete:))
}

pub fn waypoint_construction_to_json(construction: WaypointConstruction) -> Json {
  let WaypointConstruction(symbol:, materials:, is_complete:) = construction
  json.object([
    #("symbol", waypoint_symbol_to_json(symbol)),
    #(
      "materials",
      json.array(materials, waypoint_construction_material_to_json),
    ),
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

pub fn waypoint_construction_material_decoder() -> Decoder(
  WaypointConstructionMaterial,
) {
  use trade_symbol <- decode.field("tradeSymbol", trade_symbol_decoder())
  use required <- decode.field("required", decode.int)
  use fulfilled <- decode.field("fulfilled", decode.int)
  decode.success(WaypointConstructionMaterial(
    trade_symbol:,
    required:,
    fulfilled:,
  ))
}

pub fn waypoint_construction_material_to_json(
  construction_material: WaypointConstructionMaterial,
) -> Json {
  let WaypointConstructionMaterial(trade_symbol:, required:, fulfilled:) =
    construction_material
  json.object([
    #("tradeSymbol", trade_symbol_to_json(trade_symbol)),
    #("required", json.int(required)),
    #("fulfilled", json.int(fulfilled)),
  ])
}
