extends RefCounted

const SUPPORT_URL := "https://buymeacoffee.com/ameentechie"


static func button_label() -> String:
	return "Buy me a coffee"


static func open_link() -> void:
	OS.shell_open(SUPPORT_URL)
