import gleam/dynamic.{type Dynamic}
import gleam/dynamic/decode.{type Decoder}
import gleam/json.{type Json}
import gleam/option.{type Option}
import spacetraders_models/internal/identifier.{
  type AccountToken, type AgentToken,
}
import spacetraders_models/internal/timestamp

pub type PagedData(data) {
  PagedData(data: data, meta: Meta)
}

pub fn paged_data_decoder(
  data_decoder: Decoder(data),
) -> Decoder(PagedData(data)) {
  use data <- decode.field("data", data_decoder)
  use meta <- decode.field("meta", meta_decoder())
  decode.success(PagedData(data:, meta:))
}

pub fn paged_data_to_json(
  paged_data: PagedData(data),
  data_to_json: fn(data) -> Json,
) -> Json {
  let PagedData(data:, meta:) = paged_data
  json.object([
    #("data", data_to_json(data)),
    #("meta", meta_to_json(meta)),
  ])
}

pub type Meta {
  Meta(total: Int, page: Int, limit: Int)
}

pub fn meta_decoder() -> Decoder(Meta) {
  use total <- decode.field("total", decode.int)
  use page <- decode.field("page", decode.int)
  use limit <- decode.field("limit", decode.int)
  decode.success(Meta(total:, page:, limit:))
}

pub fn meta_to_json(meta: Meta) -> Json {
  let Meta(total:, page:, limit:) = meta
  json.object([
    #("total", json.int(total)),
    #("page", json.int(page)),
    #("limit", json.int(limit)),
  ])
}

pub type SpacetradersError {
  SpacetradersError(
    code: Int,
    message: String,
    data: Option(Dynamic),
    request_id: Option(String),
  )
}

pub fn error_decoder() -> Decoder(SpacetradersError) {
  use code <- decode.field("code", decode.int)
  use message <- decode.field("message", decode.string)
  use data <- decode.optional_field(
    "data",
    option.None,
    decode.optional(decode.dynamic),
  )
  use request_id <- decode.optional_field(
    "requestId",
    option.None,
    decode.optional(decode.string),
  )
  decode.success(SpacetradersError(code:, message:, data:, request_id:))
}

pub fn error_to_json(error: SpacetradersError) -> Json {
  let SpacetradersError(code:, message:, data: _, request_id:) = error
  json.object([
    #("code", json.int(code)),
    #("message", json.string(message)),
    #("data", json.null()),
    #("requestId", json.nullable(request_id, json.string)),
  ])
}

pub type AuthMethod {
  AccountAuth(AccountToken)
  AgentAuth(AgentToken)
  NoAuth
}

pub fn auth_method_to_headers(
  auth_method: AuthMethod,
) -> List(#(String, String)) {
  case auth_method {
    NoAuth -> []
    AccountAuth(account_token) -> [
      #(
        "Authorization",
        "Bearer " <> identifier.account_token_to_string(account_token),
      ),
    ]
    AgentAuth(agent_token) -> [
      #(
        "Authorization",
        "Bearer " <> identifier.agent_token_to_string(agent_token),
      ),
    ]
  }
}

pub type Timestamp =
  timestamp.Timestamp

pub const parse_timestamp = timestamp.parse

pub const timestamp_from_unix = timestamp.from_unix

pub const timestamp_decoder = timestamp.decoder

pub const timestamp_to_json = timestamp.to_json
