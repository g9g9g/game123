extends Node
## 현실/이세계 시간 계산. 문서 2장 참고.
## 실시간 wall clock이 아니라 활동 버튼으로 전진하는 시뮬레이션 내부 시계를 사용한다.

signal real_time_changed
signal multiplier_changed

const OFFSET_HOURS := 9
const MINUTES_PER_DAY := 24 * 60
## 배율 티어(문서 2.4). 경제 티어 연동은 다음 세션(TODO): EconomyManager가 생기면
## 여기서 직접 set_multiplier_tier를 호출하도록 연결한다.
const MULTIPLIER_TIERS := {0: 3, 1: 6, 2: 9}

var real_minutes_elapsed: float = 8 * 60.0 # Day 1 08:00부터 시작
var multiplier_tier: int = 0

func get_multiplier() -> int:
	return MULTIPLIER_TIERS[multiplier_tier]

func advance_real_time(minutes: float) -> void:
	real_minutes_elapsed += minutes
	real_time_changed.emit()

func set_multiplier_tier(tier: int) -> void:
	if not MULTIPLIER_TIERS.has(tier) or tier == multiplier_tier:
		return
	multiplier_tier = tier
	multiplier_changed.emit()

func get_real_time_of_day() -> Dictionary:
	return _split_minutes(real_minutes_elapsed)

## 문서 2.2 공식: 이세계 경과 = 현실 경과 × 배율 + 9시간 오프셋.
## 배율이 항상 정수(3의 배수)이므로 오프셋은 영구적으로 어긋나지 않는다.
func get_world_minutes_elapsed() -> float:
	return real_minutes_elapsed * get_multiplier() + OFFSET_HOURS * 60.0

func get_world_time_of_day() -> Dictionary:
	return _split_minutes(get_world_minutes_elapsed())

func is_world_night() -> bool:
	var t := get_world_time_of_day()
	return t["hour"] < 6 or t["hour"] >= 18

func _split_minutes(total_minutes: float) -> Dictionary:
	var minute_of_day := int(total_minutes) % MINUTES_PER_DAY
	if minute_of_day < 0:
		minute_of_day += MINUTES_PER_DAY
	var day := int(total_minutes) / MINUTES_PER_DAY + 1
	return {"day": day, "hour": minute_of_day / 60, "minute": minute_of_day % 60}
