import gleam/dynamic/decode.{type Decoder}
import gleam/json.{type Json}
import gleam/option.{type Option}
import spacetraders_models/faction.{type FactionSymbol}
import spacetraders_models/global.{type Timestamp}
import spacetraders_models/internal/identifier.{type WaypointSymbol}
import spacetraders_models/market.{type TradeSymbol}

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

pub fn decoder() -> Decoder(Contract) {
  use id <- decode.field("id", id_decoder())
  use faction_symbol <- decode.field("factionSymbol", faction.symbol_decoder())
  use type_ <- decode.field("type", type_decoder())
  use terms <- decode.field("terms", terms_decoder())
  use accepted <- decode.field("accepted", decode.bool)
  use fulfilled <- decode.field("fulfilled", decode.bool)
  use deadline_to_accept <- decode.optional_field(
    "deadlineToAccept",
    option.None,
    decode.optional(global.timestamp_decoder()),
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

pub fn to_json(contract: Contract) -> Json {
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
    #("id", id_to_json(id)),
    #("factionSymbol", faction.symbol_to_json(faction_symbol)),
    #("type", type_to_json(type_)),
    #("terms", terms_to_json(terms)),
    #("accepted", json.bool(accepted)),
    #("fulfilled", json.bool(fulfilled)),
    #(
      "deadlineToAccept",
      json.nullable(deadline_to_accept, global.timestamp_to_json),
    ),
  ])
}

pub type ContractId =
  identifier.ContractId

pub const parse_id = identifier.parse_contract_id

pub const id_decoder = identifier.contract_id_decoder

pub const id_to_string = identifier.contract_id_to_string

pub const id_to_json = identifier.contract_id_to_json

pub type ContractType {
  Procurement
  Transport
  Shuttle
}

pub fn parse_type(value: String) -> Result(ContractType, Nil) {
  case value {
    "PROCUREMENT" -> Ok(Procurement)
    "TRANSPORT" -> Ok(Transport)
    "SHUTTLE" -> Ok(Shuttle)
    _ -> Error(Nil)
  }
}

pub fn type_decoder() -> Decoder(ContractType) {
  use value <- decode.then(decode.string)
  case parse_type(value) {
    Ok(contract_type) -> decode.success(contract_type)
    Error(Nil) -> decode.failure(Procurement, "ContractType")
  }
}

pub fn type_to_string(contract_type: ContractType) -> String {
  case contract_type {
    Procurement -> "PROCUREMENT"
    Transport -> "TRANSPORT"
    Shuttle -> "SHUTTLE"
  }
}

pub fn type_to_json(contract_type: ContractType) -> Json {
  json.string(type_to_string(contract_type))
}

pub type ContractTerms {
  ContractTerms(
    deadline: Timestamp,
    payment: ContractPayment,
    deliver: Option(List(ContractDeliverGood)),
  )
}

pub fn terms_decoder() -> Decoder(ContractTerms) {
  use deadline <- decode.field("deadline", global.timestamp_decoder())
  use payment <- decode.field("payment", payment_decoder())
  use deliver <- decode.optional_field(
    "deliver",
    option.None,
    decode.optional(decode.list(deliver_good_decoder())),
  )
  decode.success(ContractTerms(deadline:, payment:, deliver:))
}

pub fn terms_to_json(contract_terms: ContractTerms) -> Json {
  let ContractTerms(deadline:, payment:, deliver:) = contract_terms
  json.object([
    #("deadline", global.timestamp_to_json(deadline)),
    #("payment", payment_to_json(payment)),
    #("deliver", json.nullable(deliver, json.array(_, deliver_good_to_json))),
  ])
}

pub type ContractPayment {
  ContractPayment(on_accepted: Int, on_fulfilled: Int)
}

pub fn payment_decoder() -> Decoder(ContractPayment) {
  use on_accepted <- decode.field("onAccepted", decode.int)
  use on_fulfilled <- decode.field("onFulfilled", decode.int)
  decode.success(ContractPayment(on_accepted:, on_fulfilled:))
}

pub fn payment_to_json(contract_payment: ContractPayment) -> Json {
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

pub fn deliver_good_decoder() -> Decoder(ContractDeliverGood) {
  use trade_symbol <- decode.field("tradeSymbol", market.trade_symbol_decoder())
  use destination_symbol <- decode.field(
    "destinationSymbol",
    identifier.waypoint_symbol_decoder(),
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

pub fn deliver_good_to_json(contract_deliver_good: ContractDeliverGood) -> Json {
  let ContractDeliverGood(
    trade_symbol:,
    destination_symbol:,
    units_required:,
    units_fulfilled:,
  ) = contract_deliver_good
  json.object([
    #("tradeSymbol", market.trade_symbol_to_json(trade_symbol)),
    #(
      "destinationSymbol",
      identifier.waypoint_symbol_to_json(destination_symbol),
    ),
    #("unitsRequired", json.int(units_required)),
    #("unitsFulfilled", json.int(units_fulfilled)),
  ])
}
