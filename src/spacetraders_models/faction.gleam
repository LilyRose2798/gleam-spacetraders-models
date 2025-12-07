import gleam/dynamic/decode.{type Decoder}
import gleam/json.{type Json}
import gleam/option.{type Option}
import spacetraders_models/internal/identifier.{type WaypointSymbol}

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

pub fn decoder() -> Decoder(Faction) {
  use symbol <- decode.field("symbol", symbol_decoder())
  use name <- decode.field("name", decode.string)
  use description <- decode.field("description", decode.string)
  use headquarters <- decode.optional_field(
    "headquarters",
    option.None,
    decode.optional(identifier.waypoint_symbol_decoder()),
  )
  use traits <- decode.field("traits", decode.list(trait_decoder()))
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

pub fn to_json(faction: Faction) -> Json {
  let Faction(
    symbol:,
    name:,
    description:,
    headquarters:,
    traits:,
    is_recruiting:,
  ) = faction
  json.object([
    #("symbol", symbol_to_json(symbol)),
    #("name", json.string(name)),
    #("description", json.string(description)),
    #(
      "headquarters",
      json.nullable(headquarters, identifier.waypoint_symbol_to_json),
    ),
    #("traits", json.array(traits, trait_to_json)),
    #("isRecruiting", json.bool(is_recruiting)),
  ])
}

pub type FactionSymbol {
  Cosmic
  Void
  Galactic
  Quantum
  Dominion
  Astro
  Corsairs
  Obsidian
  Aegis
  United
  Solitary
  Cobalt
  Omega
  Echo
  Lord
  Cult
  Ancients
  Shadow
  Ethereal
}

pub fn parse_symbol(value: String) -> Result(FactionSymbol, Nil) {
  case value {
    "COSMIC" -> Ok(Cosmic)
    "VOID" -> Ok(Void)
    "GALACTIC" -> Ok(Galactic)
    "QUANTUM" -> Ok(Quantum)
    "DOMINION" -> Ok(Dominion)
    "ASTRO" -> Ok(Astro)
    "CORSAIRS" -> Ok(Corsairs)
    "OBSIDIAN" -> Ok(Obsidian)
    "AEGIS" -> Ok(Aegis)
    "UNITED" -> Ok(United)
    "SOLITARY" -> Ok(Solitary)
    "COBALT" -> Ok(Cobalt)
    "OMEGA" -> Ok(Omega)
    "ECHO" -> Ok(Echo)
    "LORDS" -> Ok(Lord)
    "CULT" -> Ok(Cult)
    "ANCIENTS" -> Ok(Ancients)
    "SHADOW" -> Ok(Shadow)
    "ETHEREAL" -> Ok(Ethereal)
    _ -> Error(Nil)
  }
}

pub fn symbol_decoder() -> Decoder(FactionSymbol) {
  use value <- decode.then(decode.string)
  case parse_symbol(value) {
    Ok(faction_symbol) -> decode.success(faction_symbol)
    Error(Nil) -> decode.failure(Cosmic, "FactionSymbol")
  }
}

pub fn symbol_to_string(faction_symbol: FactionSymbol) -> String {
  case faction_symbol {
    Cosmic -> "COSMIC"
    Void -> "VOID"
    Galactic -> "GALACTIC"
    Quantum -> "QUANTUM"
    Dominion -> "DOMINION"
    Astro -> "ASTRO"
    Corsairs -> "CORSAIRS"
    Obsidian -> "OBSIDIAN"
    Aegis -> "AEGIS"
    United -> "UNITED"
    Solitary -> "SOLITARY"
    Cobalt -> "COBALT"
    Omega -> "OMEGA"
    Echo -> "ECHO"
    Lord -> "LORDS"
    Cult -> "CULT"
    Ancients -> "ANCIENTS"
    Shadow -> "SHADOW"
    Ethereal -> "ETHEREAL"
  }
}

pub fn symbol_to_json(faction_symbol: FactionSymbol) -> Json {
  json.string(symbol_to_string(faction_symbol))
}

pub type FactionTrait {
  FactionTrait(symbol: FactionTraitSymbol, name: String, description: String)
}

pub fn trait_decoder() -> Decoder(FactionTrait) {
  use symbol <- decode.field("symbol", trait_symbol_decoder())
  use name <- decode.field("name", decode.string)
  use description <- decode.field("description", decode.string)
  decode.success(FactionTrait(symbol:, name:, description:))
}

pub fn trait_to_json(faction_trait: FactionTrait) -> Json {
  let FactionTrait(symbol:, name:, description:) = faction_trait
  json.object([
    #("symbol", trait_symbol_to_json(symbol)),
    #("name", json.string(name)),
    #("description", json.string(description)),
  ])
}

pub type FactionTraitSymbol {
  TraitBureaucratic
  TraitSecretive
  TraitCapitalistic
  TraitIndustrious
  TraitPeaceful
  TraitDistrustful
  TraitWelcoming
  TraitSmugglers
  TraitScavengers
  TraitRebellious
  TraitExiles
  TraitPirates
  TraitRaiders
  TraitClan
  TraitGuild
  TraitDominion
  TraitFringe
  TraitForsaken
  TraitIsolated
  TraitLocalized
  TraitEstablished
  TraitNotable
  TraitDominant
  TraitInescapable
  TraitInnovative
  TraitBold
  TraitVisionary
  TraitCurious
  TraitDaring
  TraitExploratory
  TraitResourceful
  TraitFlexible
  TraitCooperative
  TraitUnited
  TraitStrategic
  TraitIntelligent
  TraitResearchFocused
  TraitCollaborative
  TraitProgressive
  TraitMilitaristic
  TraitTechnologicallyAdvanced
  TraitAggressive
  TraitImperialistic
  TraitTreasureHunters
  TraitDexterous
  TraitUnpredictable
  TraitBrutal
  TraitFleeting
  TraitAdaptable
  TraitSelfSufficient
  TraitDefensive
  TraitProud
  TraitDiverse
  TraitIndependent
  TraitSelfInterested
  TraitFragmented
  TraitCommercial
  TraitFreeMarkets
  TraitEntrepreneurial
}

pub fn parse_trait_symbol(value: String) -> Result(FactionTraitSymbol, Nil) {
  case value {
    "BUREAUCRATIC" -> Ok(TraitBureaucratic)
    "SECRETIVE" -> Ok(TraitSecretive)
    "CAPITALISTIC" -> Ok(TraitCapitalistic)
    "INDUSTRIOUS" -> Ok(TraitIndustrious)
    "PEACEFUL" -> Ok(TraitPeaceful)
    "DISTRUSTFUL" -> Ok(TraitDistrustful)
    "WELCOMING" -> Ok(TraitWelcoming)
    "SMUGGLERS" -> Ok(TraitSmugglers)
    "SCAVENGERS" -> Ok(TraitScavengers)
    "REBELLIOUS" -> Ok(TraitRebellious)
    "EXILES" -> Ok(TraitExiles)
    "PIRATES" -> Ok(TraitPirates)
    "RAIDERS" -> Ok(TraitRaiders)
    "CLAN" -> Ok(TraitClan)
    "GUILD" -> Ok(TraitGuild)
    "DOMINION" -> Ok(TraitDominion)
    "FRINGE" -> Ok(TraitFringe)
    "FORSAKEN" -> Ok(TraitForsaken)
    "ISOLATED" -> Ok(TraitIsolated)
    "LOCALIZED" -> Ok(TraitLocalized)
    "ESTABLISHED" -> Ok(TraitEstablished)
    "NOTABLE" -> Ok(TraitNotable)
    "DOMINANT" -> Ok(TraitDominant)
    "INESCAPABLE" -> Ok(TraitInescapable)
    "INNOVATIVE" -> Ok(TraitInnovative)
    "BOLD" -> Ok(TraitBold)
    "VISIONARY" -> Ok(TraitVisionary)
    "CURIOUS" -> Ok(TraitCurious)
    "DARING" -> Ok(TraitDaring)
    "EXPLORATORY" -> Ok(TraitExploratory)
    "RESOURCEFUL" -> Ok(TraitResourceful)
    "FLEXIBLE" -> Ok(TraitFlexible)
    "COOPERATIVE" -> Ok(TraitCooperative)
    "UNITED" -> Ok(TraitUnited)
    "STRATEGIC" -> Ok(TraitStrategic)
    "INTELLIGENT" -> Ok(TraitIntelligent)
    "RESEARCH_FOCUSED" -> Ok(TraitResearchFocused)
    "COLLABORATIVE" -> Ok(TraitCollaborative)
    "PROGRESSIVE" -> Ok(TraitProgressive)
    "MILITARISTIC" -> Ok(TraitMilitaristic)
    "TECHNOLOGICALLY_ADVANCED" -> Ok(TraitTechnologicallyAdvanced)
    "AGGRESSIVE" -> Ok(TraitAggressive)
    "IMPERIALISTIC" -> Ok(TraitImperialistic)
    "TREASURE_HUNTERS" -> Ok(TraitTreasureHunters)
    "DEXTEROUS" -> Ok(TraitDexterous)
    "UNPREDICTABLE" -> Ok(TraitUnpredictable)
    "BRUTAL" -> Ok(TraitBrutal)
    "FLEETING" -> Ok(TraitFleeting)
    "ADAPTABLE" -> Ok(TraitAdaptable)
    "SELF_SUFFICIENT" -> Ok(TraitSelfSufficient)
    "DEFENSIVE" -> Ok(TraitDefensive)
    "PROUD" -> Ok(TraitProud)
    "DIVERSE" -> Ok(TraitDiverse)
    "INDEPENDENT" -> Ok(TraitIndependent)
    "SELF_INTERESTED" -> Ok(TraitSelfInterested)
    "FRAGMENTED" -> Ok(TraitFragmented)
    "COMMERCIAL" -> Ok(TraitCommercial)
    "FREE_MARKETS" -> Ok(TraitFreeMarkets)
    "ENTREPRENEURIAL" -> Ok(TraitEntrepreneurial)
    _ -> Error(Nil)
  }
}

pub fn trait_symbol_decoder() -> Decoder(FactionTraitSymbol) {
  use value <- decode.then(decode.string)
  case parse_trait_symbol(value) {
    Ok(faction_trait_symbol) -> decode.success(faction_trait_symbol)
    Error(Nil) -> decode.failure(TraitBureaucratic, "FactionTraitSymbol")
  }
}

pub fn trait_symbol_to_string(
  faction_trait_symbol: FactionTraitSymbol,
) -> String {
  case faction_trait_symbol {
    TraitBureaucratic -> "BUREAUCRATIC"
    TraitSecretive -> "SECRETIVE"
    TraitCapitalistic -> "CAPITALISTIC"
    TraitIndustrious -> "INDUSTRIOUS"
    TraitPeaceful -> "PEACEFUL"
    TraitDistrustful -> "DISTRUSTFUL"
    TraitWelcoming -> "WELCOMING"
    TraitSmugglers -> "SMUGGLERS"
    TraitScavengers -> "SCAVENGERS"
    TraitRebellious -> "REBELLIOUS"
    TraitExiles -> "EXILES"
    TraitPirates -> "PIRATES"
    TraitRaiders -> "RAIDERS"
    TraitClan -> "CLAN"
    TraitGuild -> "GUILD"
    TraitDominion -> "DOMINION"
    TraitFringe -> "FRINGE"
    TraitForsaken -> "FORSAKEN"
    TraitIsolated -> "ISOLATED"
    TraitLocalized -> "LOCALIZED"
    TraitEstablished -> "ESTABLISHED"
    TraitNotable -> "NOTABLE"
    TraitDominant -> "DOMINANT"
    TraitInescapable -> "INESCAPABLE"
    TraitInnovative -> "INNOVATIVE"
    TraitBold -> "BOLD"
    TraitVisionary -> "VISIONARY"
    TraitCurious -> "CURIOUS"
    TraitDaring -> "DARING"
    TraitExploratory -> "EXPLORATORY"
    TraitResourceful -> "RESOURCEFUL"
    TraitFlexible -> "FLEXIBLE"
    TraitCooperative -> "COOPERATIVE"
    TraitUnited -> "UNITED"
    TraitStrategic -> "STRATEGIC"
    TraitIntelligent -> "INTELLIGENT"
    TraitResearchFocused -> "RESEARCH_FOCUSED"
    TraitCollaborative -> "COLLABORATIVE"
    TraitProgressive -> "PROGRESSIVE"
    TraitMilitaristic -> "MILITARISTIC"
    TraitTechnologicallyAdvanced -> "TECHNOLOGICALLY_ADVANCED"
    TraitAggressive -> "AGGRESSIVE"
    TraitImperialistic -> "IMPERIALISTIC"
    TraitTreasureHunters -> "TREASURE_HUNTERS"
    TraitDexterous -> "DEXTEROUS"
    TraitUnpredictable -> "UNPREDICTABLE"
    TraitBrutal -> "BRUTAL"
    TraitFleeting -> "FLEETING"
    TraitAdaptable -> "ADAPTABLE"
    TraitSelfSufficient -> "SELF_SUFFICIENT"
    TraitDefensive -> "DEFENSIVE"
    TraitProud -> "PROUD"
    TraitDiverse -> "DIVERSE"
    TraitIndependent -> "INDEPENDENT"
    TraitSelfInterested -> "SELF_INTERESTED"
    TraitFragmented -> "FRAGMENTED"
    TraitCommercial -> "COMMERCIAL"
    TraitFreeMarkets -> "FREE_MARKETS"
    TraitEntrepreneurial -> "ENTREPRENEURIAL"
  }
}

pub fn trait_symbol_to_json(faction_trait_symbol: FactionTraitSymbol) -> Json {
  json.string(trait_symbol_to_string(faction_trait_symbol))
}
