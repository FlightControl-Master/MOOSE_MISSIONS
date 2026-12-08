-------------------------------------------------------------------------
-- RedGCI - 010 - Single GCI - Caucasus
-------------------------------------------------------------------------
-- Documentation
--
-- REDGCI (doctrine, flow, player guide):
--   https://flightcontrol-master.github.io/MOOSE_DOCS_DEVELOP/Documentation/Functional.RedGCI.html
--
-------------------------------------------------------------------------
-- One fighter, one target, one GCI controller - the basic building block.
--
-- REDGCI guides a single fighter group onto a single target group by voice:
-- heading, altitude, speed, radar on, lock, weapons free. An AI fighter
-- flies what the controller says; a human pilot is expected to do the same.
-- The pilot can report radar lock, visual and RWR threat via F10.
--
-- How to use:
--   * F10 > "RedGCI Demo" > "AI intercept" spawns a MiG-29 in the air over
--     Nalchik and an F-4E coming in from the south, then starts the GCI.
--   * Or take the red MiG-29 slot at Nalchik, get airborne and use
--     F10 > "RedGCI Demo" > "Intercept for me". Report radar lock, visual
--     and RWR threat under F10 > "RedGCI Demo" > "Pilot reports".
--   * Only one intercept at a time. When it is over (splash, target escaped,
--     abort) you can start the next one.
--   * Radio (SRS): channel 1 = 124 AM, where the controller tells you to
--     go to channel 2 = 125 AM, the GCI frequency. Without SRS you still
--     get the calls as subtitles.
--
-- Mission Editor setup in this mission:
--   * "REDGCI_CAP_TEMPLATE" - 1x MiG-29, late activated, template for the AI fighter
--   * "Bogey-1"             - F-4E, late activated, coming from the south
--   * Client slot           - red MiG-29 at Nalchik
-------------------------------------------------------------------------
-- Date: December 2026
-------------------------------------------------------------------------

local Nalchik = AIRBASE:FindByName(AIRBASE.Caucasus.Nalchik)

-- Spawners - created once, so every spawn gets a new group name (#001, #002, ...)
local fighterSpawn = SPAWN:NewWithAlias("REDGCI_CAP_TEMPLATE", "Sokol-1")
local bogeySpawn   = SPAWN:New("Bogey-1")

-- Radio channels as preset in the MiG-29 slot. The GCI calls out the channel number (the key),
-- so keys and frequencies must match the cockpit presets.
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

local gci = nil -- Functional.RedGCI#REDGCI the running intercept, if any

--- Create and start a REDGCI for the given fighter and target group names.
-- @param #string FighterName DCS group name of the fighter
-- @param #string TargetName DCS group name of the target
-- @param #boolean IsAI true for an AI fighter, false for a human pilot
local function StartGCI(FighterName, TargetName, IsAI)
  gci = REDGCI:New(FighterName, TargetName, "Sokol 1", coalition.side.RED)
  gci:SetLocale("en")                              -- "ru" (default), "de" or "en"
  gci:SetAIMode(IsAI, AIRBASE.Caucasus.Nalchik)   -- AI: waypoints, radar and weapons are set by the GCI; home base for RTB

  -- SRS - adjust to your setup. These are the Windows desktop voices, which work with the default SRS backend.
  gci:SetSRS(nil, 125, radio.modulation.AM, "en-GB", MSRS.Voices.Microsoft.Hazel, 5002) -- GCI controller on channel 2
  gci:SetRadioChannelList(RadioChannels)
  gci:SetChannelCallFrequency(124, radio.modulation.AM) -- "go to channel 2" is called on channel 1
  gci:SetReturnChannel(1)                               -- at the end: "back to channel 1"
  if IsAI then
    gci:SetPilotSRS("Sokol 1", "en-US", MSRS.Voices.Microsoft.David) -- AI pilot acknowledgements
  end

  gci:SetTickInterval(10)       -- GCI picture update every 10 s
  gci:SetTxRepeatInterval(30)   -- do not repeat the same call within 30 s
  gci:SetAltOffset(-400)        -- negative = intercept from below (look-up / shoot-up)
  gci:SetWFRange(20000)         -- AI weapons free inside 20 km (with good aspect)

  -- Without INTEL the target position is taken directly from the target group.
  -- For a radar picture instead (contacts, prediction during gaps) attach an INTEL: gci:SetIntelSource(MyIntel)

  gci:SetDebug(false)           -- true = log output and an F10 debug menu

  gci:Start()
end

--- Is an intercept running?
local function GCIRunning()
  if gci and gci:Is("Running") then
    MESSAGE:New("An intercept is already running. Wait until it is over.", 10):ToRed()
    return true
  end
  return false
end

--- F10: AI fighter intercepts a new bogey.
local function AIIntercept()
  if GCIRunning() then return end
  local fighter = fighterSpawn:SpawnAtAirbase(Nalchik, SPAWN.Takeoff.Air, 3000)
  local bogey   = bogeySpawn:Spawn()
  if not (fighter and bogey) then
    MESSAGE:New("Spawn failed, see dcs.log.", 10):ToRed()
    return
  end
  StartGCI(fighter:GetName(), bogey:GetName(), true)
  MESSAGE:New("AI MiG-29 over Nalchik, one bogey inbound from the south. GCI on 125 AM.", 10):ToRed()
end

--- F10: the first airborne human red pilot intercepts a new bogey.
local function HumanIntercept()
  if GCIRunning() then return end
  local pilot = nil -- Wrapper.Client#CLIENT
  SET_CLIENT:New():FilterCoalitions("red"):FilterActive(true):FilterOnce():ForEachClient(
    function(client)
      if not pilot and client:IsAlive() and client:InAir() then
        pilot = client
      end
    end
  )
  if not pilot then
    MESSAGE:New("Take the MiG-29 slot and get airborne first.", 10):ToRed()
    return
  end
  local bogey = bogeySpawn:Spawn()
  if not bogey then
    MESSAGE:New("Spawn failed, see dcs.log.", 10):ToRed()
    return
  end
  StartGCI(pilot:GetGroup():GetName(), bogey:GetName(), false)
  MESSAGE:New("One bogey inbound from the south. Listen on channel 1, the controller sends you to channel 2.", 10):ToRed()
end

--- F10: pilot reports for human pilots. An AI fighter reports by itself.
local function PilotReport(Report)
  if not (gci and gci:Is("Running")) then
    MESSAGE:New("No intercept running.", 5):ToRed()
    return
  end
  if Report == "radar" then
    gci:SetPilotRadarLock(true)
  elseif Report == "visual" then
    gci:SetPilotVisual(true)
  elseif Report == "threat" then
    gci:SetPilotThreat(true)
  end
  MESSAGE:New("Reported: " .. Report, 5):ToRed()
end

-- F10 menu, red coalition only
local menu = MENU_COALITION:New(coalition.side.RED, "RedGCI Demo")
MENU_COALITION_COMMAND:New(coalition.side.RED, "AI intercept", menu, AIIntercept)
MENU_COALITION_COMMAND:New(coalition.side.RED, "Intercept for me", menu, HumanIntercept)
local reports = MENU_COALITION:New(coalition.side.RED, "Pilot reports", menu)
MENU_COALITION_COMMAND:New(coalition.side.RED, "Radar lock", reports, PilotReport, "radar")
MENU_COALITION_COMMAND:New(coalition.side.RED, "Visual", reports, PilotReport, "visual")
MENU_COALITION_COMMAND:New(coalition.side.RED, "RWR threat", reports, PilotReport, "threat")

env.info("[RedGCI - 010 - Single GCI] Demo started.")
