import gleam/dynamic/decode.{type Decoder}
import gleam/json.{type Json}
import gleam/option.{type Option}
import spacetraders_models/global.{type Timestamp}
import spacetraders_models/internal/identifier

pub type Account {
  Account(
    id: AccountId,
    email: Option(String),
    token: Option(String),
    created_at: Timestamp,
  )
}

pub fn decoder() -> Decoder(Account) {
  use id <- decode.field("id", id_decoder())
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
  use created_at <- decode.field("createdAt", global.timestamp_decoder())
  decode.success(Account(id:, email:, token:, created_at:))
}

pub fn to_json(account: Account) -> Json {
  let Account(id:, email:, token:, created_at:) = account
  json.object([
    #("id", id_to_json(id)),
    #("email", json.nullable(email, json.string)),
    #("token", json.nullable(token, json.string)),
    #("createdAt", global.timestamp_to_json(created_at)),
  ])
}

pub type AccountId =
  identifier.AccountId

pub const parse_id = identifier.parse_account_id

pub const id_decoder = identifier.account_id_decoder

pub const id_to_string = identifier.account_id_to_string

pub const id_to_json = identifier.account_id_to_json

pub type AccountToken =
  identifier.AccountToken

pub const parse_token = identifier.parse_account_token

pub const token_decoder = identifier.account_token_decoder

pub const token_to_string = identifier.account_token_to_string
