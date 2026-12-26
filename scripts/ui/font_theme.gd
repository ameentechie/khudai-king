extends RefCounted

const DEVANAGARI_FONT := preload("res://assets/fonts/NotoSansDevanagari.ttf")
const MALAYALAM_FONT := preload("res://assets/fonts/NotoSansMalayalam.ttf")
const ARABIC_FONT := preload("res://assets/fonts/NotoSansArabic.ttf")


static func make_theme() -> Theme:
	var main_font := ARABIC_FONT.duplicate() as FontFile
	main_font.fallbacks = [DEVANAGARI_FONT, MALAYALAM_FONT]
	var ui_theme := Theme.new()
	ui_theme.default_font = main_font
	ui_theme.default_font_size = 18
	return ui_theme
