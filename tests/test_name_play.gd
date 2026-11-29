extends GutTest
## "Name it": answering by playing the chord on the keyboard.


func _session(answer: String, others: Array) -> PracticeSession:
	var s := PracticeSession.new()
	s.stats.save_path = "user://test_name_play_stats.json"
	add_child_autofree(s)
	var p := ChordPrompt.new()
	p.chord = Theory.parse_chord(answer)
	s.prompt = p
	s.choices = [p.chord]
	for o in others:
		s.choices.append(Theory.parse_chord(o))
	s.state = PracticeSession.State.WAITING
	return s


func test_playing_the_answer_in_any_inversion_is_correct() -> void:
	var s := _session("C", ["Am", "F"])
	watch_signals(s)
	s._judge_played_choice([64, 67])          # still building: nothing yet
	assert_signal_not_emitted(s, "choice_feedback")
	s._judge_played_choice([64, 67, 72, 76])  # E G C E: C major, 1st inversion, doubled
	assert_signal_emitted_with_parameters(s, "choice_feedback", [s.prompt.chord, true])


func test_playing_another_choice_picks_it_as_wrong() -> void:
	var s := _session("C", ["Am", "F"])
	watch_signals(s)
	s._judge_played_choice([53, 57, 60])      # F A C
	assert_signal_emit_count(s, "choice_feedback", 1)
	var params: Array = get_signal_parameters(s, "choice_feedback")
	assert_eq(params[0].symbol(), "F")
	assert_false(params[1])
	assert_signal_emitted_with_parameters(s, "answered", [false])
	# A wrong answer ends the prompt: the result shows, then the next chord
	# comes. Another answer meanwhile isn't judged.
	assert_eq(s.state, PracticeSession.State.ADVANCING)
	assert_false(s.last_correct)
	s._judge_played_choice([])
	s._judge_played_choice([48, 52, 55])      # now C E G
	assert_signal_emit_count(s, "choice_feedback", 1)
	assert_eq(s.attempt_count, 1)


func test_a_right_answer_is_marked_correct() -> void:
	var s := _session("C", ["Am", "F"])
	watch_signals(s)
	s._judge_played_choice([48, 52, 55])
	assert_signal_emitted_with_parameters(s, "answered", [true])
	assert_eq(s.state, PracticeSession.State.ADVANCING)
	assert_true(s.last_correct)


func test_a_chord_that_is_not_a_choice_gives_a_hint_only() -> void:
	var s := _session("C", ["Am", "F"])
	watch_signals(s)
	s._judge_played_choice([62, 66, 69])      # D major
	assert_signal_emitted(s, "played_unknown_choice")
	assert_signal_not_emitted(s, "choice_feedback")
	assert_eq(s.attempt_count, 0, "no penalty")


func test_wrong_answers_wait_longer_than_right_ones() -> void:
	assert_eq(float(Settings.DEFAULTS["result_show_s"]), 2.0, "right: 2 s")
	assert_eq(float(Settings.DEFAULTS["wrong_show_s"]), 5.0, "wrong: 5 s, time to see the answer")


func test_result_stays_while_keys_are_held_then_moves_on_after_release() -> void:
	var s := _session("C", ["Am", "F"])
	s.engine.pool = ChordPool.from_preset("Major & minor")
	var first := s.prompt
	var keys := {48: 90, 52: 90, 55: 90}
	Midi.held = keys.duplicate()
	s._judge_played_choice([48, 52, 55])      # right answer, keys still down
	assert_eq(s.state, PracticeSession.State.ADVANCING)
	# Held longer than any timed pause: still showing the result.
	await wait_seconds(maxf(float(Settings.get_value("result_show_s")), float(Settings.get_value("wrong_show_s"))) + 0.3)
	assert_eq(s.prompt, first, "result stays up while keys are held")
	assert_eq(s.state, PracticeSession.State.ADVANCING)
	Midi.held = {}
	var pause := float(Settings.get_value("release_pause_s"))
	await wait_seconds(maxf(pause - 0.2, 0.0))
	assert_eq(s.prompt, first, "waits the pause after release")
	await wait_seconds(0.4)
	assert_ne(s.prompt, first, "next chord after the pause")
	Midi.held = {}
