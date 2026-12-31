extends Button
## Scene-owned labels keep all payments visible, including law-specific changes.

func configure(spec: Dictionary, blocked: String, can_act: bool) -> void:
	text = ""
	disabled = not can_act or not blocked.is_empty()
	custom_minimum_size.y = (93 if spec.cost.size() > 3 else 82) + (22 if not blocked.is_empty() else 0)
	$Margin/Content/Title.text = spec.name
	$Margin/Content/Cost.text = (CityEconomy.describe(spec.cost, "−") if not spec.cost.is_empty() else "无需支付")
	if spec.cost.size() > 3:
		var parts = $Margin/Content/Cost.text.split("，")
		$Margin/Content/Cost.text = "，".join(parts.slice(0,2)) + "\n" + "，".join(parts.slice(2))
	$Margin/Content/Gain.text = (CityEconomy.describe(spec.gain, "+") if not spec.gain.is_empty() else "静候一轮 · 照常消耗")
	$Margin/Content/Reason.text = blocked.split("，")[0]
	$Margin/Content/Reason.visible = not blocked.is_empty()
	$Margin.modulate = Color(0.65, 0.72, 0.71) if disabled else Color.WHITE
	tooltip_text = "%s\n支付　%s\n收益　%s\n%s" % [spec.place, $Margin/Content/Cost.text, $Margin/Content/Gain.text, blocked]
