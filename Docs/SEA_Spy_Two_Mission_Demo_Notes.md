# SEA Spy Two-Mission Dialogue Demo Notes

## Asset / Image Table

| Asset ID | Type | Description | Suggested States / Variants |
|---|---|---|---|
| Raya_Neutral | Character portrait | South East Asian spy protagonist, 1760 period outfit, travel cloak/sash, clever expression | Neutral, confident |
| Raya_Sneaky | Character portrait | Same character, subtle spy pose, half-smile | Sneaky, suspicious |
| Guard_Idle | Character portrait | Castle gate guard with ornate but slightly silly official helmet | Idle |
| Guard_Happy | Character portrait | Guard pleased, proud, easily flattered | Happy |
| Guard_Suspicious | Character portrait | Guard squinting, hand near spear | Suspicious |
| Guard_Mad | Character portrait | Guard offended, helmet polished too much | Angry |
| Guard_Attack | Character portrait | Guard calling reinforcements / raising spear | Attack / alarm |
| Cook_Idle | Character portrait | Auntie Sari, castle cook, stern but funny | Idle |
| Cook_Happy | Character portrait | Auntie Sari approving, holding apron or dumpling | Happy |
| Cook_Mad | Character portrait | Auntie Sari weaponizing ladle | Angry |
| Prince_Nervous | Character portrait | Prince Kawi, young royal, anxious, missing one shoe | Nervous |
| Prince_Happy | Character portrait | Prince relieved and hopeful | Happy |
| Prince_Offended | Character portrait | Prince offended in an overly delicate way | Offended |
| Myna_Idle | Character portrait | Myna bird named Mango near palace window | Idle |
| Myna_Happy | Character portrait | Bird pleased / smug | Happy |
| Myna_Mad | Character portrait | Bird screaming accusation | Angry |
| BG_CastleGate_Day | Background | Humid castle gate, tropical 1760 SEA-inspired architecture, guards, mango inspection table | Mission 1 start |
| BG_OuterCourtyard | Background | Castle courtyard, peacock, gong, banners, warm daylight | Mission 1 mid |
| BG_CastleKitchen | Background | Busy palace kitchen, pots, mangoes, soup, apron hook | Mission 1 kitchen / Mission 2 kitchen |
| BG_RoyalHall | Background | Royal interior hall, carved wood, textiles, treaty table | Mission 2 start |
| BG_Archives | Background | Dusty archive shelves, scrolls, ink, ledger shelves | Mission 2 archive branch |
| BG_WindowGarden | Background | Window garden with myna bird perch and ceremonial pickle jar | Mission 2 final clue |
| Prop_SpiceToken | Prop | Sealed spice token used as a spy credential | Optional item |
| Prop_KitchenApron | Prop | Disguise apron from Auntie Sari | Inventory item |
| Prop_DiplomaticDumpling | Prop | Dumpling used to bribe/help with bird clue | Inventory item |
| Prop_TreatyLedger | Prop | Sticky treaty ledger hidden in pickle jar | Mission objective |
| Prop_CeremonialGong | Prop | Large gong that triggers failure if touched | Interactable / trap |
| Prop_PickleJar | Prop | Ceremonial jar hiding the treaty ledger | Revealed interactable |
| FX_SuspicionPip | UI / FX | Suspicion indicator pip or small mustache icon | Event feedback |
| SFX_TinyGongSuccess | Audio | Small success sting | Poetry branch success |
| SFX_GongAlarm | Audio | Large alarm gong | Failure branch |
| SFX_BirdSquawk | Audio | Myna squawk | Bird dialogue |
| SFX_LadleThrow | Audio | Whoosh / clang | Cook failure |

## FSM Scene States

| State ID | Purpose | Background | Key Enter Events | Exit / Transition |
|---|---|---|---|---|
| FSM_SetState_Mission1_GateApproach | Opens mission 1 at the castle gate | BG_CastleGate_Day | Load guard + Raya, lock gate, show mango inspection props | Branch to kitchen/courtyard/loss |
| FSM_SetState_Mission1_Kitchen | Kitchen infiltration path | BG_CastleKitchen | Spawn Auntie Sari, enable apron pickup | MissionComplete_Gatecrasher or Loss_CookThrowsLadle |
| FSM_SetState_Mission1_Courtyard | Courtyard infiltration path | BG_OuterCourtyard | Spawn peacock, gong, courtyard ambient | MissionComplete_Gatecrasher or peacock/gong losses |
| FSM_SetState_Mission2_RoyalHall | Opens mission 2 after gate mission success | BG_RoyalHall | Spawn Prince Kawi, show missing ledger objective | Branch to archives/kitchen/window garden |
| FSM_SetState_Mission2_Archives | Archive investigation branch | BG_Archives | Enable shelf interactions | Ledger found, return to search, or shelf collapse loss |
| FSM_SetState_Mission2_KitchenReturn | Kitchen witness branch | BG_CastleKitchen | Spawn Auntie Sari, enable dumpling reward | Bird lead or soup accusation loss |
| FSM_SetState_Mission2_WindowGarden | Myna clue / pickle jar branch | BG_WindowGarden | Spawn Mango, reveal perch, later reveal pickle jar | Ledger found or bird/jar loss |
| Ending_Good_TreatySaved | Standard good ending | BG_RoyalHall or BG_WindowGarden | Show treaty saved banner | End dialogue |
| Ending_Best_NewFestivalUnlocked | Best/comedy ending | BG_RoyalHall | Show festival unlocked / cucumber medal | End dialogue |
| Loss_GuardAlarm_PlayerCaptured | Gate loss | BG_CastleGate_Day | Spawn guards, lock player input | End dialogue / retry |
| Loss_PlayerFallsIntoShrub | Shrub comedy loss | BG_OuterCourtyard | Play shrub dive animation | End dialogue / retry |
| Loss_GongAlarm_AllGuardsSpawn | Gong trap loss | BG_OuterCourtyard | Play gong alarm, spawn guards | End dialogue / retry |
| Loss_CookThrowsLadle | Kitchen loss | BG_CastleKitchen | Ladle throw animation | End dialogue / retry |
| Loss_PeacockDuel | Courtyard loss | BG_OuterCourtyard | Peacock attack / feather burst | End dialogue / retry |
| Loss_ArchiveShelfCollapse | Archives loss | BG_Archives | Shelf collapse / scroll pile | End dialogue / retry |
| Loss_SoupDeclaredInnocent | Soup accusation loss | BG_CastleKitchen | Cook calls guards | End dialogue / retry |
| Loss_BirdScreamsSpy | Bird interrogation loss | BG_WindowGarden | Bird alarm squawk | End dialogue / retry |
| Loss_PickleJarAlarm | Pickle jar smash loss | BG_WindowGarden | Jar smash, alarm | End dialogue / retry |
| Loss_MangoTestifiesAgainstPlayer | Final betrayal loss | BG_RoyalHall | Bird testimony gag | End dialogue / retry |

## Event Signals Used in Dialogue

- `FSM_SetState_Mission1_GateApproach`
- `FSM_SetState_Mission1_Kitchen`
- `FSM_SetState_Mission1_Courtyard`
- `FSM_SetState_Mission2_RoyalHall`
- `FSM_SetState_Mission2_Archives`
- `FSM_SetState_Mission2_KitchenReturn`
- `FSM_SetState_Mission2_WindowGarden`
- `PlaySFX_TinyGongSuccess`
- `Camera_PanToSuspiciousCloud`
- `SuspicionPip_AddOne`
- `Inventory_Add_KitchenDisguise`
- `MissionComplete_Gatecrasher`
- `QuestMarker_Show_LeftShoe`
- `Inventory_Add_DiplomaticDumpling`
- `RevealInteractable_PickleJar`
- `Inventory_Add_TreatyLedger`
- `Ending_Good_TreatySaved`
- `Ending_Best_NewFestivalUnlocked`
- `Loss_GuardAlarm_PlayerCaptured`
- `Loss_PlayerFallsIntoShrub`
- `Loss_GongAlarm_AllGuardsSpawn`
- `Loss_CookThrowsLadle`
- `Loss_PeacockDuel`
- `Loss_ArchiveShelfCollapse`
- `Loss_SoupDeclaredInnocent`
- `Loss_BirdScreamsSpy`
- `Loss_PickleJarAlarm`
- `Loss_MangoTestifiesAgainstPlayer`

## Mission Summary

Mission 1, **Gatecrasher**, teaches branching dialogue and infiltration. The player can talk past the guard, recover from bad lies, get a kitchen disguise, or fail through alarm/comedy branches.

Mission 2, **The Ledger and the Loud Bird**, demonstrates multi-scene investigation. The player questions the prince, searches archives/kitchen/bird lead, finds the treaty ledger, then chooses a normal good ending, best comedy ending, or final loss.
