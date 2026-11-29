extends GutTest
## KeyboardFit: calibrating by playing, and self-correcting from key presses.

const W := 0.0235   # white key width


func _true_layout() -> KeyboardLayout:
	# The real keyboard: 37 keys C3..C6 along +X at table height, player at +Z.
	var l := KeyboardLayout.new()
	l.low = 48
	l.high = 84
	l.p_low = Vector3(0, 0.80, 0)
	l.p_high = Vector3(W * 21, 0.80, 0)
	l.viewer = Vector3(0.25, 1.6, 0.6)
	return l


## Where a fingertip is when it presses `midi` on `real`: on the key's line,
## `depth` behind the touch line, KEY_DIP down (the key is part-way down).
func _press(real: KeyboardLayout, midi: int, depth: float, jitter := Vector3.ZERO) -> Vector3:
	var ax := real.axes()
	var x := W * (KeyboardLayout.key_index(midi) - KeyboardLayout.key_index(real.low))
	var raise := 0.0 if KeyboardLayout.is_white(midi) else KeyboardLayout.BLACK_RAISE
	return real.p_low + ax[0] * x + ax[2] * depth + ax[1] * (raise - KeyboardFit.KEY_DIP) + jitter


func test_two_presses_give_the_end_points() -> void:
	var real := _true_layout()
	# Press C4 and C5 (white keys an octave apart), any order.
	var pa := _press(real, 72, 0.0) + Vector3.UP * KeyboardFit.KEY_DIP
	var pb := _press(real, 60, 0.0) + Vector3.UP * KeyboardFit.KEY_DIP
	var pts := KeyboardFit.points_from_presses(pa, 72, pb, 60, 48, 84)
	assert_eq(pts.size(), 2)
	assert_almost_eq(pts[0].distance_to(real.p_low), 0.0, 0.0001)
	assert_almost_eq(pts[1].distance_to(real.p_high), 0.0, 0.0001)


func test_presses_too_close_are_refused() -> void:
	var real := _true_layout()
	assert_eq(KeyboardFit.points_from_presses(_press(real, 60, 0.0), 60, _press(real, 65, 0.0), 65, 48, 84), [])


func test_pick_tip_finds_the_pressing_finger() -> void:
	var real := _true_layout()
	var pressing := _press(real, 64, 0.05)
	var resting := _press(real, 67, 0.05) + Vector3.UP * 0.02   # hovering over G4
	var far_away := Vector3(2, 1.2, 0.3)                         # e.g. poking the panel
	assert_eq(KeyboardFit.pick_tip(real, [far_away, resting, pressing], 64), pressing)
	assert_null(KeyboardFit.pick_tip(real, [far_away], 64))


func test_corrects_offset_and_spacing_from_playing() -> void:
	var real := _true_layout()
	# The overlay starts 12 mm too far toward the high end and 4% too wide.
	var l := _true_layout()
	l.p_low = real.p_low + Vector3(0.012, 0, 0)
	l.p_high = l.p_low + (real.p_high - real.p_low) * 1.04
	var f := KeyboardFit.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var notes := [48, 52, 55, 60, 62, 64, 65, 67, 69, 71, 72, 76, 79, 81, 84, 61, 66, 70]
	for round in 6:
		for m in notes:
			# Fingers land anywhere along the key, a little off-centre.
			var p := _press(real, m, rng.randf_range(0.0, 0.10),
				Vector3(rng.randf_range(-0.003, 0.003), rng.randf_range(-0.002, 0.002), 0))
			f.add(p, m)
			var r := f.fit(l)
			if not r.is_empty():
				l.p_low = r["p_low"]
				l.p_high = r["p_high"]
	assert_lt(l.p_low.distance_to(real.p_low), 0.002, "low end within 2 mm")
	assert_lt(l.p_high.distance_to(real.p_high), 0.002, "high end within 2 mm")


func test_outliers_dont_drag_it_off() -> void:
	var real := _true_layout()
	var l := _true_layout()
	var f := KeyboardFit.new()
	for m in [48, 52, 55, 60, 64, 67, 72, 76, 79, 84, 50, 57]:
		f.add(_press(real, m, 0.04), m)
	# A thumb resting 2 cm off on two presses.
	f.add(_press(real, 62, 0.04) + Vector3(0.02, 0, 0), 62)
	f.add(_press(real, 74, 0.04) + Vector3(-0.02, 0, 0), 74)
	var r := f.fit(l)
	if not r.is_empty():
		assert_lt(Vector3(r["p_low"]).distance_to(real.p_low), 0.0015)
		assert_lt(Vector3(r["p_high"]).distance_to(real.p_high), 0.0015)
	else:
		pass_test("already aligned: nothing to change")


func test_needs_enough_spread_samples() -> void:
	var real := _true_layout()
	var l := _true_layout()
	l.translate(Vector3(0.01, 0, 0))
	var f := KeyboardFit.new()
	for i in 10:
		f.add(_press(real, 60, 0.04), 60)   # the same key over and over
	assert_eq(f.fit(l), {}, "one key can't tell spacing")
