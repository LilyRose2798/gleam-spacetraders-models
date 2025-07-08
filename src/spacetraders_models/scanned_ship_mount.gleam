import gleam/dynamic/decode.{type Decoder}
import spacetraders_models/mount_symbol.{type MountSymbol}

pub type ScannedShipMount {
  ScannedShipMount(symbol: MountSymbol)
}

pub fn decoder() -> Decoder(ScannedShipMount) {
  use symbol <- decode.field("symbol", mount_symbol.decoder())
  decode.success(ScannedShipMount(symbol:))
}
