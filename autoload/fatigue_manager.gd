extends Node
## 현실/이세계 피로도 풀 + 강제 수면/강제 귀환. 문서 3장 참고.
## TimeManager와 함께 동작: 활동을 하면 해당 소요 시간만큼 현실 시계도 같이 전진한다.

signal real_fatigue_changed
signal world_fatigue_changed
signal forced_sleep_started
signal forced_sleep_ended
signal forced_return_triggered
signal isekai_state_changed

## 문서 3.6: 총량은 확장 가능하지만 이번 프로토타입은 기본값(200) 고정.
@export var max_fatigue: float = 200.0

const REAL_ACTIVITY_COST_PER_HOUR := {
	"work": 20.0,
	"chore": 10.0,
}
const SLEEP_RECOVERY_PER_HOUR := 25.0

const ISEKAI_ACTIVITY_COST_PER_HOUR := {
	"fish": 10.0,
	"forage": 15.0,
	"farm": 15.0,
	"mine": 22.0,
	"combat": 28.0,
}

var real_fatigue: float = 0.0
var world_fatigue: float = 0.0
var in_isekai: bool = false
var forced_sleep: bool = false

func do_real_activity(kind: String, hours: float) -> void:
	if forced_sleep or in_isekai or not REAL_ACTIVITY_COST_PER_HOUR.has(kind):
		return
	TimeManager.advance_real_time(hours * 60.0)
	_set_real_fatigue(real_fatigue + REAL_ACTIVITY_COST_PER_HOUR[kind] * hours)
	if real_fatigue >= max_fatigue and not forced_sleep:
		forced_sleep = true
		forced_sleep_started.emit()

func do_sleep(hours: float) -> void:
	if in_isekai:
		return
	TimeManager.advance_real_time(hours * 60.0)
	_set_real_fatigue(real_fatigue - SLEEP_RECOVERY_PER_HOUR * hours)
	if forced_sleep and real_fatigue <= 0.0:
		forced_sleep = false
		forced_sleep_ended.emit()

func enter_isekai() -> void:
	if forced_sleep or in_isekai:
		return
	in_isekai = true
	isekai_state_changed.emit()

func return_from_isekai() -> void:
	if not in_isekai:
		return
	in_isekai = false
	isekai_state_changed.emit()

## hours는 "이세계 체감 시간" 기준(문서 3.4). 현실 시계는 배율로 나눈 만큼만 전진한다.
func do_isekai_activity(kind: String, hours: float) -> void:
	if not in_isekai or not ISEKAI_ACTIVITY_COST_PER_HOUR.has(kind):
		return
	var real_hours := hours / float(TimeManager.get_multiplier())
	TimeManager.advance_real_time(real_hours * 60.0)
	_set_world_fatigue(world_fatigue + ISEKAI_ACTIVITY_COST_PER_HOUR[kind] * hours)
	if world_fatigue >= max_fatigue:
		in_isekai = false
		_set_world_fatigue(0.0)
		isekai_state_changed.emit()
		forced_return_triggered.emit()

func _set_real_fatigue(value: float) -> void:
	real_fatigue = clamp(value, 0.0, max_fatigue)
	real_fatigue_changed.emit()

func _set_world_fatigue(value: float) -> void:
	world_fatigue = clamp(value, 0.0, max_fatigue)
	world_fatigue_changed.emit()
