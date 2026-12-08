-------------------------------------------------------------------------
-- RedGCI - 020 - 2v2 - Caucasus
-------------------------------------------------------------------------
-- Documentation
--
-- REDGCI (doctrine, flow, player guide):
--   https://flightcontrol-master.github.io/MOOSE_DOCS_DEVELOP/Documentation/Functional.RedGCI.html
-- REDGCI2v2:
--   https://flightcontrol-master.github.io/MOOSE_DOCS_DEVELOP/Documentation/Functional.RedGCI2v2.html
--
-------------------------------------------------------------------------
-- A pair of MiG-29 against one or two targets.
--
-- REDGCI2v2 runs one REDGCI per fighter, each on its own frequency (lead on
-- the base frequency, wingman 0.5 MHz above), and adds the flight logic:
--   * target assignment (2v2: shortest total range, re-evaluated in VECTOR)
--   * a tactic picked by weight: PINCER, HIGH-LOW, STAGGER, TRAIL, GIRAFFE -
--     the pair splits about 60 km out
--   * weapons free deconfliction: the wingman is only cleared when he is
--     clear of the lead's shot line
--
-- How to use:
--   * F10 > "RedGCI Demo" > "2v2" spawns two MiG-29 in the air over Nalchik
--     and two F-4E coming in from the south, then starts the flight.
--     "2v1" does the same with one F-4E.
--   * F10 > "RedGCI Demo" > "Tactic" sets the tactic beforehand: "RANDOM"
--     (weighted pick, default) or one fixed tactic. The selection is marked
--     with [x]. It is used for the next flight, and by a running flight that
--     has not split yet.
--   * Only one flight at a time. When it is over you can start the next one.
--   * Radio (SRS): lead on channel 2 = 125 AM, wingman on channel 3 =
--     125.5 AM. The channel calls go out on channel 1 = 124 AM. Without SRS
--     you still get the calls as subtitles.
--
-- Mission Editor setup in this mission:
--   * "REDGCI_CAP_TEMPLATE" - 1x MiG-29, late activated, template for both fighters
--   * "Bogey-1", "Bogey-2"  - F-4E, late activated, coming from the south
-------------------------------------------------------------------------
-- Date: December 2026
-------------------------------------------------------------------------

local Nalchik = AIRBASE:FindByName(AIRBASE.Caucasus.Nalchik)

-- Spawners - created once, so every spawn gets a new group name (#001, #002, ...).
-- The red callsigns 101 / 102 are also the names the pilots use on the radio.
local leadSpawn  = SPAWN:NewWithAlias("REDGCI_CAP_TEMPLATE", "Sokol-1-1"):InitCallSignRed(101)
local wingSpawn  = SPAWN:NewWithAlias("REDGCI_CAP_TEMPLATE", "Sokol-1-2"):InitCallSignRed(102)
local bogeySpawn1 = SPAWN:New("Bogey-1")
local bogeySpawn2 = SPAWN:New("Bogey-2")

-- Radio channels as preset in the MiG-29 slot of this mission. The GCIs call out the channel number (the key).
local RadioChannels = {
  [2] = 125,
  [3] = 125.5,
  [4] = 126,
  [5] = 126.5,
  [6] = 127,
  [7] = 127.5,
  [8] = 128,
  [9] = 128.5,
  [10] = 129,
  [11] = 129.5,
}

local flight = nil -- Functional.RedGCI2v2#REDGCI2v2 the running flight, if any

-- Tactic selection (F10 menu below). "RANDOM" uses these weights - they are relative, a tactic left out is never picked.
local RandomWeights = { PINCER = 30, HIGH_LOW = 30, STAGGER = 20, TRAIL = 10, GIRAFFE = 10 }
local Tactics       = { "RANDOM", "PINCER", "HIGH_LOW", "STAGGER", "TRAIL", "GIRAFFE" }
local tactic        = "RANDOM" -- current selection

--- Weights for the selected tactic. A single tactic with weight 1 is always picked.
-- @return #table Weights for REDGCI2v2:SetTacticWeights()
local function TacticWeights()
  if tactic == "RANDOM" then return RandomWeights end
  return { [tactic] = 1 }
end

--- F10: spawn a pair and N bogeys and start the 2v2 (or 2v1) flight.
-- @param #number N Number of bogeys, 1 or 2
local function StartFlight(N)
  if flight and flight:Is("Running") then
    MESSAGE:New("A flight is already running. Wait until it is over.", 10):ToRed()
    return
  end

  -- 500 m height difference so the two air starts over Nalchik do not collide
  local lead   = leadSpawn:SpawnAtAirbase(Nalchik, SPAWN.Takeoff.Air, 3000)
  local wing   = wingSpawn:SpawnAtAirbase(Nalchik, SPAWN.Takeoff.Air, 3500)
  local bogey1 = bogeySpawn1:Spawn()
  local bogey2 = (N > 1) and bogeySpawn2:Spawn() or nil
  if not (lead and wing and bogey1) or (N > 1 and not bogey2) then
    MESSAGE:New("Spawn failed, see dcs.log.", 10):ToRed()
    return
  end

  -- Target2 nil = 2v1: both fighters on the same target
  flight = REDGCI2v2:New(lead:GetName(), wing:GetName(), bogey1:GetName(), bogey2 and bogey2:GetName() or nil, "Sokol-1", coalition.side.RED)
  flight:SetLocale("en")                              -- "ru" (default), "de" or "en"
  flight:SetAIMode(true, AIRBASE.Caucasus.Nalchik)   -- home base for RTB

  -- SRS - adjust to your setup. These are the Windows desktop voices, which work with the default SRS backend.
  flight:SetSRS(nil, 125, radio.modulation.AM, "en-GB", MSRS.Voices.Microsoft.Hazel, 5002) -- lead 125, wingman 125.5
  flight:SetRadioChannelList(RadioChannels)
  flight:SetChannelCallFrequency(124, radio.modulation.AM) -- "go to channel X" is called on channel 1
  flight:SetReturnChannel(1)                               -- at the end: "back to channel 1"
  flight:SetPilotOneSRS("101", "en-US", MSRS.Voices.Microsoft.David) -- lead acknowledgements
  flight:SetPilotTwoSRS("102", "en-US", MSRS.Voices.Microsoft.Zira)  -- wingman acknowledgements

  flight:SetTickInterval(10)
  flight:SetTxRepeatInterval(30)
  flight:SetAltOffset(-500)      -- negative = intercept from below (look-up / shoot-up)
  flight:SetWFRange(20000)       -- weapons free inside 20 km (with good aspect)
  flight:SetMissileFiringFlag(2) -- fire half way between max range and no-escape zone

  -- Tactic from the F10 "Tactic" menu: RANDOM = weighted pick, otherwise always the selected tactic.
  flight:SetTacticWeights(TacticWeights())

  flight:SetDebug(false)         -- true = log output, debug texts and an F10 menu to force a tactic

  flight:Start()

  MESSAGE:New(string.format("Two MiG-29 over Nalchik, %d bogey(s) inbound from the south. GCI on 125 / 125.5 AM. Tactic: %s.", N, tactic), 10):ToRed()
end

-- F10 menu, red coalition only
local menu = MENU_COALITION:New(coalition.side.RED, "RedGCI Demo")
MENU_COALITION_COMMAND:New(coalition.side.RED, "2v2", menu, StartFlight, 2)
MENU_COALITION_COMMAND:New(coalition.side.RED, "2v1", menu, StartFlight, 1)

-- Tactic submenu: one entry per tactic, the selected one is marked [x]. Rebuilt on every selection.
local tacticMenu = MENU_COALITION:New(coalition.side.RED, "Tactic", menu)
local BuildTacticMenu -- forward declaration, SelectTactic and BuildTacticMenu call each other

--- F10: select the tactic.
-- @param #string Name "RANDOM" or a tactic name
local function SelectTactic(Name)
  tactic = Name
  -- A running flight picks its tactic at the split (about 60 km out), so it still takes the new one before that.
  if flight and flight:Is("Running") then
    flight:SetTacticWeights(TacticWeights())
  end
  BuildTacticMenu()
  MESSAGE:New("Tactic: " .. Name .. ". Used for the next flight, and by a running flight that has not split yet.", 10):ToRed()
end

BuildTacticMenu = function()
  tacticMenu:RemoveSubMenus()
  for _, name in ipairs(Tactics) do
    local label = (name == tactic and "[x] " or "[ ] ") .. name
    MENU_COALITION_COMMAND:New(coalition.side.RED, label, tacticMenu, SelectTactic, name)
  end
end

BuildTacticMenu()

env.info("[RedGCI - 020 - 2v2] Demo started.")
