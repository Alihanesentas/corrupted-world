extends SceneTree
## Headless test for setting up Docker for the real Linux terminal (x 19 Dec 2026, decision
## a): the install plan per platform and state, "Not now" kept between starts, and the main
## menu line showing the right buttons for missing, stopped and ready.
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_docker_setup.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

const EXPECTED_CHECKS := 9

var failures := 0
var checks := 0


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var mac := DockerSetup.plan("macOS", &"missing", {"brew": "/opt/homebrew/bin/brew"})
	_check("macOS with Homebrew: installs colima and docker, then starts colima",
		mac.program == "/bin/sh" and String(mac.args[1]) ==
		"/opt/homebrew/bin/brew install colima docker && /opt/homebrew/bin/colima start")
	var stopped := DockerSetup.plan("macOS", &"stopped", {"colima": "/usr/local/bin/colima"})
	_check("macOS with colima stopped: just starts it",
		stopped.program == "/usr/local/bin/colima" and Array(stopped.args) == ["start"])
	_check("macOS without Homebrew: nothing runs, the note says what to do",
		DockerSetup.plan("macOS", &"missing", {}).program == ""
		and String(DockerSetup.plan("macOS", &"missing", {}).note).contains("brew.sh"))
	var win := DockerSetup.plan("Windows", &"missing", {})
	_check("Windows: winget installs Docker Desktop",
		win.program == "winget" and "Docker.DockerDesktop" in Array(win.args))
	_check("Linux: steps only, nothing runs",
		DockerSetup.plan("Linux", &"missing", {}).program == "")
	DockerSetup.set_dismissed(true)
	var kept := DockerSetup.dismissed()
	DockerSetup.set_dismissed(false)
	_check("'Not now' is kept between starts", kept and not DockerSetup.dismissed())
	_check("missing: install and not now", _panel(&"missing").call("texts") == [
		"> install docker", "> not now"])
	_check("stopped: start docker",
		(_panel(&"stopped").call("texts") as Array)[0] == "> start docker")
	_check("ready: no buttons", (_panel(&"ready").call("texts") as Array).is_empty())
	_check("all %d checks ran (got %d)" % [EXPECTED_CHECKS, checks], checks == EXPECTED_CHECKS)
	print("RESULT: ", "OK" if failures == 0 else "%d FAILED" % failures)
	quit(1 if failures > 0 else 0)


func _panel(status: StringName) -> LinuxSetupPanel:
	var p := LinuxSetupPanel.new()
	p.forced_status = status
	root.add_child(p)
	return p


func _check(label: String, ok: bool) -> void:
	checks += 1
	if not ok:
		failures += 1
	print("PASS  " if ok else "FAIL  ", label)
