---
name: polyphase-addon-dialogue
description: Author Polyphase dialogue content (`.dialogue` files), wire `DialogueRunner3D` + `DialogueBoxWidget` scenes, drive conversations from Lua, and route end-state events to game systems. Use this when the user wants to build a VN, add NPC dialogue, branch on choices/conditions, react to dialogue events, ship a guard / merchant / shopkeeper / cutscene encounter, or compose portraits with named expressions. Triggers on requests like "write a dialogue for X", "add an NPC conversation", "make the guard ask Y", "branch the choice on gold", "react when the player picks Z", "give him a happy/angry expression", "open the gates when they're peaceful".
---

# Polyphase Dialogue Core — Skill

Build VN-style content using the `com.polyphase.system.character.dialogue.core`
addon. The addon ships with a `DialogueAsset` graph format, a runner node,
a renderer widget, and an editor preview/validator. This skill covers what
agents need to author content end-to-end: dialogue files, scene wiring,
Lua glue, event reactions.

| Resource | What it covers |
|---|---|
| `Documentation/01-GettingStarted.md` | Install + first dialogue + scene + Lua walkthrough. |
| `Documentation/02-DialogueFormat.md` | Full `.dialogue` JSON schema — every field, every type, every operator. |
| `Documentation/03-RuntimeAPI.md` | C++ + Lua API of `DialogueRunner3D` and the global `Dialogue.*` module. Every signal documented. |
| `Documentation/04-DialogueBoxWidget.md` | Scene shape, properties, per-choice slot wiring, continue indicator, typewriter. |
| `Documentation/05-PortraitsAndExpressions.md` | Speaker portraits, per-line overrides, named expression conventions. |
| `Documentation/06-EventsAndScripting.md` | Event nodes, `OnDialogueEvent` patterns, end-state routing. |
| `Documentation/07-EditorPreview.md` | Tools → Dialogue → Open Preview, validator, asset inspector. |
| `Documentation/08-SaveLoad.md` | Scene-save integration + slot-style state I/O. |
| `Documentation/09-PlatformSupport.md` | Console safety, cross-DLL gotchas. |
| `Documentation/10-Troubleshooting.md` | Every error message we've hit, with one-line fixes. |
| `Documentation/11-Architecture.md` | Layered design, hot-reload pattern, why each piece exists. |
| `Assets/Dialogue/Sample.dialogue` (in demo project) | Castle-gate scenario with branching, portraits, all four end events. Read this before authoring anything new. |
| `Scripts/startTalking.lua` (in demo project) | Battle-tested gamepad-driven trigger script with event reactions. Copy and adapt. |

When the source disagrees with this skill, the **source wins**. Read
`Documentation/02-DialogueFormat.md` for canonical schema; read
`Documentation/03-RuntimeAPI.md` for canonical Lua/C++ API.

## When to use

Use this skill when the user wants to:

- Write a dialogue for an NPC, a cutscene, a tutorial, a quest beat.
- Add branching choices that gate on variables (gold, reputation, items).
- Wire portrait expressions to dialogue lines.
- Have the game react to how a conversation ended (combat, gates open, etc).
- Build a JRPG/VN-style dialogue box with portraits and choices.
- Persist conversation state across save/load.
- Test or preview a dialogue in the editor without playing the scene.

Don't use this skill when the user wants to:

- Modify the addon's C++ code itself — use the `polyphase-addon` skill
  instead, with this skill as background reading.
- Build a non-dialogue UI widget — use `polyphase-widget`.
- Programmatically drive the editor over REST — use `polyphase-controller`.

## Mental model

```
.dialogue file (JSON)  ──► editor importer ──► DialogueAsset (.oct, cooked)
                                                       │
                                                       ▼
DialogueRunner3D (Node3D)  ──signals──►  DialogueBoxWidget (UI renderer)
                                          │
                                          ├── Speaker  (Text)
                                          ├── Body     (Text)
                                          ├── Portrait (Quad)
                                          ├── Continue (Quad, flashes)
                                          └── Choices  (Button[])

Lua/C++ scripts  ──signals──►  Game systems (combat, quests, audio, gates)
```

Six layers, each replaceable:

1. **Author** the `.dialogue` JSON file (graph data).
2. **Import** into a `DialogueAsset` (editor does this on file drop).
3. **Run** with a `DialogueRunner3D` node — fires signals as the
   conversation progresses.
4. **Render** with a `DialogueBoxWidget` — auto-binds to the runner,
   handles input, manages portrait/choices/continue indicator.
5. **React** with scripts (Lua or C++) — listen for `OnDialogueEvent`
   and route to game systems.
6. **Persist** via scene-save (automatic) or slot-style I/O (explicit).

## Authoring `.dialogue` files

The format is JSON with a fixed schema. Drop into `Assets/Dialogue/X.dialogue`
in the project; the editor importer creates the cooked asset on next refresh.

### Minimal complete file

```json
{
    "start": "intro",
    "speakers": [
        { "id": "guard", "name": "Captain", "portrait": "Guard_Idle" }
    ],
    "nodes": [
        { "id": "intro", "type": "line", "speaker": "guard",
          "text": "Halt!",
          "choices": [
            { "id": "ok",  "text": "Sorry.",   "target": "ok_resp"  },
            { "id": "no",  "text": "Whatever.", "target": "no_resp" }
          ]
        },
        { "id": "ok_resp", "type": "line", "speaker": "guard",
          "portrait": "Guard_Happy",
          "text": "Be on your way.",
          "jumpTargetId": "end" },
        { "id": "no_resp", "type": "event", "eventName": "GuardAggro",
          "jumpTargetId": "no_resp_line" },
        { "id": "no_resp_line", "type": "line", "speaker": "guard",
          "portrait": "Guard_Mad",
          "text": "Bold of you. GUARDS!",
          "jumpTargetId": "end" },
        { "id": "end", "type": "end" }
    ]
}
```

### Node types

| Type | Purpose | Key fields |
|---|---|---|
| `line` | Speaker says something. May have choices, a jumpTargetId, or both. | `speaker`, `text`, `portrait`, `choices`, `jumpTargetId` |
| `choice` | (Reserved — uncommon. `line` with `choices` is what you usually want.) | |
| `branch` | Walks `choices` (no UI), picks first whose conditions pass. | `choices` (each has `target` + `conditions`), `jumpTargetId` (fallback) |
| `event` | Fires `OnDialogueEvent(eventName)`, then jumps. No UI. | `eventName`, `jumpTargetId` |
| `set_variable` | Side effect on entry. | `variableOp`, `jumpTargetId` |
| `jump` | Pure unconditional jump. | `jumpTargetId` |
| `end` | Terminates the conversation. | (none) |

### Key field reference

```json
{
    "id":           "<unique string>",     // required on every node
    "type":         "line | event | end | ...",
    "speaker":      "<speaker id>",        // matches an entry in graph.speakers
    "text":         "What the speaker says.",
    "portrait":     "Texture_Asset_Name",  // overrides speaker default
    "locKey":       "guard.intro",         // localization key (you resolve elsewhere)
    "tags":         ["loc:guard.intro"],
    "eventName":    "PlayerEntered",       // for type="event" only
    "jumpTargetId": "next_node_id",
    "variableOp":   { "op": "set", "var": "met", "value": true },
    "conditions":   [{ "var": "rep", "op": "ge", "value": 5 }],
    "choices": [
        {
            "id":         "polite",
            "text":       "Just passing through.",
            "target":     "polite_resp",
            "conditions": [{ "var": "gold", "op": "ge", "value": 50 }]
        }
    ]
}
```

### Conditions

```json
{ "var": "<variable name>", "op": "<op>", "value": <typed-value> }
```

Operators: `exists`, `not_exists`, `equals`/`eq`, `not_equals`/`ne`,
`greater`/`gt`, `ge`, `less`/`lt`, `le`. Numerics promote bool→int→float.
Strings compare lexicographically. Cross-type comparisons return false
(not error).

Choice-level conditions filter the choice from the player's available
list — if conditions fail, the choice is silently absent. Node-level
conditions on `branch` types pick which sub-branch to take.

### Variable operations

```json
"variableOp": { "op": "set | add | sub | toggle", "var": "name", "value": <typed-value> }
```

Variables are declared at the top of the file with defaults:

```json
"variables": [
    { "name": "gold",      "type": "int",  "default": 100 },
    { "name": "met_guard", "type": "bool", "default": false },
    { "name": "rep",       "type": "float","default": 0.0 }
]
```

The runner seeds defaults into the variable store on `StartDialogue()`.

### Speakers

```json
"speakers": [
    { "id": "guard", "name": "Captain Pasukan", "portrait": "Guard_Idle" }
]
```

The widget displays `name` (the friendly form) — runner resolves it via
`graph.speakers`. `portrait` is the speaker's default; per-line `portrait`
overrides.

## Scene setup

The standard VN-shape scene:

```
SceneRoot
├── Runner              (DialogueRunner3D)
│       Properties:
│         Dialogue Asset = <your .dialogue → DialogueAsset>
│         Auto Start     = false      (true if you want it to start on Play)
│         Use Global Store = true     (default — falls through to global vars)
│
└── UI (Canvas)
    └── DialogueBox     (DialogueBoxWidget)
        │   Properties:
        │     Runner Path             = "Runner"
        │     Speaker Child           = "Speaker"
        │     Body Child              = "Body"
        │     Choices Text Child      = "Choices"  (legacy text-list fallback)
        │     Typewriter Speed        = 40        (chars/sec; 0 = instant)
        │     Choices                 = [Choice0, Choice1, Choice2, Choice3]  (array)
        │     Portrait Quad           = Portrait
        │     Continue Indicator      = ContinueArrow
        │     Continue Indicator Period = 0.6     (full on→off cycle in seconds)
        │
        ├── Speaker        (Text)         ← Font set
        ├── Body           (Text)         ← Font set
        ├── Portrait       (Quad)
        ├── ContinueArrow  (Quad)
        ├── Choice0        (Button)       ← Font set on inner Text
        ├── Choice1        (Button)
        ├── Choice2        (Button)
        └── Choice3        (Button)
```

Wire 4 choice slots if any node in your dialogue has 4 choices (count the
max). The widget hides slots beyond the current node's choice count.

## Lua patterns

### Start a conversation on input

```lua
myScript = {}

function myScript:GatherProperties()
    return {
        { name = "dialogRunner", type = DatumType.Node },
    }
end

function myScript:Start()
    if self.dialogRunner == nil then return end
    -- subscribe before starting so we catch OnLineChanged for the first line
    self.dialogRunner:ConnectSignal("OnDialogueEvent", self, function(self, eventName)
        self:OnDialogueEvent(eventName)
    end)
end

function myScript:Tick(dt)
    if self.dialogRunner == nil then return end
    if Input.IsGamepadButtonJustDown(Gamepad.A) and not self.dialogRunner:IsDialogueRunning() then
        self.dialogRunner:StartDialogue()
    end
end
```

### Advance / pick choices

The widget handles input on its own when wired correctly:

- Engine `Button.Activated` (mouse / keyboard / gamepad A on focused
  button) → calls `runner:ChooseDialogueOption(i)` automatically.
- Number keys 1-9 (keyboard fallback) → `ChooseDialogueOption` directly.
- Configurable `Advance Key` (default Space) → `ContinueDialogue` when
  no choices are pending.

For console-only input where there's no keyboard, drive `ContinueDialogue`
from your script:

```lua
function myScript:Tick(dt)
    if not self.dialogRunner:IsDialogueRunning() then return end

    local aPressed = Input.IsGamepadButtonJustDown(Gamepad.A)
    if aPressed
       and self.dialogRunner:GetNumChoices() == 0
       and not self.choiceJustSelected
    then
        self.dialogRunner:ContinueDialogue()
    end
    self.choiceJustSelected = false
end

function myScript:Start()
    -- Suppress same-frame double-advance: A on a focused choice button
    -- both picks the choice (engine Button → ChooseDialogueOption) AND
    -- advances past the resulting line (this script → ContinueDialogue).
    self.dialogRunner:ConnectSignal("OnChoiceSelected", self, function(self)
        self.choiceJustSelected = true
    end)
end
```

This is **critical** — without the `choiceJustSelected` guard, picking a
choice with A also advances past the response line.

### React to events

```lua
function myScript:OnDialogueEvent(eventName)
    if eventName == "PlayerEntered" then
        Gates:Open()
        Dialogue.SetGlobalBool("kingdom_arrived_peaceful", true)
    elseif eventName == "GuardAttacks" then
        Combat:Begin("guard_squad")
        Audio:Play("CombatStart")
    elseif eventName == "GuardBribed" then
        Gates:Open()
        Reputation:Adjust(-1)
    end
end
```

Or globally (any script anywhere):

```lua
local id = Dialogue.OnEvent("*", function(name, assetName)
    Log.Debug("event " .. name .. " from " .. assetName)
end)
-- Dialogue.OffEvent(id) when done
```

### Read state

```lua
runner:GetCurrentSpeaker()       -- raw id, "guard"
runner:GetCurrentSpeakerName()   -- display name, "Captain Pasukan"
runner:GetCurrentText()
runner:GetCurrentPortrait()      -- texture asset name, "Guard_Mad"
runner:GetNumChoices()
runner:GetChoiceText(0)          -- 0-indexed, filtered by conditions
runner:GetChoiceId(0)            -- the choice's "id" field

runner:SetBool("met_guard", true)
runner:GetBool("met_guard", false)
runner:SetInt("rep", 5)
runner:GetInt("rep", 0)
-- + SetFloat/GetFloat, SetString/GetString
```

Cross-conversation flags via the global store:

```lua
Dialogue.SetGlobalBool("met_king", true)
Dialogue.GetGlobalBool("met_king", false)
-- + Int/Float/String
```

## Portraits + expressions

Each speaker has a default portrait; each line can override. Named
expressions are just consistent texture asset names:

```
Guard_Idle    Guard_Happy    Guard_Mad    Guard_Attack
King_Idle     King_Sad       King_Furious
NPC_Default   NPC_Surprised  NPC_Smiling
```

Author each as a separate Texture asset in the editor with these names,
reference from `.dialogue` lines:

```json
{ "id": "stern", "type": "line", "speaker": "guard",
  "portrait": "Guard_Mad",
  "text": "I will not warn you again." },

{ "id": "calm",  "type": "line", "speaker": "guard",
  "portrait": "Guard_Idle",
  "text": "Move along now." }
```

Resolution: per-line `portrait` → speaker's `portrait` default → empty
(Quad hidden).

## End-state event pattern

The most useful idiom for dialogue-to-game-state branching: define one
named event per ending, fire it just before the final line:

```json
{ "id": "good_end",      "type": "event", "eventName": "PlayerEntered",
  "jumpTargetId": "good_end_line" },
{ "id": "good_end_line", "type": "line", "speaker": "guard",
  "portrait": "Guard_Happy", "text": "Welcome, traveler.",
  "jumpTargetId": "end" }
```

The script then routes:

```lua
function myScript:OnDialogueEvent(eventName)
    if eventName == "PlayerEntered" then
        self:OnPeacefulArrival()
    elseif eventName == "GuardAttacks" then
        self:OnHostileArrival()
    end
end
```

## Recipe pointers

| Task | Where to look |
|---|---|
| Author a new dialogue | `Documentation/02-DialogueFormat.md`. Copy `Assets/Dialogue/Sample.dialogue` as a template. |
| Wire scene UI | `Documentation/04-DialogueBoxWidget.md`. Use the layout in this skill's "Scene setup" section. |
| Add a portrait expression | `Documentation/05-PortraitsAndExpressions.md`. Import as Texture, reference by name. |
| Branch on a variable | `conditions` array on a choice. See `Documentation/02-DialogueFormat.md` operators table. |
| Modify a variable mid-conversation | `variableOp` on the relevant node. |
| React to a dialogue ending | `event` node fires named event → script's `OnDialogueEvent`. See `Documentation/06-EventsAndScripting.md`. |
| Set a cross-conversation flag | `Dialogue.SetGlobalBool` / `GetGlobalBool` from script, or `set_variable` node + global-store fall-through. |
| Step through without playing | **Tools → Dialogue → Open Preview**. See `Documentation/07-EditorPreview.md`. |
| Validate a graph | The asset inspector's `Run Validation` button. Same code path runs in the preview window's inline panel. |
| Persist runner state | `runner:SaveStream` / `LoadStream` (scene-save) or `SaveDialogueState` / `LoadDialogueState` (slot-style). See `Documentation/08-SaveLoad.md`. |
| Drive a custom UI from script | Skip the `DialogueBoxWidget`. Listen to `OnLineChanged` / `OnChoicesChanged` on the runner; build your own. |

## Critical pitfalls

These will burn you if not known up-front. Read
`Documentation/10-Troubleshooting.md` for the full list.

### File extension

The editor splits filenames at the last `.` only. **Use `.dialogue`, not
`.dialogue.json`** — the latter is interpreted as `.json`. The file
content is JSON; just use the single extension. Configure your text
editor to highlight `.dialogue` as JSON for authoring.

### Property `DatumType` for node refs

When writing your own widget that references nodes via `NodePtrWeak` or
`std::vector<NodePtrWeak>`, use `DatumType::Node`, **not** `Widget` /
`Quad` / `Text`. The engine's `Property.cpp:485` resize switch only has
a `Node` case — other node-typed datums fall through and assert in
`WeakPtr::Clear` during scene-load.

```cpp
// safe
outProps.push_back(Property(DatumType::Node, "Portrait Quad", this, &mPortraitQuad));

// crashes
// outProps.push_back(Property(DatumType::Widget, "Portrait Quad", this, &mPortraitQuad));
```

### Cross-DLL class identification

`Asset::GetType() == X::GetStaticType()` works for types defined in your
own DLL but is unreliable for engine types like `Button`, `Text`, `Quad`.
Use `Node::GetClassName()` string compare:

```cpp
if (n->GetClassName() && std::strcmp(n->GetClassName(), "Button") == 0) { ... }
```

### Same-frame choice + advance double-trigger

When the player presses gamepad A on a focused choice button:

1. Engine `Button.Tick` activates the button → `OnChoiceSelected` →
   `ChooseDialogueOption(i)` → next line.
2. Same frame, your script's `Tick` sees A held + `GetNumChoices() == 0`
   on the new line → calls `ContinueDialogue` → **skips the response**.

**Fix:** subscribe to `OnChoiceSelected` and gate your script's
`ContinueDialogue` call with a one-frame `choiceJustSelected` flag. See
`Scripts/startTalking.lua` in the demo project.

### Stale focused buttons on no-choice lines

Don't roll your own choice-display widget without clearing
`Button::sSelectedButton` and nav links between rebuilds. The engine
doesn't gate Button input on visibility, so a hidden-but-selected Button
activates on A press. The current `DialogueBoxWidget` handles this
correctly; if you replace it, replicate that logic.

### Header file extensions

Internal headers in this addon use `.hxx`, not `.h`. The engine's
addon-build script gathers `.h`/`.hpp` for compilation; addon paths
containing `.c` substrings (like `com.polyphase.system.character.dialogue.core`'s
`.character.` and `.core`) trigger a substring-match bug. Stick to
`.hxx` for your own internal headers. Engine includes (`Stream.h`,
`Plugins/...`) stay as `.h`.

## Authoring a new dialogue from scratch

When a user asks for a new dialogue, follow this sequence:

1. **Identify the speakers** — give each a stable `id` (lowercase, no
   spaces) and a friendly `name`.
2. **Identify the variables** — what state does the dialogue read /
   write? Declare each at the top with type + default.
3. **Identify the endings** — each distinct game-state outcome is a
   named event. List them: `PlayerEntered`, `GuardAttacks`, etc.
4. **Sketch the graph** — start node, branch points, side paths,
   convergences. Keep node ids descriptive (`merchant_path`,
   `bribe_accept_path`).
5. **Write the JSON** — one node per line, choices reference targets by
   id, events route to follow-up lines that show the reaction (with the
   appropriate portrait).
6. **Add per-line portrait expressions** — match the emotional beat.
7. **Validate** — check for: every `target` resolves, every speaker is
   declared, every variable is declared, every path eventually hits an
   `end` node.

The current `Assets/Dialogue/Sample.dialogue` is a worked example of
all of the above.

## Authoring matching script reactions

For each named event in the dialogue, add a handler in the script that
owns the runner reference. Pattern:

```lua
function myScript:Start()
    self.dialogRunner:ConnectSignal("OnDialogueEvent", self, function(self, eventName)
        self:OnDialogueEvent(eventName)
    end)
end

function myScript:OnDialogueEvent(eventName)
    if eventName == "PlayerEntered" then  self:OnPeacefulArrival()
    elseif eventName == "GuardBribed" then  self:OnBribedThrough()
    elseif eventName == "GuardAttacks" then  self:OnHostileArrival()
    elseif eventName == "PlayerFled" then    self:OnPlayerWalkedAway()
    end
end

-- one named handler per event keeps each reaction isolated
function myScript:OnPeacefulArrival()  ...  end
function myScript:OnBribedThrough()    ...  end
function myScript:OnHostileArrival()   ...  end
function myScript:OnPlayerWalkedAway() ...  end
```

Each handler can:

- Hide / show / animate scene nodes (gates, doors, NPCs).
- Spawn / destroy entities (combat encounter, allies).
- Trigger audio (music change, voice line, ambient).
- Set global flags via `Dialogue.SetGlobalBool` for cross-system reactions.
- Transition scenes / play camera moves.
- Update quest / progression state.

Don't put complex game logic in `.dialogue` files. Use them for the
narrative branching; let scripts drive the consequences.

## When to use the Ink importer

If the user already has Ink content (`.ink` files) and wants to convert,
the companion addon `com.polyphase.system.character.dialogue.ink` reads
compiled `.ink.json` (output of `inklecate -j foo.ink`) and produces a
`.dialogue` sidecar. The user then re-imports the `.dialogue` file with
the core importer. Two-step on purpose — keeps the Ink addon free of
cross-addon C++ linkage.

Tag conventions in Ink that the converter recognises:

```ink
The guard glares. # speaker:guard # portrait:Guard_Mad
* Polite # event:GuardCalmed
* Rude   # event:GuardAggro
```

## Where to look for the canonical source

Read these in order if you need to understand or extend the addon
itself:

1. `README.md` (addon root) — overview.
2. `Documentation/01-GettingStarted.md` — end-to-end tour.
3. `Documentation/11-Architecture.md` — layered design rationale.
4. `Source/Assets/DialogueAsset.cpp` + `DialogueJson.cpp` — the asset
   and parser.
5. `Source/Runtime/DialogueRunner.cpp` — pure runtime, no Polyphase
   dependencies beyond `Stream`.
6. `Source/Nodes/DialogueRunner3D.cpp` — Node3D wrapper, signals.
7. `Source/Widgets/DialogueBoxWidget.cpp` — UI renderer.
8. `Source/Lua/*` — Lua bindings.
9. `Assets/Dialogue/Sample.dialogue` — exemplar content.
10. `Scripts/startTalking.lua` — exemplar script.

## Checklist for a "build me a VN" request

1. ☐ Identify the speakers, get their portrait emotional set ready as
   Texture assets.
2. ☐ Author the `.dialogue` file with all branches, conditions,
   variables, events.
3. ☐ Drop the file into `Assets/Dialogue/`. The editor cooks it.
4. ☐ Build the scene: `Runner` (DialogueRunner3D) + `UI/DialogueBox`
   with Speaker/Body/Portrait/ContinueArrow/Choice0..N children.
5. ☐ Wire all properties on `DialogueBox`: Runner Path, Choices array,
   Portrait Quad, Continue Indicator.
6. ☐ Write a Lua script that calls `runner:StartDialogue()` and routes
   `OnDialogueEvent` to game systems.
7. ☐ Open the editor preview, walk every branch, fix any validator
   warnings.
8. ☐ Test in PIE: typewriter speed, choice activation, gamepad nav,
   continue indicator, portrait swaps, every ending.
9. ☐ Hook save/load if persistence matters.
10. ☐ Repeat per NPC / scene / cutscene.
