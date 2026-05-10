-- startTalking.lua
--
-- Drives the gate-guard dialogue from gamepad input and reacts to the
-- runner's end-state events. Press A to start; press A while talking to
-- advance lines; the widget hides itself when the conversation ends. The
-- four end events fired by the dialogue (see Sample.dialogue) demonstrate
-- the standard pattern for branching game-state reactions:
--
--   PlayerEntered   — peaceful entry, gates open
--   GuardBribed     — guard waved through but suspicious
--   GuardAttacks    — combat triggered, guard hostile
--   PlayerFled      — player walked away from confrontation
--
-- Wire pressAText, dialogWidget, and dialogRunner to scene nodes via the
-- inspector. Optional: wire the gates / arena trigger / fade overlay
-- references for visible reactions in your scene.

startTalking = {}

function startTalking:GatherProperties()
    return {
        { name = "pressAText",   type = DatumType.Widget },
        { name = "dialogWidget", type = DatumType.Widget },
        { name = "dialogRunner", type = DatumType.Node   },

        -- Optional reaction targets. Wire any subset; nil entries are
        -- skipped. These are demo hooks — replace with whatever your
        -- scene needs to react to each ending.
        { name = "gatesNode",    type = DatumType.Node   },  -- toggled visible/animated open on PlayerEntered
        { name = "arenaTrigger", type = DatumType.Node   },  -- enabled on GuardAttacks (combat encounter)
        { name = "fadeOverlay",  type = DatumType.Widget },  -- shown on PlayerFled / Combat for screen fade
    }
end

-- ---------------------------------------------------------------------------
-- Dialogue lifecycle (idle -> talking -> idle)
-- ---------------------------------------------------------------------------

function startTalking:Start()
    self.state = "idle"
    self.choiceJustSelected = false
    self.lastEnding = nil  -- recorded by the event handler so other systems
                           -- can ask: "how did the last conversation end?"

    if self.dialogWidget ~= nil then self.dialogWidget:SetVisible(false) end
    if self.pressAText   ~= nil then self.pressAText:SetVisible(true)    end

    if self.dialogRunner ~= nil then
        -- Suppress same-frame double-advance: when A picks a choice via the
        -- engine's Button activation, also fires this script's A-press
        -- detection. The flag tells our advance check to skip that frame.
        self.dialogRunner:ConnectSignal("OnChoiceSelected", self, function(self)
            self.choiceJustSelected = true
        end)

        -- Route every dialogue event through one handler. The runner emits
        -- this whenever an Event-type node fires (good_ending, bribe_ending,
        -- attack_ending, flee_ending in Sample.dialogue).
        self.dialogRunner:ConnectSignal("OnDialogueEvent", self, function(self, eventName)
            self:OnDialogueEvent(eventName)
        end)
    end
end

function startTalking:Tick(deltaTime)
    if self.dialogRunner == nil then return end

    local aPressed = Input.IsGamepadButtonJustDown(Gamepad.A)

    if self.state == "idle" then
        if aPressed then
            self.state = "talking"
            if self.pressAText   ~= nil then self.pressAText:SetVisible(false)  end
            if self.dialogWidget ~= nil then self.dialogWidget:SetVisible(true) end
            self.dialogRunner:StartDialogue()
        end

    elseif self.state == "talking" then
        -- Only advance when no choices are pending and no choice was selected
        -- this frame. Engine Button.Tick handles A-on-focused-choice itself.
        if aPressed
           and self.dialogRunner:GetNumChoices() == 0
           and not self.choiceJustSelected
        then
            self.dialogRunner:ContinueDialogue()
        end

        if not self.dialogRunner:IsDialogueRunning() then
            self.state = "idle"
            if self.pressAText   ~= nil then self.pressAText:SetVisible(true)   end
            if self.dialogWidget ~= nil then self.dialogWidget:SetVisible(false) end
        end
    end

    self.choiceJustSelected = false
end

function startTalking:Stop()
    if self.dialogRunner ~= nil then
        self.dialogRunner:DisconnectSignal("OnChoiceSelected", self)
        self.dialogRunner:DisconnectSignal("OnDialogueEvent",  self)
    end
    if self.dialogWidget ~= nil then self.dialogWidget:SetVisible(false) end
    if self.pressAText   ~= nil then self.pressAText:SetVisible(true)    end
end

-- ---------------------------------------------------------------------------
-- Reactions to dialogue end-events
--
-- Each of these is a thin demo: log + a sample scene reaction. Replace
-- the scene reactions with whatever your game needs (spawn enemies, play
-- music, transition scenes, give the player items, etc.). The pattern —
-- one named handler per event — scales cleanly.
-- ---------------------------------------------------------------------------

function startTalking:OnDialogueEvent(eventName)
    self.lastEnding = eventName
    Log.Debug(string.format("startTalking: dialogue event '%s' (gold=%d, friendly=%s, lied=%s)",
        eventName,
        self.dialogRunner:GetInt("gold", 0),
        tostring(self.dialogRunner:GetBool("guard_friendly", false)),
        tostring(self.dialogRunner:GetBool("lied_about_origin", false))))

    if eventName == "PlayerEntered" then
        self:OnPlayerEntered()
    elseif eventName == "GuardBribed" then
        self:OnGuardBribed()
    elseif eventName == "GuardAttacks" then
        self:OnGuardAttacks()
    elseif eventName == "PlayerFled" then
        self:OnPlayerFled()
    else
        Log.Warning("startTalking: unhandled dialogue event '" .. tostring(eventName) .. "'")
    end
end

-- Peaceful entry. Open the gates, leave the guard friendly.
function startTalking:OnPlayerEntered()
    Log.Debug("startTalking: gates opening — peaceful entry granted.")
    if self.gatesNode ~= nil then
        -- Demo: hide the gate node so the player can walk through. Real
        -- scenes might trigger an animation, play a creak SFX, etc.
        self.gatesNode:SetVisible(false)
    end
end

-- Bribe accepted. Gates open but the guard isn't your friend; flag it for
-- consequences later (e.g. wanted poster, raised prices, lower trust).
function startTalking:OnGuardBribed()
    Log.Debug("startTalking: bribe accepted — gates open but guard is wary.")
    if self.gatesNode ~= nil then
        self.gatesNode:SetVisible(false)
    end
    -- Persist a global flag so other parts of the game can react. The global
    -- Dialogue store is shared across all DialogueRunner3D instances.
    Dialogue.SetGlobalBool("kingdom_bribed_entry", true)
end

-- Combat triggered. Activate the encounter trigger and flash the screen.
function startTalking:OnGuardAttacks()
    Log.Warning("startTalking: COMBAT — guard is attacking!")
    if self.arenaTrigger ~= nil then
        self.arenaTrigger:SetVisible(true)
        -- In practice you'd call a method on the trigger here:
        --   self.arenaTrigger:BeginEncounter()
    end
    if self.fadeOverlay ~= nil then
        self.fadeOverlay:SetVisible(true)
    end
    Dialogue.SetGlobalBool("kingdom_hostile", true)
end

-- Player walked away. No combat, but they're flagged as having backed down.
function startTalking:OnPlayerFled()
    Log.Debug("startTalking: player fled — no combat, gates remain shut.")
    if self.fadeOverlay ~= nil then
        self.fadeOverlay:SetVisible(true)
    end
    Dialogue.SetGlobalBool("fled_from_guard", true)
end
