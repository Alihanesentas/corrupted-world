class_name AsciiMaterialMap
extends Resource
## Material -> AsciiStyle: every mesh surface drawn with a listed material gets
## that style in the ASCII pass, so props look built from their material's glyphs.

@export var styles: Dictionary[Material, AsciiStyle] = {}
