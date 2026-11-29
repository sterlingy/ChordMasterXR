class_name AppVersion
extends RefCounted
## The app's version, shown in the top bar on every platform (desktop, web,
## Android XR) so you can tell which build is running.
##
## Bump BUILD for every build you hand out (install, upload or publish), and
## NAME for a release. Keep export_presets.cfg in step: Android version/code
## = BUILD and version/name = NAME.

const NAME := "0.2.0"
const BUILD := 5


static func text() -> String:
	return "v%s · build %d" % [NAME, BUILD]
