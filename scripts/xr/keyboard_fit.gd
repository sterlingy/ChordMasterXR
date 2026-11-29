class_name KeyboardFit
extends RefCounted
## MIDI-assisted alignment for the XR real-keyboard overlay. Pure geometry
## (no nodes), so it can be unit-tested on the desktop.
##
## 1. Calibrate by playing: two key presses (fingertip position + the MIDI
##    note that sounded) give the overlay's end points, extrapolated to the
##    keyboard range. More exact than a dwell touch: the finger is really on
##    the key when the note arrives, and any two keys an octave or more
##    apart will do.
## 2. Self-correction while you play: each key press that hand tracking
##    sees is a sample "fingertip here = that key". From the recent samples
##    it fits, along the keyboard, the offset and key spacing, and, from
##    white keys, the height at each end (level). Depth (front to back) isn't
##    fitted: fingers press anywhere along a key's length.

## Fewest samples before a correction, and the most kept.
const MIN_SAMPLES := 8
const MAX_SAMPLES := 48
## Samples must span this share of the keyboard to fit the spacing.
const MIN_SPAN := 0.35
## Ignore fits that look wrong rather than slightly off.
const MAX_OFFSET_M := 0.03
const MAX_SCALE_ERR := 0.08
const MAX_RMS_M := 0.007
## Move this share of the way toward a good fit each time (smooths noise).
const BLEND := 0.5
## Corrections smaller than this aren't worth a rebuild.
const MIN_CHANGE_M := 0.0012
## Calibration presses must be at least this many white keys apart.
const MIN_CAL_WHITE_KEYS := 7.0
## A key sounds part-way down: the pressing fingertip is about this far below
## where it rests on the key top (which the overlay is built from).
const KEY_DIP := 0.007

var samples: Array = []          # [{p: Vector3, midi: int}]


## Overlay end points (at the range's lowest and highest keys) from two
## presses on WHITE keys. Returns [] if they're too close together.
static func points_from_presses(pa: Vector3, ma: int, pb: Vector3, mb: int, low: int, high: int) -> Array:
	if mb < ma:
		var tp := pa
		pa = pb
		pb = tp
		var tm := ma
		ma = mb
		mb = tm
	var ka := KeyboardLayout.key_index(ma)
	var kb := KeyboardLayout.key_index(mb)
	if kb - ka < MIN_CAL_WHITE_KEYS:
		return []
	var per_key := (pb - pa) / (kb - ka)
	return [pa + per_key * (KeyboardLayout.key_index(low) - ka), pa + per_key * (KeyboardLayout.key_index(high) - ka)]


func clear() -> void:
	samples.clear()


func add(p: Vector3, midi: int) -> void:
	samples.append({"p": p, "midi": midi})
	if samples.size() > MAX_SAMPLES:
		samples.pop_front()


## Which of `tips` pressed `midi`, judged against the current layout: the
## fingertip nearest that key along the keyboard, at about key-top height
## and over the key's length. Returns the tip, or null if none is close
## enough to trust.
static func pick_tip(layout: KeyboardLayout, tips: Array, midi: int) -> Variant:
	if not layout.valid():
		return null
	var ax := layout.axes()
	var along: Vector3 = ax[0]
	var up: Vector3 = ax[1]
	var back: Vector3 = ax[2]
	var w := layout.white_width()
	var q := layout.p_low + along * w * (KeyboardLayout.key_index(midi) - KeyboardLayout.key_index(layout.low))
	var raise := 0.0 if KeyboardLayout.is_white(midi) else KeyboardLayout.BLACK_RAISE
	var best: Variant = null
	var best_d := w * 0.75
	for t in tips:
		var d: Vector3 = t - q
		var h := d.dot(up) - layout.lift - raise + KEY_DIP
		var z := d.dot(back)
		if h < -0.02 or h > 0.03:
			continue
		if z < -0.03 or z > w * KeyboardLayout.WHITE_LEN:
			continue
		var a := absf(d.dot(along))
		if a < best_d:
			best_d = a
			best = t
	return best


## Fits the samples against `layout`. Returns {} when there's nothing
## trustworthy to apply, else {p_low, p_high, rms, n, change}: new end points,
## already blended toward the fit.
func fit(layout: KeyboardLayout) -> Dictionary:
	if samples.size() < MIN_SAMPLES or not layout.valid():
		return {}
	var ax := layout.axes()
	var along: Vector3 = ax[0]
	var up: Vector3 = ax[1]
	var w := layout.white_width()
	var k_low := KeyboardLayout.key_index(layout.low)
	var length := w * (KeyboardLayout.key_index(layout.high) - k_low)
	# x: where the key should be along the keyboard (from the low end);
	# s: where the fingertip actually was; h: its height (white keys only).
	var xs := []
	var ss := []
	var hx := []
	var hs := []
	for smp in samples:
		var x := w * (KeyboardLayout.key_index(smp["midi"]) - k_low)
		var rel: Vector3 = smp["p"] - layout.p_low
		xs.append(x)
		ss.append(rel.dot(along))
		if KeyboardLayout.is_white(smp["midi"]):
			hx.append(x)
			hs.append(rel.dot(up) - layout.lift + KEY_DIP)
	var lf := _robust_line(xs, ss)
	if lf.is_empty():
		return {}
	if lf["span"] < MIN_SPAN * length:
		return {}
	var c0: float = lf["c0"]
	var c1: float = lf["c1"]
	if absf(c0) > MAX_OFFSET_M or absf(c1 - 1.0) > MAX_SCALE_ERR or lf["rms"] > MAX_RMS_M:
		return {}
	var e0 := 0.0
	var e1 := 0.0
	var hf := _robust_line(hx, hs)
	if not hf.is_empty() and hf["span"] >= MIN_SPAN * length and hf["rms"] <= MAX_RMS_M:
		e0 = hf["c0"]
		e1 = hf["c1"]
	# New end points: along-keyboard offset and spacing, plus height.
	var new_low := layout.p_low + along * c0 + up * e0
	var new_high := layout.p_low + along * (c0 + c1 * length) + up * (e0 + e1 * length)
	var bl := layout.p_low.lerp(new_low, BLEND)
	var bh := layout.p_high.lerp(new_high, BLEND)
	var change := maxf(bl.distance_to(layout.p_low), bh.distance_to(layout.p_high))
	if change < MIN_CHANGE_M:
		return {}
	return {"p_low": bl, "p_high": bh, "rms": lf["rms"], "n": lf["n"], "change": change}


## Least-squares line y = c0 + c1·x, refitted once without outliers
## (residuals over 2.5× the median). {} if the xs don't spread out.
static func _robust_line(xs: Array, ys: Array) -> Dictionary:
	var f := _line(xs, ys)
	if f.is_empty():
		return f
	var res := []
	for i in xs.size():
		res.append(absf(ys[i] - (f["c0"] + f["c1"] * xs[i])))
	var sorted := res.duplicate()
	sorted.sort()
	var cut := maxf(2.5 * float(sorted[sorted.size() / 2]), 0.002)
	var x2 := []
	var y2 := []
	for i in xs.size():
		if res[i] <= cut:
			x2.append(xs[i])
			y2.append(ys[i])
	if x2.size() < MIN_SAMPLES - 2:
		return {}
	return _line(x2, y2)


static func _line(xs: Array, ys: Array) -> Dictionary:
	var n := xs.size()
	if n < 2:
		return {}
	var mx := 0.0
	var my := 0.0
	var lo := INF
	var hi := -INF
	for i in n:
		mx += xs[i]
		my += ys[i]
		lo = minf(lo, xs[i])
		hi = maxf(hi, xs[i])
	mx /= n
	my /= n
	var sxx := 0.0
	var sxy := 0.0
	for i in n:
		sxx += (xs[i] - mx) * (xs[i] - mx)
		sxy += (xs[i] - mx) * (ys[i] - my)
	if sxx < 1e-9:
		return {}
	var c1 := sxy / sxx
	var c0 := my - c1 * mx
	var se := 0.0
	for i in n:
		var r: float = ys[i] - (c0 + c1 * xs[i])
		se += r * r
	return {"c0": c0, "c1": c1, "rms": sqrt(se / n), "n": n, "span": hi - lo}
