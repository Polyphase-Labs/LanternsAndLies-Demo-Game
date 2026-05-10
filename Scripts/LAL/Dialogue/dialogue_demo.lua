-- Debug helper. Attach to ANY node; the script finds the DialogueRunner3D
-- by name from the world. Does NOT start the conversation — pair with
-- startTalking.lua (or set the Runner's Auto Start property) to drive it.
--
-- Polyphase scripts are tables with :Start() / :Tick(dt).

dialogue_demo = {}

local function ResolveRunner(self)
    -- Prefer world-level lookup so the script doesn't care where it's
    -- attached. Falls back to a descendant search.
    local world = self:GetWorld()
    if world ~= nil then
        local n = world:FindNode("Runner")
        if n ~= nil then return n end
    end
    return self:FindChild("Runner", true)
end

function dialogue_demo:Start()
    self.runner = ResolveRunner(self)
    if self.runner == nil then
        Log.Warning("dialogue_demo: no node named 'Runner' in this scene. "
                 .. "Add a DialogueRunner3D and rename it to 'Runner'.")
        return
    end

    -- Per-instance event listener: prints when an event-type node fires.
    self.runner:ConnectSignal("OnDialogueEvent", self, function(self, eventName)
        Log.Debug("dialogue_demo: event fired -> " .. tostring(eventName))
    end)

    -- Global Dialogue.OnEvent listener catches every dispatched event
    -- regardless of which DialogueRunner3D produced it.
    self.eventListenerId = Dialogue.OnEvent("*", function(name, asset)
        Log.Debug(string.format("dialogue_demo: global event '%s' from %s", name, asset))
    end)
end

function dialogue_demo:Tick(dt)
    if self.runner == nil then return end

    -- F1: print runner state to the console.
    if Input.IsKeyJustDown(Key.F1) or Input.IsGamepadButtonJustDown(Gamepad.A) then
        Log.Debug(string.format(
            "speaker=%s text=%s choices=%d met_guard=%s rep=%d",
            self.runner:GetCurrentSpeaker(),
            self.runner:GetCurrentText(),
            self.runner:GetNumChoices(),
            tostring(self.runner:GetBool("met_guard", false)),
            self.runner:GetInt("rep", 0)))
    end

    -- F5: restart the conversation. Only useful if a conversation has already
    -- started; otherwise it just begins one.
    if Input.IsKeyJustDown(Key.F5) then
        self.runner:StartDialogue()
    end
end

function dialogue_demo:Stop()
    if self.eventListenerId ~= nil then
        Dialogue.OffEvent(self.eventListenerId)
        self.eventListenerId = nil
    end
end
