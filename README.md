# Forge of Living Blades

An action roguelike for Roblox. You parry to break posture, you execute the broken enemy,
and you reforge your sword into a new fighting style at blood altars.

This folder holds a complete, buildable project. The world, the HUD and the enemies are made
by code, so you do not place parts by hand.

---

## 1. What is in this folder

```
default.project.json              Rojo project file
src/ReplicatedStorage/
  Config.lua                      all tuning numbers
  SwordData.lua                   the four blade styles
src/ServerScriptService/
  ServerMain.server.lua           start order and the main loop
  Modules/
    Net.lua                       remote events and messages
    Progress.lua                  DataStore save: ichor, mastery, blueprints
    Run.lua                       state of one try: blood, blade, posture
    Enemy.lua                     Husk model and enemy brain
    Combat.lua                    attacks, parry, posture, stagger, reforge
    Dungeon.lua                   three rooms, doors, forge, altars
    Altar.lua                     forge and blood altar menus
src/StarterPlayer/StarterPlayerScripts/
  ClientMain.client.lua           HUD, F key, parry button
```

---

## 2. The two design answers

### How the sword changes the play style

| Blade | Cuts | Guard | Play style |
|---|---|---|---|
| First Breath | balanced, 18 damage, 80 degree arc | longest parry window (1.0) | Learn the fight. Parry often, punish the break. |
| Ember Edge | heavy, 27 damage, 36 posture | short parry window (0.6) | Attack until the enemy breaks. You must not trade blows. |
| Frost Vigil | light, 12 damage, 160 degree arc, slows | long window (0.9) | Control a group. Sweep, slow, step back, parry. |
| Echo Thorn | two fast cuts, low posture damage | medium window (0.8) | Hit and run. Many small hits, no long trade. |

The parry window is the rule that ties damage to defence. The blades with the most damage
have the worst guard. The blade with the widest arc has the least damage.

### What persists between tries

| Lost on death | Kept forever |
|---|---|
| blood | ichor |
| the forged blade (back to First Breath) | sword blueprints bought at the forge |
| room progress, kills | master (Temper) levels: longer parry, more posture damage, more guard |
| | the count of completed runs |

So each death gives ichor. Ichor buys a blueprint at the forge. The next try can reforge into
that blueprint. This is the meta loop.

---

## 3. Install: option A, Rojo (fast)

1. Install [Rojo](https://rojo.space) and the Rojo plugin for Roblox Studio.
2. Open a terminal in this folder.
3. Run `rojo serve`.
4. Open Roblox Studio on an empty Baseplate.
5. Click **Rojo** in the plugin bar, then **Connect**.
6. Done. The scripts are in the right place.

## 4. Install: option B, copy by hand

1. In Studio, delete the Baseplate. The game builds its own floor.
2. Make these objects. The class must be exact.

```
ReplicatedStorage
  Config            ModuleScript   <- src/ReplicatedStorage/Config.lua
  SwordData         ModuleScript   <- src/ReplicatedStorage/SwordData.lua

ServerScriptService
  ServerMain        Script         <- src/ServerScriptService/ServerMain.server.lua
  Modules           Folder
    Net             ModuleScript   <- src/ServerScriptService/Modules/Net.lua
    Progress        ModuleScript
    Run             ModuleScript
    Enemy           ModuleScript
    Combat          ModuleScript
    Dungeon         ModuleScript
    Altar           ModuleScript

StarterPlayer
  StarterPlayerScripts
    ClientMain      LocalScript    <- src/StarterPlayer/StarterPlayerScripts/ClientMain.client.lua
```

3. Paste each file into the object with the same name.

---

## 5. First test in Studio

1. Home tab, **Game Settings**, **Security**, turn on **Enable Studio Access to API Services**.
   Without this, the game still runs, but ichor is not saved.
2. Press **Play** (F5).
3. Click with the sword equipped to cut. Press **F** to parry.
4. Open the door and walk to room 2. Three Husks wake up.

### How to check the parry

1. Let a Husk come close. Its blade turns bright red. This is the telegraph, 0.6 seconds.
2. Press **F** when the blade is red and face the Husk.
3. A good parry shows **PARRY**, pushes the Husk back, and takes 55 posture from it.
4. Repeat. At zero posture the Husk turns white and falls to its knees. Hit it now for 3x damage.
5. Press **F** too early or look away and the hit lands on you. Your own guard bar drops.

### The loop to check

1. Clear room 2: a door opens and you get 4 ichor.
2. In room 2 there is a blood altar. You have blood from the kills. Reforge into Ember Edge.
3. Kill the Warden in room 3. You get 14 ichor and the run ends.
4. Die on purpose. A new run starts with First Breath. Your ichor is still there.
5. Go to the forge in room 1. Spend ichor on **Temper: Mastery +1** or on a blueprint.

---

## 6. How the code works

```
ServerMain
  Dungeon.build()        -> rooms, doors, forge, altars, enemies
  Altar.setup(world)     -> ProximityPrompts on the forge and the altars
  Heartbeat ->
    Combat.step(dt)      -> enemy brains, strikes, posture, cleanup
    Dungeon.step()       -> room cleared? open door, give ichor
    push State to each client every 0.2 s
```

Server owns every hit. The client sends only one thing: "I pressed parry".

| Action | Path |
|---|---|
| Cut | Tool.Activated (server) -> `Combat.attack` -> cone test -> `Enemy.damage` |
| Parry | F key -> `Parry` remote -> `Combat.parry` sets a 0.22 s window |
| Enemy strike | `Combat.resolveStrike` checks window + facing -> parry or damage |
| Reforge | ProximityPrompt -> `Combat.reforge` -> blood check -> new Tool |
| Permanent upgrade | ProximityPrompt -> ichor check -> `Progress.save` |

---

## 7. Tuning

Open `src/ReplicatedStorage/Config.lua`.

| Value | Effect |
|---|---|
| `ParryWindow` | base length of your guard at one press |
| `ParryPostureBreak` | posture a good parry takes from the enemy |
| `StaggerTime` | seconds an enemy stays broken |
| `ExecuteMultiplier` | damage on a broken enemy |
| `BloodPerKill`, `IchorPerRoom` | speed of the two currencies |
| `Mastery*` | size of the permanent upgrades |

Open `src/ReplicatedStorage/SwordData.lua` to change a blade or to add a fifth one.
Add it to `SwordData.order` and both the forge and the altars pick it up.

---

## 8. Next steps, in order

1. Add sword swing animations and sounds. The logic is ready; only visuals are missing.
2. Add a second enemy type with a different telegraph time and a second attack.
3. Add more rooms in `Dungeon.lua` and raise `Config.MaxRoom`.
4. Change the HP bars of the enemies to a screen-space target bar when you lock on.

---

## 9. Limits of this version

- Single player is the target. Two players share one dungeon and one door state.
- Enemies walk through walls and each other. They are not blocked by geometry.
- The Husks are parts, not rigs. No animation is possible until you change them to a rig.
- The parry window starts on your key press, so a slow connection can shorten it.
