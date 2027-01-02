# Chaos Sphere

A 3D arcade platformer in the spirit of *Super Monkey Ball*. You don't steer the ball: you tilt the stage and let gravity do the rest.

Made with [Godot 4.8](https://godotengine.org) and GDScript.

> [!NOTE]
> Early version: the characters, music and sounds are placeholders. [CREDITS.md](CREDITS.md) lists where every asset comes from.

| | |
|---|---|
| ![Title screen](docs/images/title.jpg) | ![Character select](docs/images/character_select.jpg) |
| ![Stage 1](docs/images/stage_1.jpg) | ![Stage 5](docs/images/stage_5.jpg) |

## The game

Collect every coin to unlock the portal, then roll into it before the time runs out. Stages come in worlds of five, each with its own theme. World 1 is Clockwork Skies. World 2, Frozen Peaks, is all slick ice where the ball hardly slows down, and ends with an avalanche on your heels. World 3, Overgrown Ruins, is a jungle that has swallowed an old city: you go up through it on bouncy mushrooms and giant leaves that tip over, then through hollow logs, beside a waterfall and past plants that snap shut, round and round one giant tree to its very top, past logs that swing across the way, and up a ruined temple whose stone serpents send boulders rolling down the ramps. Then a real one, as long as a street, chases you into a hollow tree. Its curse disables your character's ability. Beat it in there, get out before the tree comes down, and climb up into the sun. World 4, Molten Crater, is a volcano: you climb the outside of a volcano, past jets of fire and over rocks that sink into the lava, up to the rim of its crater, then ride geysers from cave to cave through its lava tubes, follow a river of lava upstream on drifting rocks, and climb the chimney on columns of lava, past a wheel of fire, to the golem that waits in the crater. You face it without your ability once more, and once it falls, you outrun the lava through a tunnel to the outside. World 5, The Warden's Fortress, is the castle of whoever built the Chaos Sphere, and it's still being built: first you get in through seven rings of walls, over drawbridges and through iron gates that a golden plate opens until its light runs out. Then you roll along the top of the walls while cannons fire at you, always at the same places, until you climb into one yourself and are shot up to the high wall. Inside is the hall where the Warden plays chess: giant black pieces move across the boards on every beat, and a white rook lifts you from one to the next. Behind it stands the great tower, which has no stairs yet: you go up its inside on ledges and ride the chandeliers that swing between them, up to a giant wheel of them near the open top. At its top is the throne hall, and whoever has sat in it all this time: the Warden, a suit of armor as tall as a house. Lure its sword into the floor and ram the legs that shine, before it pulls free. It isn't done: it draws power out of the worlds it has made, bursts out of its armor and comes back in a second form. Now it calls the other worlds for help, several at once: icicles that burst into shards, a wheel of fire that changes its mind, giant cogwheels, and rings and spirals of small things to weave through. Hold out, and when a piece of its armor falls off, bounce on it right into the light in its chest. At last it breaks the railing around its hall and reaches for the power of the Chaos Ball, but isn't worthy: the curse locks it up in a Sphere too, and you get your ability back. Slip through what it throws, get out of its way, and ram it off the edge while it wobbles there, three times. That's the way out of the Chaos Ball, and the end of the story.

- **Health:** you start with 100 HP. Falls, running out of time, bumpers, scythes and fire cost some. Checkpoints, health items and clearing a stage give some back. What's left carries over to the next stage, each world starts at full health, and at 0 it's game over.
- **Worlds:** clearing a stage opens the next one, and clearing a world's last stage opens the next world. Left and right switch worlds on the stage select.
- **Ranks:** each clear is graded S, A, B or C by its time and the HP lost on the way.
- **Star Shards:** some stages hide one (stages 2 to 5 in World 1, every stage from World 2 on). To keep it, carry it to the portal without falling.
- **Time Attack:** finding every shard of a world unlocks it there. All of its stages in a row, with no coins or checkpoints and the clock counting up.

### Characters

| | Speed | Brake | Weight | Air | Ability |
|---|---|---|---|---|---|
| **Bolt** | 5 | 2 | 4 | 3 | **Lightning Dash:** shoots forward and breaks a fall; shots can't hurt the ball meanwhile, and it can clash with the last boss's own dash |
| **Pip** | 3 | 4 | 1 | 5 | **Wind:** lifts the ball up while held, then has to recharge fully, starting 2 seconds after landing |

### Controls

| | Keyboard | Controller |
|---|---|---|
| Tilt the stage | WASD or arrow keys | Left stick |
| Turn the camera | Q and E | L and R (Xbox LB and RB, PlayStation L1 and R1) |
| Camera behind the ball | R | Press the right stick |
| Use ability | Space | Bottom button (Xbox A, PlayStation Cross, Nintendo B) |
| Pause | Esc or P | Start |

## Running the project

1. Install [Godot 4.8](https://godotengine.org/download) (the standard version, not .NET).
2. Clone this repository.
3. In Godot's project manager, choose **Import** and pick `project.godot`.
4. Press **F5** to play from the title screen, or open a stage in `scenes/levels` and press **F6** to play just that one.

Progress is saved to `progress.json` in Godot's user data folder (**Project > Open User Data Folder**). Delete that file and `progress.json.bak` to start fresh.

## Project structure

| Folder | What's in it |
|---|---|
| `scenes/`, `scripts/` | The game, in matching subfolders: `ball`, `camera`, `characters`, `items`, `levels`, `platforms`, `stage_parts`, `systems`, `ui` |
| `resources/` | Data files, such as each character's stats and sounds, the worlds, and the skies |
| `assets/`, `fonts/` | Sounds, music, portraits and the two retro fonts |
| `materials/`, `shaders/`, `themes/` | The cel-shaded look and the menu style |
| `tests/` | Automated checks, left out of the build |
| `docs/` | Pictures for this page |

Good places to start reading:

- [`scripts/levels/level.gd`](scripts/levels/level.gd): the rules of a stage, from the opening shot to the goal.
- [`scripts/systems/tilt_controller.gd`](scripts/systems/tilt_controller.gd): turns input into the tilt. The stage itself never moves; the ball's gravity changes direction.
- [`scripts/systems/player_progress.gd`](scripts/systems/player_progress.gd): what carries over between stages and gets saved.
- [`scripts/systems/world_catalog.gd`](scripts/systems/world_catalog.gd): finds the worlds and decides what's unlocked.

Characters are found automatically: each `.tres` file in `resources/characters` is one, with its model, stats, ability and sounds. Worlds work the same way: each `.tres` file in `resources/worlds` is one, with its name, stages and music.

## Tests

Each `tests/test_*.gd` file runs on its own, without a window, and ends with `RESULT: PASS` or `RESULT: FAIL`. They never touch your save.

The commands below assume `godot` starts Godot 4.8; otherwise, use the full path to it. After a fresh clone, open the project in Godot once first, or run `godot --headless --path . --import`.

One test:

```bash
godot --headless --fixed-fps 60 --path . --script res://tests/test_stage_01.gd
```

All of them, in Bash (Git Bash on Windows):

```bash
for test in tests/test_*.gd; do
  echo "$test: $(godot --headless --fixed-fps 60 --path . --script "res://$test" 2>&1 | grep RESULT)"
done
```

`test_stage_05` can occasionally fail because its automatic player runs out of time. Run it again before looking for a bug.

## Making the Windows build

1. In Godot, install the 4.8 export templates under **Editor > Manage Export Templates**.
2. Create the output folder, which sits outside the project: `../../Builds/chaos-sphere`. To build somewhere else, change the path under **Project > Export**.
3. Export from there, or run:

   ```bash
   godot --headless --path . --export-release "Windows"
   ```

4. Copy [`README.txt`](README.txt) next to the exe. It's the page for players, with the controls and the required credits.

The result is a single `.exe` with everything inside.

Leave the project setting `export/convert_text_resources_to_binary` off. With it on, the build loses the dialogue texts.

## Credits

See [CREDITS.md](CREDITS.md). The repository has no license, so its code and assets aren't cleared for reuse.
