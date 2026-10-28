extends RefCounted

const SOURCE = preload("res://chapters/world3d/assets/fonts/NotoSansSC-VF.ttf")
static var _font: FontVariation

static func get_font() -> FontVariation:
    if _font == null:
        _font = FontVariation.new()
        _font.base_font = SOURCE
        _font.variation_opentype = {2003265652: 600.0}
    return _font
