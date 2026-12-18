class_name GameLog
extends RefCounted

## Lightweight leveled logger for RADZONE.
## Threshold: ProjectSettings "radzone/log_level" (0=DEBUG, 1=INFO, 2=WARN,
## 3=ERROR, 4=SILENT). Defaults to INFO in debug builds and WARN in release.
## Usage: GameLog.info("Save", "slot saved") / GameLog.error("Save", msg).

enum Level { DEBUG = 0, INFO = 1, WARN = 2, ERROR = 3, SILENT = 4 }

static func is_enabled(level: int) -> bool:
	return level >= _min_level()

static func _min_level() -> int:
	var configured := int(ProjectSettings.get_setting("radzone/log_level", -1))
	if configured >= 0:
		return configured
	return Level.INFO if OS.is_debug_build() else Level.WARN

static func debug(tag: String, message: String) -> void:
	if is_enabled(Level.DEBUG):
		print("[DEBUG][", tag, "] ", message)

static func info(tag: String, message: String) -> void:
	if is_enabled(Level.INFO):
		print("[", tag, "] ", message)

static func warn(tag: String, message: String) -> void:
	if is_enabled(Level.WARN):
		push_warning("[", tag, "] ", message)

static func error(tag: String, message: String) -> void:
	if is_enabled(Level.ERROR):
		push_error("[", tag, "] ", message)
