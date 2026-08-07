extends Control
## 시간/피로도 시스템 밸런스를 즉시 확인하기 위한 디버그 UI.
## 아트 리소스 없이 코드로 UI를 구성한다.

const REAL_ACTIVITY_NAMES := {"work": "근무", "chore": "집안일"}
const ISEKAI_ACTIVITY_NAMES := {"fish": "낚시", "forage": "채집", "farm": "농사", "mine": "채광", "combat": "전투"}

var real_clock_label: Label
var world_clock_label: Label
var multiplier_label: Label
var real_fatigue_bar: ProgressBar
var real_fatigue_label: Label
var world_fatigue_bar: ProgressBar
var world_fatigue_label: Label
var status_label: Label
var log_view: RichTextLabel

var real_activity_buttons: Array[Button] = []
var sleep_button: Button
var enter_button: Button
var isekai_activity_buttons: Array[Button] = []
var return_button: Button

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build_ui()
	_connect_signals()
	_refresh_all()

func _build_ui() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		margin.add_theme_constant_override(side, 16)
	add_child(margin)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 12)
	margin.add_child(root)

	var clock_row := HBoxContainer.new()
	clock_row.add_theme_constant_override("separation", 24)
	real_clock_label = Label.new()
	world_clock_label = Label.new()
	clock_row.add_child(real_clock_label)
	clock_row.add_child(world_clock_label)
	root.add_child(clock_row)

	var mult_row := HBoxContainer.new()
	mult_row.add_theme_constant_override("separation", 8)
	multiplier_label = Label.new()
	multiplier_label.custom_minimum_size = Vector2(100, 0)
	mult_row.add_child(multiplier_label)
	for tier in [0, 1, 2]:
		var b := Button.new()
		b.text = "%d:1" % TimeManager.MULTIPLIER_TIERS[tier]
		b.pressed.connect(func():
			TimeManager.set_multiplier_tier(tier)
			_log("배율을 %d:1로 변경" % TimeManager.get_multiplier())
		)
		mult_row.add_child(b)
	root.add_child(mult_row)

	var fatigue_row := HBoxContainer.new()
	fatigue_row.add_theme_constant_override("separation", 24)

	var real_box := VBoxContainer.new()
	real_fatigue_label = Label.new()
	real_fatigue_bar = ProgressBar.new()
	real_fatigue_bar.custom_minimum_size = Vector2(220, 20)
	real_fatigue_bar.max_value = FatigueManager.max_fatigue
	real_box.add_child(real_fatigue_label)
	real_box.add_child(real_fatigue_bar)
	fatigue_row.add_child(real_box)

	var world_box := VBoxContainer.new()
	world_fatigue_label = Label.new()
	world_fatigue_bar = ProgressBar.new()
	world_fatigue_bar.custom_minimum_size = Vector2(220, 20)
	world_fatigue_bar.max_value = FatigueManager.max_fatigue
	world_box.add_child(world_fatigue_label)
	world_box.add_child(world_fatigue_bar)
	fatigue_row.add_child(world_box)

	root.add_child(fatigue_row)

	status_label = Label.new()
	root.add_child(status_label)

	var real_row := HBoxContainer.new()
	real_row.add_theme_constant_override("separation", 8)
	for kind in REAL_ACTIVITY_NAMES.keys():
		var b := Button.new()
		b.text = "%s 1시간" % REAL_ACTIVITY_NAMES[kind]
		b.pressed.connect(func():
			FatigueManager.do_real_activity(kind, 1.0)
			_log("%s 1시간 수행" % REAL_ACTIVITY_NAMES[kind])
		)
		real_row.add_child(b)
		real_activity_buttons.append(b)
	sleep_button = Button.new()
	sleep_button.text = "수면 1시간"
	sleep_button.pressed.connect(func():
		FatigueManager.do_sleep(1.0)
		_log("수면 1시간")
	)
	real_row.add_child(sleep_button)
	enter_button = Button.new()
	enter_button.text = "이세계 입장"
	enter_button.pressed.connect(func():
		FatigueManager.enter_isekai()
		_log("이세계 입장")
	)
	real_row.add_child(enter_button)
	root.add_child(real_row)

	var isekai_row := HBoxContainer.new()
	isekai_row.add_theme_constant_override("separation", 8)
	for kind in ISEKAI_ACTIVITY_NAMES.keys():
		var b := Button.new()
		b.text = "%s 1시간" % ISEKAI_ACTIVITY_NAMES[kind]
		b.pressed.connect(func():
			FatigueManager.do_isekai_activity(kind, 1.0)
			_log("%s 1시간 수행 (이세계 시간)" % ISEKAI_ACTIVITY_NAMES[kind])
		)
		isekai_row.add_child(b)
		isekai_activity_buttons.append(b)
	return_button = Button.new()
	return_button.text = "복귀"
	return_button.pressed.connect(func():
		FatigueManager.return_from_isekai()
		_log("현실로 복귀")
	)
	isekai_row.add_child(return_button)
	root.add_child(isekai_row)

	log_view = RichTextLabel.new()
	log_view.custom_minimum_size = Vector2(0, 220)
	log_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	log_view.scroll_following = true
	log_view.bbcode_enabled = true
	root.add_child(log_view)

func _connect_signals() -> void:
	TimeManager.real_time_changed.connect(_refresh_clocks)
	TimeManager.multiplier_changed.connect(_on_multiplier_changed)
	FatigueManager.real_fatigue_changed.connect(_refresh_real_fatigue)
	FatigueManager.world_fatigue_changed.connect(_refresh_world_fatigue)
	FatigueManager.forced_sleep_started.connect(_on_forced_sleep_started)
	FatigueManager.forced_sleep_ended.connect(_on_forced_sleep_ended)
	FatigueManager.forced_return_triggered.connect(_on_forced_return)
	FatigueManager.isekai_state_changed.connect(_refresh_button_states)

func _refresh_all() -> void:
	_refresh_clocks()
	_on_multiplier_changed()
	_refresh_real_fatigue()
	_refresh_world_fatigue()
	_refresh_button_states()
	_log("시뮬레이션 시작")

func _refresh_clocks() -> void:
	var rt := TimeManager.get_real_time_of_day()
	var wt := TimeManager.get_world_time_of_day()
	real_clock_label.text = "현실  Day %d  %02d:%02d" % [rt["day"], rt["hour"], rt["minute"]]
	var day_night := "밤" if TimeManager.is_world_night() else "낮"
	world_clock_label.text = "이세계  Day %d  %02d:%02d (%s)" % [wt["day"], wt["hour"], wt["minute"], day_night]
	world_clock_label.modulate = Color(0.6, 0.7, 1.0) if TimeManager.is_world_night() else Color(1.0, 0.85, 0.5)

func _on_multiplier_changed() -> void:
	multiplier_label.text = "배율 %d:1" % TimeManager.get_multiplier()
	_refresh_clocks()

func _refresh_real_fatigue() -> void:
	real_fatigue_bar.value = FatigueManager.real_fatigue
	real_fatigue_label.text = "현실 피로도  %d / %d" % [int(FatigueManager.real_fatigue), int(FatigueManager.max_fatigue)]

func _refresh_world_fatigue() -> void:
	world_fatigue_bar.value = FatigueManager.world_fatigue
	world_fatigue_label.text = "이세계 피로도  %d / %d" % [int(FatigueManager.world_fatigue), int(FatigueManager.max_fatigue)]

func _refresh_button_states() -> void:
	var can_real := not FatigueManager.in_isekai and not FatigueManager.forced_sleep
	for b in real_activity_buttons:
		b.disabled = not can_real
	enter_button.disabled = not can_real
	sleep_button.disabled = FatigueManager.in_isekai
	for b in isekai_activity_buttons:
		b.disabled = not FatigueManager.in_isekai
	return_button.disabled = not FatigueManager.in_isekai

	if FatigueManager.forced_sleep:
		status_label.text = "강제 수면 중 — 피로도가 0이 될 때까지 수면만 가능"
	elif FatigueManager.in_isekai:
		status_label.text = "이세계 체류 중"
	else:
		status_label.text = "현실 (자유 행동)"

func _on_forced_sleep_started() -> void:
	_log("[color=orange]현실 피로도 최대 도달 → 강제 수면 발동[/color]")
	_refresh_button_states()

func _on_forced_sleep_ended() -> void:
	_log("기상")
	_refresh_button_states()

func _on_forced_return() -> void:
	_log("[color=red]이세계 피로도 최대 도달 → 강제 귀환[/color]")
	_refresh_button_states()
	_refresh_clocks()

func _log(msg: String) -> void:
	var rt := TimeManager.get_real_time_of_day()
	log_view.append_text("[Day %d %02d:%02d] %s\n" % [rt["day"], rt["hour"], rt["minute"], msg])
