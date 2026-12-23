class_name StageResults
extends RefCounted
## What one clear of a stage came to; made by the level, shown by ResultsScreen.

enum Shard { NONE, MISSED, OBTAINED, NEW }

## Seconds the clear took, falls and retries included; -1 for a stage without a clock.
var time: float = -1.0
## Fastest clear of this stage so far, this one included.
var best_time: float = -1.0
## Beat an earlier clear (a first clear has nothing to beat).
var is_new_best: bool = false
## Time Attack: seconds the run has taken so far, this stage included; -1 in the
## normal game.
var run_time: float = -1.0
## HP lost on the way, whatever was recovered; falls and retries included.
var damage: int = 0
## NONE = the stage has no clock or S time.
var time_grade: StageRank.Grade = StageRank.Grade.NONE
var damage_grade: StageRank.Grade = StageRank.Grade.NONE
## The two grades together.
var rank: StageRank.Grade = StageRank.Grade.NONE
## Best rank of this stage so far, this one included.
var best_rank: StageRank.Grade = StageRank.Grade.NONE
## Beat the rank of an earlier clear.
var is_new_best_rank: bool = false
var health: int = 0
## HP recovered for the clear, for the next stage.
var health_bonus: int = 0
## HP a replay starts with.
var replay_health: int = 0
## NONE = the stage doesn't have one.
var shard: Shard = Shard.NONE
## This clear brought home the last shard, which unlocks Time Attack.
var has_unlocked_time_attack: bool = false
var has_next_stage: bool = false
## Text of the button that leads on.
var next_text: String = "Next Stage"
