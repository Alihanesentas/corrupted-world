class_name DockerSetup
extends RefCounted
## Getting Docker onto the player's machine for the real Linux terminal (x 19 Dec 2026,
## decision a): the main menu asks once and one "Install" press runs the platform's installer.
## macOS: Homebrew installs Colima (a light, free Docker engine) and the docker CLI, then
## starts it. Windows: winget installs Docker Desktop. Linux: the steps are shown, not run.
## Nothing here is silent: macOS asks for the password, Windows for admin approval, and until
## Docker answers the built-in shell keeps every terminal working.

## Where the docker CLI may live: a game started from Finder does not see the shell's PATH.
const DOCKER_PATHS: PackedStringArray = ["docker", "/opt/homebrew/bin/docker",
	"/usr/local/bin/docker", "C:/Program Files/Docker/Docker/resources/bin/docker.exe"]
const BREW_PATHS: PackedStringArray = ["/opt/homebrew/bin/brew", "/usr/local/bin/brew"]
const COLIMA_PATHS: PackedStringArray = ["/opt/homebrew/bin/colima", "/usr/local/bin/colima"]
const DESKTOP_EXE := "C:/Program Files/Docker/Docker/Docker Desktop.exe"
## The player's "Not now" is kept here, so the menu does not ask on every start.
const CONFIG := "user://linux.cfg"

static var _docker: String = ""


## The docker program to run ("docker" when none was found, so errors read naturally).
static func docker() -> String:
	if _docker == "":
		_docker = _first_working(DOCKER_PATHS, ["--version"])
		if _docker == "":
			_docker = "docker"
	return _docker


## &"ready" (the engine answers), &"stopped" (the CLI is there, the engine is not running)
## or &"missing". Slow (runs docker), so the menu calls it off the main thread.
static func status() -> StringName:
	if _first_working(DOCKER_PATHS, ["--version"]) == "":
		return &"missing"
	_docker = ""
	return &"ready" if OS.execute(docker(), ["info", "--format", "{{.ServerVersion}}"]) == 0 \
		else &"stopped"


## What one press does on this machine: {"program", "args"} to run, and "note" for the player.
## An empty program means there is nothing safe to run and the note says what to do.
static func plan(os_name: String, state: StringName, tools: Dictionary) -> Dictionary:
	var brew := String(tools.get("brew", ""))
	var colima := String(tools.get("colima", ""))
	match os_name:
		"macOS":
			if state == &"stopped" and colima != "":
				return {"program": colima, "args": PackedStringArray(["start"]),
					"note": "Starting Colima (the Docker engine)..."}
			if brew == "":
				return {"program": "", "args": PackedStringArray(),
					"note": "Install Homebrew from brew.sh first, then press Install again."}
			var bin := brew.get_base_dir()
			return {"program": "/bin/sh", "args": PackedStringArray(["-c",
				"%s install colima docker && %s/colima start" % [brew, bin]]),
				"note": "Installing Colima and docker with Homebrew (a few minutes)..."}
		"Windows":
			if state == &"stopped":
				return {"program": DESKTOP_EXE, "args": PackedStringArray(),
					"note": "Starting Docker Desktop. Wait for it, then press Check."}
			return {"program": "winget", "args": PackedStringArray(["install", "-e", "--id",
				"Docker.DockerDesktop", "--accept-package-agreements",
				"--accept-source-agreements"]),
				"note": "Installing Docker Desktop. Windows asks for approval; a restart may follow."}
	return {"program": "", "args": PackedStringArray(),
		"note": "Install Docker with your package manager (e.g. sudo apt install docker.io), " +
		"start it, then press Check."}


## The installers this machine has, for plan().
static func tools() -> Dictionary:
	return {"brew": _first_working(BREW_PATHS, ["--version"]),
		"colima": _first_working(COLIMA_PATHS, ["version"])}


static func dismissed() -> bool:
	var cfg := ConfigFile.new()
	return cfg.load(CONFIG) == OK and bool(cfg.get_value("linux", "dismissed", false))


static func set_dismissed(value: bool) -> void:
	var cfg := ConfigFile.new()
	cfg.load(CONFIG)
	cfg.set_value("linux", "dismissed", value)
	cfg.save(CONFIG)


static func _first_working(paths: PackedStringArray, args: Array) -> String:
	for p in paths:
		if (p.begins_with("/") or p.contains(":/")) and not FileAccess.file_exists(p):
			continue
		if OS.execute(p, args) == 0:
			return p
	return ""
