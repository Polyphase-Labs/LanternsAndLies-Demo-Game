-- seaSpyTwoMission.lua
--
-- End-to-end controller for the expanded "Lanterns and Lies" dialogue
-- (asset: Lanterns_and_Lies_Expanded_AllAssets). Mission 1 (gate-crash)
-- and Mission 2 (ledger heist + escape) live in the same dialogue graph
-- and run sequentially without an intervening `end` node — the controller
-- just keeps the runner alive across the transition. MissionComplete_*
-- events are progress beats, not endings.
--
-- The script:
--   - Drives the DialogueRunner3D from gamepad A (start, advance, choices).
--   - Swaps a single background Quad's texture per FSM state event.
--   - Routes every other named event to a stub method ready to be filled
--     in when the Mission/inventory/HUD/SFX systems exist. Stubs only
--     Log.Debug + a TODO marker for now.
--
-- Scene wiring (LantersAndLies_Demo.oct):
--   pressAText     -> Canvas/PressATalk
--   dialogWidget   -> Canvas/DialogueBoxWidget          (character lines)
--   narratorWidget -> Canvas/DialogueBoxWidget_Narrator (narrator prose; wider, no portrait)
--   dialogRunner   -> Runner (DialogueRunner3D, asset = Lanterns_and_Lies_Expanded_AllAssets)
--   background     -> Canvas/Background  (single full-screen Quad)
--
-- Both widgets bind to the same Runner via their Runner Path property, so
-- the engine drives both with the same line/choice data. Only one is
-- visible at a time, swapped in OnLineChanged based on speaker id. Choice
-- buttons in both widgets share the same choice indexing, so a stray A
-- press on a hidden but focused button still selects the correct option.
--
-- To remap a scene-state to a different texture, edit BACKGROUND_BY_EVENT
-- below. Texture asset names are the names that appear in the asset
-- browser (no path, no extension).

seaSpyTwoMission = {}

-- ---------------------------------------------------------------------------
-- Background texture lookup. Add/remove entries to retarget scenes.
-- Any event name not present here leaves the current background unchanged.
-- ---------------------------------------------------------------------------

local BACKGROUND_BY_EVENT = {
    -- Mission 1: castle exterior + immediate interior.
    ["FSM_SetState_Mission1_GateApproach"]     = "CastleFrontGate_BG",
    ["FSM_SetState_Mission1_Kitchen"]          = "KitchenServantArea",
    ["FSM_SetState_Mission1_Courtyard"]        = "CastleCourtyard",

    -- Mission 2: castle interior + escape sequences.
    ["FSM_SetState_Mission2_RoyalHall"]        = "NobleAudienceChamber",
    ["FSM_SetState_Mission2_Archives"]         = "ClerkRecordsRoom",
    ["FSM_SetState_Mission2_WatchTower"]       = "WatchTower",
    ["FSM_SetState_Mission2_SecretPassage"]    = "SecretPassage",
    ["FSM_SetState_Mission2_WindowGarden"]     = "CastleInide_Hall_Windows_SM",
    ["FSM_SetState_Mission2_AlarmEscape"]      = "AlarmScene",
    ["FSM_SetState_Mission2_JunglePath"]       = "JunglePath",
    ["FSM_SetState_Mission2_RiverDockEscape"]  = "RiverDockEscape",

    -- Loss-state cinematics. Dialogue ends one line after the event fires,
    -- so these only flash for that final line — fine as a beat. Comment
    -- any line out to leave the previous background showing through.
    ["Loss_GuardAlarm_PlayerCaptured"]         = "PrisonCell",
    ["Loss_GongAlarm_AllGuardsSpawn"]          = "AlarmScene",
    ["Loss_BirdScreamsSpy"]                    = "AlarmScene",
    ["Loss_PickleJarAlarm"]                    = "AlarmScene",
    -- (Loss_CaptainArrestsPlayer / Loss_PlayerTripsInJungle /
    --  Loss_SmugglerLeavesWithoutPlayer fire in scenes that already have
    --  an appropriate background — leave their current state showing.)
}

-- The background shown at scene start / between conversations. Must match
-- the texture initially set on the Background Quad in the scene.
local INITIAL_BACKGROUND = "CastleFrontGate_BG"

-- ---------------------------------------------------------------------------
-- Properties
-- ---------------------------------------------------------------------------

function seaSpyTwoMission:GatherProperties()
    return {
        { name = "pressAText",     type = DatumType.Widget },
        { name = "dialogWidget",   type = DatumType.Widget },
        { name = "narratorWidget", type = DatumType.Widget },
        { name = "dialogRunner",   type = DatumType.Node   },
        { name = "background",     type = DatumType.Widget },
    }
end

local NARRATOR_SPEAKER_ID = "narrator"

-- ---------------------------------------------------------------------------
-- Lifecycle (idle -> talking -> idle)
-- ---------------------------------------------------------------------------

function seaSpyTwoMission:Start()
    self.state = "idle"
    self.choiceJustSelected = false
    self.lastEventName = nil
    self.activeWidget = nil

    self:_HideBothWidgets()
    if self.pressAText ~= nil then self.pressAText:SetVisible(true) end

    self:_SetBackground(INITIAL_BACKGROUND)

    if self.dialogRunner ~= nil then
        -- Same-frame double-advance guard: when A activates a focused choice
        -- button (engine handles ChooseDialogueOption itself), this script's
        -- A-press detection also fires that frame. The flag suppresses the
        -- spurious ContinueDialogue that would skip the response line.
        self.dialogRunner:ConnectSignal("OnChoiceSelected", self, function(self)
            self.choiceJustSelected = true
        end)

        self.dialogRunner:ConnectSignal("OnDialogueEvent", self, function(self, eventName)
            self:OnDialogueEvent(eventName)
        end)

        -- Hide portrait + speaker label on narrator lines so prose narration
        -- isn't framed like a character is speaking.
        self.dialogRunner:ConnectSignal("OnLineChanged", self, function(self, speakerId, text, locKey)
            self:OnLineChanged(speakerId)
        end)
    end
end

function seaSpyTwoMission:OnLineChanged(speakerId)
    local target = (speakerId == NARRATOR_SPEAKER_ID) and self.narratorWidget or self.dialogWidget
    self:_ShowWidget(target)
end

function seaSpyTwoMission:_ShowWidget(target)
    if target == self.activeWidget then return end
    if self.dialogWidget   ~= nil and self.dialogWidget   ~= target then self.dialogWidget:SetVisible(false)   end
    if self.narratorWidget ~= nil and self.narratorWidget ~= target then self.narratorWidget:SetVisible(false) end
    if target ~= nil then target:SetVisible(true) end
    self.activeWidget = target
end

function seaSpyTwoMission:_HideBothWidgets()
    if self.dialogWidget   ~= nil then self.dialogWidget:SetVisible(false)   end
    if self.narratorWidget ~= nil then self.narratorWidget:SetVisible(false) end
    self.activeWidget = nil
end

function seaSpyTwoMission:Tick(deltaTime)
    if self.dialogRunner == nil then return end

    local aPressed = Input.IsGamepadButtonJustDown(Gamepad.A)

    if self.state == "idle" then
        if aPressed then
            self.state = "talking"
            if self.pressAText ~= nil then self.pressAText:SetVisible(false) end
            -- StartDialogue advances to the first line synchronously, which
            -- fires OnLineChanged and reveals the right widget for that
            -- speaker. No need to pre-show either one here.
            self.dialogRunner:StartDialogue()
        end

    elseif self.state == "talking" then
        if aPressed
           and self.dialogRunner:GetNumChoices() == 0
           and not self.choiceJustSelected
        then
            self.dialogRunner:ContinueDialogue()
        end

        if not self.dialogRunner:IsDialogueRunning() then
            self.state = "idle"
            if self.pressAText ~= nil then self.pressAText:SetVisible(true) end
            self:_HideBothWidgets()
            self:_SetBackground(INITIAL_BACKGROUND)  -- reset for replay
        end
    end

    self.choiceJustSelected = false
end

function seaSpyTwoMission:Stop()
    if self.dialogRunner ~= nil then
        self.dialogRunner:DisconnectSignal("OnChoiceSelected", self)
        self.dialogRunner:DisconnectSignal("OnDialogueEvent",  self)
        self.dialogRunner:DisconnectSignal("OnLineChanged",    self)
    end
    self:_HideBothWidgets()
    if self.pressAText ~= nil then self.pressAText:SetVisible(true) end
end

-- ---------------------------------------------------------------------------
-- Background swap
-- ---------------------------------------------------------------------------

function seaSpyTwoMission:_SetBackground(textureName)
    if self.background == nil or textureName == nil then return end
    local tex = LoadAsset(textureName)
    if tex == nil then
        Log.Warning("[Lanterns] background texture not found: " .. tostring(textureName))
        return
    end
    self.background:SetTexture(tex)
end

function seaSpyTwoMission:_TrySwapBackground(eventName)
    local texName = BACKGROUND_BY_EVENT[eventName]
    if texName == nil then return false end
    self:_SetBackground(texName)
    return true
end

-- ---------------------------------------------------------------------------
-- Event dispatch
-- ---------------------------------------------------------------------------

function seaSpyTwoMission:OnDialogueEvent(eventName)
    self.lastEventName = eventName

    Log.Debug(string.format(
        "[Lanterns] event=%s mission=%d suspicion=%d castle_access=%s ledger_found=%s myna_trust=%d",
        tostring(eventName),
        self.dialogRunner:GetInt("mission", 1),
        self.dialogRunner:GetInt("suspicion", 0),
        tostring(self.dialogRunner:GetBool("castle_access", false)),
        tostring(self.dialogRunner:GetBool("ledger_found", false)),
        self.dialogRunner:GetInt("myna_trust", 0)))

    -- Background swap first (covers all FSM states + 4 loss cinematics).
    self:_TrySwapBackground(eventName)

    -- Inventory.
    if     eventName == "Inventory_Add_KitchenDisguise" then self:_StubInventoryAdd("KitchenDisguise")
    elseif eventName == "Inventory_Add_TreatyLedger"    then self:_StubInventoryAdd("TreatyLedger")

    -- World reveals (NPCs + interactables).
    elseif eventName == "SpawnNPC_RoyalMessenger"      then self:_StubNPC("spawn",  "RoyalMessenger")
    elseif eventName == "RevealNPC_PickleInformant"    then self:_StubNPC("reveal", "PickleInformant")
    elseif eventName == "RevealInteractable_PickleJar" then self:_StubReveal("PickleJar")

    -- Audio / camera.
    elseif eventName == "PlaySFX_TinyGongSuccess"     then self:_StubSFX("TinyGongSuccess")
    elseif eventName == "Camera_PanToSuspiciousCloud" then self:_StubCamera("SuspiciousCloud")

    -- Suspicion (variable is incremented by variableOp on the line node;
    -- this event is the visual pip animation hook).
    elseif eventName == "SuspicionPip_AddOne" then self:_StubSuspicionPip()

    -- Mission progression. Gatecrasher is a M1->M2 transition, NOT an
    -- ending — the dialogue keeps running into m2_start_event.
    elseif eventName == "MissionComplete_Gatecrasher"     then self:_StubMissionComplete("Gatecrasher")
    elseif eventName == "Ending_Good_TreatySaved"         then self:_StubEndingGood("TreatySaved")
    elseif eventName == "Ending_Best_NewFestivalUnlocked" then self:_StubEndingBest("NewFestivalUnlocked")

    -- Loss endings.
    elseif eventName == "Loss_GuardAlarm_PlayerCaptured"     then self:_StubLoss("GuardAlarm_PlayerCaptured")
    elseif eventName == "Loss_PlayerFallsIntoShrub"          then self:_StubLoss("PlayerFallsIntoShrub")
    elseif eventName == "Loss_GongAlarm_AllGuardsSpawn"      then self:_StubLoss("GongAlarm_AllGuardsSpawn")
    elseif eventName == "Loss_CookThrowsLadle"               then self:_StubLoss("CookThrowsLadle")
    elseif eventName == "Loss_PeacockDuel"                   then self:_StubLoss("PeacockDuel")
    elseif eventName == "Loss_ArchiveShelfCollapse"          then self:_StubLoss("ArchiveShelfCollapse")
    elseif eventName == "Loss_CaptainArrestsPlayer"          then self:_StubLoss("CaptainArrestsPlayer")
    elseif eventName == "Loss_BirdScreamsSpy"                then self:_StubLoss("BirdScreamsSpy")
    elseif eventName == "Loss_PickleJarAlarm"                then self:_StubLoss("PickleJarAlarm")
    elseif eventName == "Loss_MangoTestifiesAgainstPlayer"   then self:_StubLoss("MangoTestifiesAgainstPlayer")
    elseif eventName == "Loss_PlayerTripsInJungle"           then self:_StubLoss("PlayerTripsInJungle")
    elseif eventName == "Loss_SmugglerLeavesWithoutPlayer"   then self:_StubLoss("SmugglerLeavesWithoutPlayer")

    -- FSM events are handled entirely by _TrySwapBackground above; no stub needed.
    elseif string.sub(tostring(eventName), 1, 4) == "FSM_" then
        -- nothing (background already swapped, or event has no mapping)

    else
        Log.Warning("[Lanterns] unhandled event: " .. tostring(eventName))
    end
end

-- ---------------------------------------------------------------------------
-- Stubs. Each is a single Log line; fill in when the Mission addon lands.
-- ---------------------------------------------------------------------------

function seaSpyTwoMission:_StubInventoryAdd(item)
    Log.Debug("[Lanterns] TODO inventory: add '" .. item .. "'.")
end

function seaSpyTwoMission:_StubNPC(action, who)
    Log.Debug("[Lanterns] TODO npc: " .. action .. " '" .. who .. "'.")
end

function seaSpyTwoMission:_StubReveal(target)
    Log.Debug("[Lanterns] TODO reveal: enable interactable '" .. target .. "'.")
end

function seaSpyTwoMission:_StubSFX(clip)
    Log.Debug("[Lanterns] TODO sfx: play '" .. clip .. "'.")
end

function seaSpyTwoMission:_StubCamera(move)
    Log.Debug("[Lanterns] TODO camera: '" .. move .. "'.")
end

function seaSpyTwoMission:_StubSuspicionPip()
    Log.Debug(string.format("[Lanterns] TODO suspicion HUD: pip animation (now %d).",
        self.dialogRunner:GetInt("suspicion", 0)))
end

function seaSpyTwoMission:_StubMissionComplete(name)
    Log.Debug("[Lanterns] TODO mission-complete: '" .. name .. "' (transition, not ending).")
end

function seaSpyTwoMission:_StubEndingGood(name)
    Log.Debug("[Lanterns] TODO ending GOOD: '" .. name .. "'.")
    Dialogue.SetGlobalBool("lanterns_good_ending", true)
end

function seaSpyTwoMission:_StubEndingBest(name)
    Log.Debug("[Lanterns] TODO ending BEST: '" .. name .. "'.")
    Dialogue.SetGlobalBool("lanterns_good_ending", true)
    Dialogue.SetGlobalBool("lanterns_best_ending", true)
end

function seaSpyTwoMission:_StubLoss(reason)
    Log.Warning("[Lanterns] LOSS: " .. reason .. " — TODO fail-state UI / restart.")
end
