extends Node
signal changed
var level := 1
func apply(l: int) -> void:
	level = l
	changed.emit()
func pick(lo: Variant, md: Variant, hi: Variant) -> Variant:
	return [lo, md, hi][level]
