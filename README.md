# DB-Mining

A mining job for RedM built for **MULTIcore**, built around **VORP Core** and **vorp_inventory**.


## Install

1. Copy the `DB-Mining` folder into your `resources` folder.
2. Add `ensure DB-Mining` to `server.cfg` after `vorp_core`, `vorp_inventory`, and `MULTIinventory`. 

## How it plays

1. The player uses the pickaxe item from inventory, which equips a pickaxe prop in their right hand. If `Config.Lantern` is enabled, a lantern is equipped to their belt at the same time, and removed when the pickaxe is put away.
2. They walk up to a mining spot. The prompt shows the pickaxe's current durability.
3. Pressing E starts the animation (`Config.MiningDuration`), then the skill check runs.
4. Skill check: a marker sweeps a bar. Press **Space / E / Enter** while it's in the green zone. Each stage must be hit. A miss fails the attempt.
5. On success, the server rolls a weighted reward from the location's table, checks carry capacity, and gives the items. On failure, no items are given.
6. Durability drops by `LossSuccess` or `LossFail`. At 0 the pickaxe is removed.
7. On success the spot is mined out. Its prop disappears for everyone and comes back after `respawnTime`.

## Server-side checks

The server validates every start and finish, so the client can't cheat:

- pickaxe present in inventory and not broken
- job lock per location (`onlyJob` / `job` in `Config.Locations`)
- distance to the location
- per-player cooldown
- finish must come after the minimum mining time
- carry capacity checked before any reward is given

## Files

```
DB-Mining/
├── fxmanifest.lua
├── config.lua            # everything tunable
├── client/main.lua       # prompts, blips, pickaxe prop, animation, spot props, skill check driver
├── server/main.lua       # validation, rewards, durability, Discord, Adapter
├── html/index.html       # skill check UI
└── README.md
```
