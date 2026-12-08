-------------------------------------------------------------------------
-- RedGCI - 100 - Dispatcher - Caucasus
-------------------------------------------------------------------------
-- Documentation
--
-- REDGCI (doctrine, flow, player guide):
--   https://flightcontrol-master.github.io/MOOSE_DOCS_DEVELOP/Documentation/Functional.RedGCI.html
-- REDGCIDISPATCHER:
--   https://flightcontrol-master.github.io/MOOSE_DOCS_DEVELOP/Documentation/Functional.RedGCIDispatcher.html
--
-------------------------------------------------------------------------
-- Warsaw Pact style ground controlled intercept (GCI).
--
-- An EWR (P-14 "Tall King") near Nalchik feeds an INTEL picture. The
-- dispatcher keeps two AI MiG-29 on CAP in zone "CAP". When contacts show
-- up, the radar operator announces them on the dispatcher frequency and a
-- pair (human pilots first) is sent out. Each engagement gets its own GCI
-- channel; the GCI controller then guides the pilots by voice: heading,
-- altitude, speed, radar on, lock, weapons free - just like the real thing,
-- the pilot flies what the controller says.
--
-- How to use:
--   * F10 > "RedGCI Demo" > "Spawn 1 bogey" or "Spawn 2 bogeys" starts
--     F-4E coming in from the south.
--   * F10 > "RedGCI Demo" > "Tactic" sets the tactic of the dispatched
--     pairs beforehand: "RANDOM" (weighted pick, default) or one fixed
--     tactic. The selection is marked with [x]. It is used for the next
--     dispatch; running engagements keep their tactic.
--   * Watch the AI pair, or take the red MiG-29 slot at Nalchik. Human
--     pilots in the air are dispatched before the AI.
--   * Radio (SRS): channel 1 = dispatcher 124 AM, channels 2-11 = GCI
--     125.0 to 129.5 AM in 0.5 MHz steps (preset in the MiG-29 slots, see
--     channel list below). The dispatch call on channel 1 tells each
--     pilot his GCI channel.
--     Without SRS you still get the calls as subtitles.
--
-- Mission Editor setup in this mission:
--   * "Red EWR"             - EWR group(s), prefix used for INTEL
--   * "CAP"                 - CAP zone(s), prefix used for the dispatcher
--   * "REDGCI_CAP_TEMPLATE" - 1x MiG-29, late activated, template for AI
--   * "Bogey-1", "Bogey-2"  - F-4E, late activated, coming from the south
--   * Client slots          - red MiG-29 at Nalchik
-------------------------------------------------------------------------
-- Date: December 2026
-------------------------------------------------------------------------

-- INTEL: the radar picture. Cluster analysis is required by the dispatcher.
local redIntel = INTEL:New(SET_GROUP:New():FilterPrefixes("Red EWR"):FilterOnce(), coalition.side.RED, "PVO")
redIntel:SetClusterAnalysis(true, true)
redIntel:SetForgetTime(600)
redIntel:SetDopplerRadar() -- 70s/80s Doppler radar settings
redIntel:Start()

-- Human pilots: all alive red clients
local humanSet = SET_CLIENT:New():FilterCoalitions("red"):FilterActive(true):FilterStart()

-- CAP zones, drawn on the F10 map
local capZones = SET_ZONE:New():FilterPrefixes("CAP"):FilterOnce()
capZones:ForEach(
  function(zone)
    zone:DrawZone(-1, {1,0,0}, 1, {1,0,0}, 0.15, 2, true)
  end
)

-- The dispatcher
local dispatch = REDGCIDISPATCHER:New("REDGCI_CAP_TEMPLATE", capZones, redIntel, coalition.side.RED) -- Functional.RedGCIDispatcher#REDGCIDISPATCHER

dispatch:SetHomeBase(AIRBASE.Caucasus.Nalchik)
dispatch:SetClientSet(humanSet)
dispatch:SetLocale("en")                 -- "ru" (default), "de" or "en"

-- SRS - adjust to your setup. These are Google Wavenet voices, they need the Google provider set up in SRS / MSRS.
-- Without Google use e.g. MSRS.Provider.WINDOWS with MSRS.Voices.Microsoft.* voices.
dispatch:SetSRS(nil, 124, radio.modulation.AM, "en-GB", MSRS.Voices.Google.Wavenet.en_US_Wavenet_A, 5002) -- Radar operator / dispatcher
dispatch:SetSRSGCIDetails(125, MSRS.Voices.Google.Wavenet.en_GB_Wavenet_A)                                 -- GCI controller, first GCI frequency = channel 2 (125 AM)
dispatch:SetPilotOneSRS(101, "en-US", MSRS.Voices.Google.Wavenet.en_AU_Wavenet_A)                           -- AI lead acknowledgements
dispatch:SetPilotTwoSRS(102, "en-GB", MSRS.Voices.Google.Wavenet.en_IN_Wavenet_A)                           -- AI wingman acknowledgements
dispatch:SetSRSProvider(MSRS.Provider.GOOGLE)                                                               -- text to speech provider
--dispatch:SetSRSBackend(MSRS.Backend.GRPC)                                                                 -- backend: SRSEXE (default), GRPC or HOUND

-- Radio channels as preset in the MiG-29 slots of this mission. The GCI calls out the channel number (the key),
-- so keys and frequencies must match the cockpit presets. Channel 1 = 124 AM is the dispatcher frequency,
-- channels 2-11 are the GCI frequencies: each engagement uses two of them (lead and wingman, 0.5 MHz apart).
dispatch:SetRadioChannelList({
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
})

-- CAP and intercept settings
dispatch:SetOrbitParameters(4500, 600)   -- CAP orbit 4500 m MSL, 600 km/h
dispatch:SetAiPerZone(2)                 -- 2 AI per CAP zone
dispatch:SetStartCallsign(100)           -- AI callsigns 100, 101, 102, ...
dispatch:SetAltOffset(-400)              -- negative = intercept from below (look-up / shoot-up)
dispatch:SetWFRange(20000)               -- weapons free inside 20 km (with good aspect)
dispatch:SetRespawn(true, 300, 2)        -- replace the AI pair 5 min after it returned
dispatch:SetGCIStartDelay(15)            -- GCI starts 15 s after the dispatch call, time to switch channels

-- Switch on for log output, debug texts and an F10 debug menu
dispatch:SetDebug(false)

dispatch:Start()

-- F10 menu to start the bogeys
local menu = MENU_MISSION:New("RedGCI Demo")

-- Create the spawners once: a new SPAWN object per click would restart at #001 and replace the bogey already in the air.
local bogeySpawn1 = SPAWN:New("Bogey-1")
local bogeySpawn2 = SPAWN:New("Bogey-2")

local function SpawnBogeys(N)
  bogeySpawn1:Spawn()
  if N > 1 then
    bogeySpawn2:Spawn()
  end
  MESSAGE:New(string.format("%d bogey(s) inbound from the south.", N), 10):ToRed():ToBlue()
end

MENU_MISSION_COMMAND:New("Spawn 1 bogey", menu, SpawnBogeys, 1)
MENU_MISSION_COMMAND:New("Spawn 2 bogeys", menu, SpawnBogeys, 2)

-- Tactic submenu: one entry per tactic, the selected one is marked [x]. Rebuilt on every selection.
-- "RANDOM" = weighted pick with the REDGCI2v2 default weights; a fixed tactic is set as the only weight.
local Tactics    = { "RANDOM", "PINCER", "HIGH_LOW", "STAGGER", "TRAIL", "GIRAFFE" }
local tactic     = "RANDOM" -- current selection
local tacticMenu = MENU_MISSION:New("Tactic", menu)
local BuildTacticMenu -- forward declaration, SelectTactic and BuildTacticMenu call each other

--- F10: select the tactic for the next dispatched pair.
-- @param #string Name "RANDOM" or a tactic name
local function SelectTactic(Name)
  tactic = Name
  dispatch:SetTacticWeights(Name ~= "RANDOM" and { [Name] = 1 } or nil)
  BuildTacticMenu()
  MESSAGE:New("Tactic: " .. Name .. ". Used for the next dispatch, running engagements keep their tactic.", 10):ToRed()
end

BuildTacticMenu = function()
  tacticMenu:RemoveSubMenus()
  for _, name in ipairs(Tactics) do
    local label = (name == tactic and "[x] " or "[ ] ") .. name
    MENU_MISSION_COMMAND:New(label, tacticMenu, SelectTactic, name)
  end
end

BuildTacticMenu()

env.info("[RedGCI - 100 - Dispatcher] Demo started.")
