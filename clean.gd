extends "res://layers.gd"
# Manbadagi aniq xato raqamlarni olib tashlaydi (masalan, Somali qarzi YaIMning 345062%)

func fetch(url: String, base := "") -> Variant:
	var data: Variant = await super(url, base)
	scrub(data)
	return data

func scrub(data: Variant) -> void:
	if data is Array and data.size() > 1 and data[1] is Array:
		for r in data[1]:
			if r is Dictionary and r.get("value") != null and r.get("indicator") is Dictionary:
				if str(r.indicator.get("id")).begins_with("GC.DOD") and str(r.indicator.id).ends_with("ZS") and float(r.value) > 1000.0:
					r.value = null

# Reyting va qatlamlarda faqat so'nggi 3 yil
func paint(code: String, rows: Array) -> void:
	var limit: int = Time.get_date_dict_from_system().year - 3
	super(code, rows.filter(func(r): return int(r.date) >= limit))
