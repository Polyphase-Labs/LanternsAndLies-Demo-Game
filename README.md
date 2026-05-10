# Lanterns and Lies

A two-mission visual-novel demo for the [Polyphase Engine](https://polyphase.dev), built around the dialogue addon at `Packages/com.polyphase.system.character.dialogue.core`. The story follows **Raya**, a spy with excellent posture and questionable aliases, as she infiltrates a humid 18th-century castle to prevent an embarrassing political disaster involving a treaty, a pickle jar, and a myna bird who talks too much.

The project is intended as a working reference for content-driven dialogue games on Polyphase: branching choices, named events, scene-state-driven background swap, and a clean handoff from authored `.dialogue` graphs into Lua-driven game systems.

## Story at a glance

Two sequential missions live in a single dialogue graph. There is no `end` node between them — Mission 1's completion event flows straight into Mission 2's opening line.

- **Mission 1 — Gatecrasher.** Talk past Captain Pasukan at the gate. Pose as a spice merchant, court poet, long-lost cousin, or honest disaster-prevention specialist. Slip into the kitchen, the courtyard, or directly into a ceremonial gong (do not).
- **Mission 2 — The Ledger and the Loud Bird.** Find the missing treaty ledger before dinner. Question Auntie Sari, ransack the archives with Clerk Bima, scale the watchtower, drop into a secret passage past a sleepy dungeon guard, talk a myna bird into giving up a password, escape through the jungle or down to a river-dock smuggler.
- **Endings.** Good (truth + humidity), Best (declare it an ancient pickled-treaty ritual), or one of a dozen losses — alarms, peacock duels, archive shelf collapses, betrayal by bird.

## What it demonstrates

| Concept | Where it lives |
|---|---|
| `.dialogue` graph format (JSON) | `Lanterns_and_Lies_Expanded_AllAssets.dialogue` (root) |
| Cooked `DialogueAsset` | `Assets/LanternsAndLies/Story/Dialogues/Lanterns_and_Lies_Expanded_AllAssets.oct` |
| Two-widget swap (character vs narrator) | `Canvas/DialogueBoxWidget` and `Canvas/DialogueBoxWidget_Narrator` in the demo scene |
| Per-event background swap (single Quad, texture mapped by event) | `Scripts/LAL/Dialogue/seaSpyTwoMission.lua`, `BACKGROUND_BY_EVENT` table |
| Speaker-portrait expression system | `Assets/LanternsAndLies/Characters/<role>/<role>_<expression>.oct` |
| Gamepad input + same-frame double-advance guard | `seaSpyTwoMission.lua` `Tick`/`OnChoiceSelected` |
| Named-event routing to game systems | `seaSpyTwoMission.lua` `OnDialogueEvent` |

## Project layout

```
LanternsAndLies/
  LanternsAndLies.octp                   Polyphase project file
  Lanterns_and_Lies_Expanded_AllAssets.dialogue   Source dialogue graph
  SEA_Spy_Two_Mission_Demo.dialogue              Earlier 2-mission draft (kept for diffing)
  Assets/
    LanternsAndLies/
      Backgrounds/                       13 scene-state textures (gate, kitchen, watchtower, jungle...)
      Characters/                        Per-role portrait sets (Guard_Idle, Guard_Mad, noble_laugh, ...)
      Scenes/LantersAndLies_Demo.oct     The runnable demo scene
      Story/Dialogues/                   Cooked DialogueAsset(s)
      Media/UI/                          UI textures
  Packages/
    com.polyphase.system.character.dialogue.core/   The dialogue addon (source + docs)
  Scripts/
    LAL/Dialogue/
      seaSpyTwoMission.lua               Controller for the expanded dialogue
      startTalking.lua                   Reference controller for the original Sample dialogue
      dialogue_demo.lua                  Debug helper
    LAL/Input/                           (reserved)
  Docs/                                  Design notes
  Saves/, Settings/, Config.ini          Editor + runtime state
```

## Running it

1. Open the project in Polyphase Editor (`File → Open Project → LanternsAndLies.octp`).
2. Open `Assets/LanternsAndLies/Scenes/LantersAndLies_Demo.oct`.
3. Make sure the script `Node`'s inspector has these properties bound:
   - `pressAText` → `Canvas/PressATalk`
   - `dialogWidget` → `Canvas/DialogueBoxWidget`
   - `narratorWidget` → `Canvas/DialogueBoxWidget_Narrator`
   - `dialogRunner` → `Runner`
   - `background` → `Canvas/Background`
4. Press Play. Press **A** (gamepad) to start the conversation. A on focused choice buttons selects; A elsewhere advances.

The widget swap, background swap, and stub event handlers all run automatically from `seaSpyTwoMission.lua`.

## The Lua controller

`Scripts/LAL/Dialogue/seaSpyTwoMission.lua` is the single point of contact between the dialogue runtime and the (eventual) rest of the game. It:

- Drives the runner's lifecycle from gamepad input.
- Listens for `OnLineChanged` and toggles between the character `DialogueBoxWidget` and the narrator-styled `DialogueBoxWidget_Narrator`.
- Listens for `OnDialogueEvent` and routes 30+ named events to per-event handler stubs.
- Swaps the `Canvas/Background` Quad's texture per `FSM_SetState_*` event, using `LoadAsset(name)` and `Quad:SetTexture`.
- Connects `OnChoiceSelected` to suppress same-frame double-advance when A activates a focused choice button.

Every non-FSM event currently lands in a `_Stub*` method that just logs a TODO. Filling those in is where the upcoming Mission addon plugs in.

## Authoring more dialogue

The `.dialogue` format is plain JSON. A speaker is declared once at the top, lines reference the speaker by id and may override the portrait per-line. Choices, conditions, variable operations, and named events all live on graph nodes. See `Packages/com.polyphase.system.character.dialogue.core/Documentation/02-DialogueFormat.md` for the schema.

To add or change an event handler in this project: add a branch in `OnDialogueEvent` in `seaSpyTwoMission.lua`. To swap a background for a new scene state: add an entry to `BACKGROUND_BY_EVENT` at the top of the same file (key = event name, value = Texture asset name).

## Status

What works end-to-end:
- Both missions playable through every branch and ending.
- 13 scene-state backgrounds wired to FSM events.
- Narrator vs character widget swap.
- Replay loop (widget hides on `end`, A re-starts from `m1_scene_enter`).

What's stubbed (logs only, no in-game effect yet):
- Inventory adds (`KitchenDisguise`, `TreatyLedger`).
- Suspicion HUD pip animation.
- Quest markers and interactable reveals (`PickleJar`, etc.).
- NPC spawn/reveal (`RoyalMessenger`, `PickleInformant`).
- SFX (`TinyGongSuccess`) and camera moves (`PanToSuspiciousCloud`).
- Loss-state fail UI / restart flow.

## Roadmap

- **Mission addon.** A native Polyphase addon to formalise mission state, inventory, suspicion, quest markers, and fail/restart flow. The Lua dispatcher is shaped to forward to it without changing the dialogue file.
- **Point-and-click.** Layer interactable objects on the existing backgrounds so the player can move through scenes outside dialogue, with `.dialogue` files triggered on object/NPC contact.
- **Localisation.** `locKey` is already authored on lines that need it; needs a string-table resolver wired into the widget.

## Credits

- Story, dialogue, and art direction: project author.
- Engine: [Polyphase](https://polyphase.dev).
- Dialogue addon: `com.polyphase.system.character.dialogue.core`.
