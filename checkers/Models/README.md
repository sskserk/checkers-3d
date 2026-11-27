# Creature models

Put realistic, rigged 3D models here and the game uses them instead of the built-in wolves and rabbits.
No rebuild is needed: just relaunch the game. If a file is missing, the built-in creature is used.

| File | Purpose |
|---|---|
| `wolf.usdz` | Wolf mesh with its skeleton. An animation inside the file becomes the default loop. |
| `wolf_idle.*`, `wolf_walk.*`, `wolf_run.*`, `wolf_attack.*` | Optional animation clips (same skeleton/bone names) |
| `rabbit.usdz` | Rabbit mesh with its skeleton |
| `rabbit_idle.*`, `rabbit_hop.*`, `rabbit_eat.*`, `rabbit_jump.*`, `rabbit_sit.*` | Optional animation clips |

Accepted formats: `.usdz`, `.usd`/`.usda`/`.usdc`, `.scn`, `.dae`. glTF/GLB must be converted first, for example
with Apple's Reality Converter or Blender. Sketchfab also offers a USDZ download for most models.

Optional `models.json` turns or resizes a model if it comes in sideways or too big or small:

```json
{ "wolf":   { "yawDegrees": 90, "height": 0.85 },
  "rabbit": { "yawDegrees": 0,  "height": 0.5 } }
```

The game also looks in `$CHECKERS_MODELS` and `~/Library/Application Support/Checkers/Models`.
Check each model's license (CC0 / CC-BY need attribution) before sharing builds.
