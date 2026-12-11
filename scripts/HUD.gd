class_name GameHUD
extends CanvasLayer

signal start_clicked
signal resume_clicked
signal restart_clicked
signal main_menu_clicked
signal quit_clicked
signal time_preset_changed(preset: String)
signal bright_mode_toggled(enabled: bool)
signal god_mode_toggled(enabled: bool)
signal speed_boost_toggled(enabled: bool)
signal inf_battery_toggled(enabled: bool)
signal reveal_relic_clicked
signal test_capture_clicked
signal test_capture_alt_clicked
signal skip_cutscene_clicked
signal clothing_toggled(part: String, enabled: bool)
signal clothing_all_toggled(enabled: bool)
signal dialogue_choice(choice: String) # "next", "accept" or "refuse"

var cloth_checks := {}

var menu_panel: Control
var hud_panel: Control
var pause_panel: Control
var end_panel: Control
var cutscene_panel: Control
var lbl_cutscene: Label
var fx_flash: ColorRect
var fx_flash_alpha := 0.0

var lbl_relics: Label
var lbl_status: Label
var lbl_prompt: Label
var lbl_toast: Label
var lbl_timer: Label
var bar_stamina: ProgressBar
var bar_battery: ProgressBar

var dialogue_panel: Control
var lbl_dialogue_name: Label
var lbl_dialogue_text: Label
var btn_dialogue_next: Button
var btn_dialogue_accept: Button
var btn_dialogue_refuse: Button
var transition_rect: ColorRect
var lbl_transition: Label
var objective_text := "OBJETIVO: FALE COM A MAL0 OU COM A HELLBULL"

var lbl_end_title: Label
var lbl_end_desc: Label
var btn_bright: CheckButton
var btn_god: CheckButton
var btn_speed: CheckButton
var btn_bat: CheckButton

var toast_timer := 0.0

func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_main_menu()
	_build_hud()
	_build_pause_menu()
	_build_end_screen()
	_build_cutscene_overlay()
	_build_dialogue()
	_build_transition()
	show_main_menu()

func _process(delta: float) -> void:
	if toast_timer > 0.0:
		toast_timer -= delta
		if toast_timer <= 0.0:
			lbl_toast.visible = false
	if fx_flash != null and fx_flash_alpha > 0.0:
		fx_flash_alpha = max(0.0, fx_flash_alpha - delta * 2.2)
		fx_flash.color.a = fx_flash_alpha

func _make_panel(bg: Color, size: Vector2) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = Color(0.35, 0.55, 0.85, 0.65)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(18)
	p.add_theme_stylebox_override("panel", sb)
	p.custom_minimum_size = size
	return p

func _make_button(text: String, accent: Color = Color(0.18, 0.22, 0.30)) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 36)
	var sb := StyleBoxFlat.new()
	sb.bg_color = accent
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(8)
	b.add_theme_stylebox_override("normal", sb)
	var sbh := sb.duplicate()
	sbh.bg_color = accent.lightened(0.15)
	b.add_theme_stylebox_override("hover", sbh)
	return b

func _build_main_menu() -> void:
	menu_panel = Control.new()
	menu_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(menu_panel)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu_panel.add_child(center)

	var card := _make_panel(Color(0.06, 0.08, 0.12, 0.86), Vector2(520, 360))
	center.add_child(card)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	card.add_child(v)

	var title := Label.new()
	title.text = "SANTUARIO DA NEVOA"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 32)
	title.add_theme_color_override("font_color", Color(0.65, 0.88, 1.0))
	v.add_child(title)

	var sub := Label.new()
	sub.text = "A névoa prendeu o vale, mas ninguém está mais caçando você.\nA Mal0 espera na clareira, ao lado da fogueira. A HellBull espera no caminho a oeste.\nSiga a trilha pela floresta e fale com uma delas (E)... se tiver coragem de aceitar o que ela propõe."
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.add_theme_color_override("font_color", Color(0.84, 0.88, 0.94))
	v.add_child(sub)

	var sep := HSeparator.new()
	v.add_child(sep)

	var keys := Label.new()
	keys.text = "WASD Mover  |  Shift Correr  |  C Agachar  |  F Lanterna  |  E Interagir  |  L Luz Clara  |  Esc Menu/Cheats"
	keys.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	keys.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	keys.add_theme_font_size_override("font_size", 12)
	keys.add_theme_color_override("font_color", Color(0.65, 0.72, 0.82))
	v.add_child(keys)

	var btn_play := _make_button("JOGAR", Color(0.16, 0.50, 0.34))
	btn_play.add_theme_font_size_override("font_size", 18)
	btn_play.pressed.connect(func(): emit_signal("start_clicked"))
	v.add_child(btn_play)

	var btn_quit := _make_button("SAIR", Color(0.45, 0.16, 0.18))
	btn_quit.pressed.connect(func(): emit_signal("quit_clicked"))
	v.add_child(btn_quit)

func _build_hud() -> void:
	hud_panel = Control.new()
	hud_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hud_panel)

	var top_box := _make_panel(Color(0.06, 0.08, 0.12, 0.72), Vector2(390, 95))
	top_box.position = Vector2(18, 18)
	hud_panel.add_child(top_box)

	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 4)
	top_box.add_child(tv)

	lbl_relics = Label.new()
	lbl_relics.text = objective_text
	lbl_relics.add_theme_font_size_override("font_size", 15)
	lbl_relics.add_theme_color_override("font_color", Color(0.55, 0.92, 1.0))
	tv.add_child(lbl_relics)

	lbl_status = Label.new()
	lbl_status.text = "STATUS: SEGURO"
	lbl_status.add_theme_font_size_override("font_size", 14)
	lbl_status.add_theme_color_override("font_color", Color(0.45, 0.95, 0.60))
	tv.add_child(lbl_status)

	lbl_timer = Label.new()
	lbl_timer.text = "TEMPO: 00:00"
	lbl_timer.add_theme_font_size_override("font_size", 13)
	lbl_timer.add_theme_color_override("font_color", Color(0.75, 0.80, 0.88))
	tv.add_child(lbl_timer)

	# Bottom left bars
	var bot_box := _make_panel(Color(0.06, 0.08, 0.12, 0.72), Vector2(260, 86))
	bot_box.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	bot_box.offset_left = 18
	bot_box.offset_bottom = -18
	bot_box.offset_top = -114
	bot_box.offset_right = 278
	hud_panel.add_child(bot_box)

	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", 4)
	bot_box.add_child(bv)

	var ls := Label.new()
	ls.text = "Estamina (Shift)"
	ls.add_theme_font_size_override("font_size", 12)
	bv.add_child(ls)
	bar_stamina = ProgressBar.new()
	bar_stamina.max_value = 100
	bar_stamina.value = 100
	bar_stamina.show_percentage = false
	bar_stamina.custom_minimum_size = Vector2(0, 12)
	bv.add_child(bar_stamina)

	var lb := Label.new()
	lb.text = "Lanterna (F)"
	lb.add_theme_font_size_override("font_size", 12)
	bv.add_child(lb)
	bar_battery = ProgressBar.new()
	bar_battery.max_value = 100
	bar_battery.value = 100
	bar_battery.show_percentage = false
	bar_battery.custom_minimum_size = Vector2(0, 12)
	bv.add_child(bar_battery)

	# Center interaction prompt
	lbl_prompt = Label.new()
	lbl_prompt.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	lbl_prompt.offset_left = -240
	lbl_prompt.offset_right = 240
	lbl_prompt.offset_top = -140
	lbl_prompt.offset_bottom = -100
	lbl_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_prompt.add_theme_font_size_override("font_size", 18)
	lbl_prompt.add_theme_color_override("font_color", Color(1.0, 0.94, 0.55))
	lbl_prompt.visible = false
	hud_panel.add_child(lbl_prompt)

	# Top center toast
	lbl_toast = Label.new()
	lbl_toast.set_anchors_preset(Control.PRESET_CENTER_TOP)
	lbl_toast.offset_left = -320
	lbl_toast.offset_right = 320
	lbl_toast.offset_top = 24
	lbl_toast.offset_bottom = 72
	lbl_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_toast.add_theme_font_size_override("font_size", 17)
	lbl_toast.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0))
	lbl_toast.visible = false
	hud_panel.add_child(lbl_toast)

	# Bottom right hint
	var hint := Label.new()
	hint.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	hint.offset_left = -360
	hint.offset_right = -18
	hint.offset_top = -42
	hint.offset_bottom = -14
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hint.text = "[L] Luz Clara  |  [R] Reiniciar  |  [Esc] Pausa / Cheats"
	hint.add_theme_font_size_override("font_size", 12)
	hint.add_theme_color_override("font_color", Color(0.72, 0.78, 0.86))
	hud_panel.add_child(hint)

func _build_pause_menu() -> void:
	pause_panel = Control.new()
	pause_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(pause_panel)

	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0, 0, 0, 0.55)
	pause_panel.add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	pause_panel.add_child(center)

	var card := _make_panel(Color(0.08, 0.10, 0.14, 0.95), Vector2(460, 500))
	center.add_child(card)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	card.add_child(v)

	var t := Label.new()
	t.text = "PAUSA & CONTROLES DO JOGO"
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_font_size_override("font_size", 20)
	t.add_theme_color_override("font_color", Color(0.65, 0.88, 1.0))
	v.add_child(t)

	var b_res := _make_button("CONTINUAR", Color(0.16, 0.50, 0.34))
	b_res.pressed.connect(func(): emit_signal("resume_clicked"))
	v.add_child(b_res)

	var b_rst := _make_button("REINICIAR FASE", Color(0.20, 0.40, 0.65))
	b_rst.pressed.connect(func(): emit_signal("restart_clicked"))
	v.add_child(b_rst)

	v.add_child(HSeparator.new())

	var lt := Label.new()
	lt.text = "Horario / Iluminacao (so no jogo):"
	lt.add_theme_color_override("font_color", Color(0.80, 0.86, 0.95))
	v.add_child(lt)

	var h_time := HBoxContainer.new()
	h_time.add_theme_constant_override("separation", 6)
	v.add_child(h_time)
	for preset_info in [["Manha", "morning"], ["Tarde", "afternoon"], ["Noite Clara", "clear_night"], ["Sombria", "dark_night"]]:
		var bt := _make_button(preset_info[0], Color(0.22, 0.28, 0.38))
		bt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var key: String = preset_info[1]
		bt.pressed.connect(func(): emit_signal("time_preset_changed", key))
		h_time.add_child(bt)

	btn_bright = CheckButton.new()
	btn_bright.text = "Luz Clara Extra (Tecla L)"
	btn_bright.toggled.connect(func(on): emit_signal("bright_mode_toggled", on))
	v.add_child(btn_bright)

	v.add_child(HSeparator.new())

	var lc := Label.new()
	lc.text = "Cheats / Testes:"
	lc.add_theme_color_override("font_color", Color(0.80, 0.86, 0.95))
	v.add_child(lc)

	btn_god = CheckButton.new()
	btn_god.text = "Invencivel (Inimigos nao capturam)"
	btn_god.toggled.connect(func(on): emit_signal("god_mode_toggled", on))
	v.add_child(btn_god)

	btn_speed = CheckButton.new()
	btn_speed.text = "Super Velocidade (2x)"
	btn_speed.toggled.connect(func(on): emit_signal("speed_boost_toggled", on))
	v.add_child(btn_speed)

	btn_bat = CheckButton.new()
	btn_bat.text = "Lanterna Infinita"
	btn_bat.toggled.connect(func(on): emit_signal("inf_battery_toggled", on))
	v.add_child(btn_bat)

	var b_rev := _make_button("Mostrar Direção da Mal0", Color(0.32, 0.26, 0.52))
	b_rev.pressed.connect(func(): emit_signal("reveal_relic_clicked"))
	v.add_child(b_rev)

	var b_cap := _make_button("Testar Cena com a Mal0", Color(0.55, 0.22, 0.35))
	b_cap.pressed.connect(func(): emit_signal("test_capture_clicked"))
	v.add_child(b_cap)

	var b_cap2 := _make_button("Testar Cena Alternativa (Mal0 - variante 2)", Color(0.45, 0.22, 0.50))
	b_cap2.pressed.connect(func(): emit_signal("test_capture_alt_clicked"))
	v.add_child(b_cap2)

	v.add_child(HSeparator.new())

	var lcl := Label.new()
	lcl.text = "Roupas da Personagem:"
	lcl.add_theme_color_override("font_color", Color(0.80, 0.86, 0.95))
	v.add_child(lcl)

	var row_cl := HBoxContainer.new()
	v.add_child(row_cl)
	var b_cl_on := _make_button("Original (vestida)", Color(0.18, 0.36, 0.30))
	b_cl_on.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_cl_on.pressed.connect(func():
		for k in cloth_checks:
			cloth_checks[k].set_pressed_no_signal(true)
		emit_signal("clothing_all_toggled", true))
	row_cl.add_child(b_cl_on)
	var b_cl_off := _make_button("Remover tudo", Color(0.36, 0.24, 0.34))
	b_cl_off.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_cl_off.pressed.connect(func():
		for k in cloth_checks:
			cloth_checks[k].set_pressed_no_signal(false)
		emit_signal("clothing_all_toggled", false))
	row_cl.add_child(b_cl_off)

	for def in [["top", "Blusa"], ["bottom", "Short"], ["hat", "Chapeu"], ["gloves", "Luvas"], ["shoes", "Chinelos"]]:
		var cb := CheckButton.new()
		cb.text = def[1]
		cb.button_pressed = true
		var part: String = def[0]
		cb.toggled.connect(func(on): emit_signal("clothing_toggled", part, on))
		v.add_child(cb)
		cloth_checks[part] = cb

	v.add_child(HSeparator.new())

	var b_mm := _make_button("MENU PRINCIPAL", Color(0.45, 0.18, 0.20))
	b_mm.pressed.connect(func(): emit_signal("main_menu_clicked"))
	v.add_child(b_mm)

func _build_end_screen() -> void:
	end_panel = Control.new()
	end_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(end_panel)

	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0, 0, 0, 0.68)
	end_panel.add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	end_panel.add_child(center)

	var card := _make_panel(Color(0.08, 0.09, 0.13, 0.95), Vector2(460, 270))
	center.add_child(card)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	card.add_child(v)

	lbl_end_title = Label.new()
	lbl_end_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_end_title.add_theme_font_size_override("font_size", 30)
	v.add_child(lbl_end_title)

	lbl_end_desc = Label.new()
	lbl_end_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_end_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(lbl_end_desc)

	var b_again := _make_button("REINICIAR FASE (R)", Color(0.16, 0.52, 0.36))
	b_again.add_theme_font_size_override("font_size", 17)
	b_again.pressed.connect(func(): emit_signal("restart_clicked"))
	v.add_child(b_again)

	var b_menu := _make_button("MENU PRINCIPAL", Color(0.25, 0.30, 0.40))
	b_menu.pressed.connect(func(): emit_signal("main_menu_clicked"))
	v.add_child(b_menu)

func _build_cutscene_overlay() -> void:
	cutscene_panel = Control.new()
	cutscene_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	cutscene_panel.visible = false
	add_child(cutscene_panel)

	fx_flash = ColorRect.new()
	fx_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	fx_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fx_flash.color = Color(0.75, 0.12, 0.25, 0.0)
	cutscene_panel.add_child(fx_flash)

	var bar := _make_panel(Color(0.05, 0.06, 0.10, 0.82), Vector2(640, 56))
	bar.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	bar.offset_left = -320
	bar.offset_right = 320
	bar.offset_top = -76
	bar.offset_bottom = -16
	cutscene_panel.add_child(bar)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	bar.add_child(hb)

	lbl_cutscene = Label.new()
	lbl_cutscene.text = "CENA DE CAPTURA"
	lbl_cutscene.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl_cutscene.add_theme_color_override("font_color", Color(1.0, 0.72, 0.55))
	hb.add_child(lbl_cutscene)

	var b_skip := _make_button("Proximo (Espaco)", Color(0.28, 0.36, 0.54))
	b_skip.pressed.connect(func(): emit_signal("skip_cutscene_clicked"))
	hb.add_child(b_skip)

	var b_rst := _make_button("Reiniciar (R)", Color(0.18, 0.48, 0.34))
	b_rst.pressed.connect(func(): emit_signal("restart_clicked"))
	hb.add_child(b_rst)

func _build_dialogue() -> void:
	dialogue_panel = Control.new()
	dialogue_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	dialogue_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dialogue_panel.visible = false
	add_child(dialogue_panel)

	var card := _make_panel(Color(0.05, 0.06, 0.10, 0.90), Vector2(760, 190))
	card.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	card.offset_left = -380
	card.offset_right = 380
	card.offset_top = -222
	card.offset_bottom = -28
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	dialogue_panel.add_child(card)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	card.add_child(v)

	lbl_dialogue_name = Label.new()
	lbl_dialogue_name.text = "MAL0"
	lbl_dialogue_name.add_theme_font_size_override("font_size", 19)
	lbl_dialogue_name.add_theme_color_override("font_color", Color(1.0, 0.55, 0.62))
	v.add_child(lbl_dialogue_name)

	lbl_dialogue_text = Label.new()
	lbl_dialogue_text.custom_minimum_size = Vector2(0, 62)
	lbl_dialogue_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_dialogue_text.add_theme_font_size_override("font_size", 18)
	lbl_dialogue_text.add_theme_color_override("font_color", Color(0.94, 0.95, 0.98))
	v.add_child(lbl_dialogue_text)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	v.add_child(row)

	btn_dialogue_next = _make_button("Continuar  ▸", Color(0.20, 0.36, 0.55))
	btn_dialogue_next.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_dialogue_next.pressed.connect(func(): emit_signal("dialogue_choice", "next"))
	row.add_child(btn_dialogue_next)

	btn_dialogue_accept = _make_button("Aceitar", Color(0.55, 0.20, 0.34))
	btn_dialogue_accept.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_dialogue_accept.pressed.connect(func(): emit_signal("dialogue_choice", "accept"))
	row.add_child(btn_dialogue_accept)

	btn_dialogue_refuse = _make_button("Recusar agora", Color(0.24, 0.28, 0.36))
	btn_dialogue_refuse.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_dialogue_refuse.pressed.connect(func(): emit_signal("dialogue_choice", "refuse"))
	row.add_child(btn_dialogue_refuse)

func show_dialogue(speaker: String, text: String, show_choices: bool) -> void:
	dialogue_panel.visible = true
	lbl_dialogue_name.text = speaker
	lbl_dialogue_text.text = text
	btn_dialogue_next.visible = not show_choices
	btn_dialogue_accept.visible = show_choices
	btn_dialogue_refuse.visible = show_choices
	if show_choices:
		btn_dialogue_accept.grab_focus()
	else:
		btn_dialogue_next.grab_focus()

func hide_dialogue() -> void:
	dialogue_panel.visible = false
	get_viewport().gui_release_focus()

func _build_transition() -> void:
	# Full-screen fog fade used between menu / gameplay / dialogue / cutscene / end.
	transition_rect = ColorRect.new()
	transition_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	transition_rect.color = Color(0.04, 0.05, 0.09, 1.0)
	transition_rect.modulate.a = 0.0
	transition_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	transition_rect.visible = false
	add_child(transition_rect)

	lbl_transition = Label.new()
	lbl_transition.set_anchors_preset(Control.PRESET_CENTER)
	lbl_transition.offset_left = -340
	lbl_transition.offset_right = 340
	lbl_transition.offset_top = -28
	lbl_transition.offset_bottom = 28
	lbl_transition.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_transition.add_theme_font_size_override("font_size", 22)
	lbl_transition.add_theme_color_override("font_color", Color(0.82, 0.88, 0.98))
	lbl_transition.modulate.a = 0.0
	transition_rect.add_child(lbl_transition)

func fade_out(duration: float = 0.55, caption: String = "") -> void:
	transition_rect.visible = true
	transition_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	lbl_transition.text = caption
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(transition_rect, "modulate:a", 1.0, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if caption != "":
		tw.tween_property(lbl_transition, "modulate:a", 1.0, duration * 0.8).set_delay(duration * 0.2)
	await tw.finished

func fade_in(duration: float = 0.65) -> void:
	transition_rect.visible = true
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(transition_rect, "modulate:a", 0.0, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(lbl_transition, "modulate:a", 0.0, duration * 0.6)
	await tw.finished
	transition_rect.visible = false
	transition_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl_transition.text = ""

func cover_screen() -> void:
	transition_rect.visible = true
	transition_rect.modulate.a = 1.0
	transition_rect.mouse_filter = Control.MOUSE_FILTER_STOP

func set_objective(text: String) -> void:
	objective_text = text
	if lbl_relics != null:
		lbl_relics.text = text

func show_cutscene(title: String) -> void:
	menu_panel.visible = false
	hud_panel.visible = false
	pause_panel.visible = false
	end_panel.visible = false
	dialogue_panel.visible = false
	cutscene_panel.visible = true
	lbl_cutscene.text = title

func trigger_capture_flash(col: Color = Color(0.85, 0.15, 0.30), strength: float = 0.45) -> void:
	if fx_flash != null:
		fx_flash.color = Color(col.r, col.g, col.b, strength)
		fx_flash_alpha = strength

func show_main_menu() -> void:
	menu_panel.visible = true
	hud_panel.visible = false
	pause_panel.visible = false
	end_panel.visible = false
	cutscene_panel.visible = false
	dialogue_panel.visible = false

func show_gameplay() -> void:
	menu_panel.visible = false
	hud_panel.visible = true
	pause_panel.visible = false
	end_panel.visible = false
	cutscene_panel.visible = false
	dialogue_panel.visible = false

func show_pause() -> void:
	pause_panel.visible = true

func show_end(won: bool, reason: String, elapsed: float, custom_title: String = "") -> void:
	hud_panel.visible = false
	pause_panel.visible = false
	cutscene_panel.visible = false
	dialogue_panel.visible = false
	end_panel.visible = true
	var mins := int(elapsed) / 60
	var secs := int(elapsed) % 60
	if custom_title != "":
		lbl_end_title.text = custom_title
		lbl_end_title.add_theme_color_override("font_color", Color(1.0, 0.62, 0.72))
	elif won:
		lbl_end_title.text = "SELO QUEBRADO — VOCÊ ESCAPOU!"
		lbl_end_title.add_theme_color_override("font_color", Color(0.45, 0.96, 0.65))
	else:
		lbl_end_title.text = "VOCÊ FOI CAPTURADO"
		lbl_end_title.add_theme_color_override("font_color", Color(1.0, 0.42, 0.42))
	lbl_end_desc.text = "%s\nTempo da tentativa: %02d:%02d" % [reason, mins, secs]

func show_toast(msg: String, duration: float = 3.5) -> void:
	lbl_toast.text = msg
	lbl_toast.visible = true
	toast_timer = duration

func update_hud(relics_done: int, relics_total: int, stamina: float, battery: float, danger_level: int, elapsed: float, prompt: String) -> void:
	if relics_total > 0:
		lbl_relics.text = "RELÍQUIAS DE LUZ: %d / %d" % [relics_done, relics_total]
	else:
		lbl_relics.text = objective_text
	bar_stamina.value = stamina
	bar_battery.value = battery
	var mins := int(elapsed) / 60
	var secs := int(elapsed) % 60
	lbl_timer.text = "TEMPO: %02d:%02d" % [mins, secs]

	if danger_level == 2:
		lbl_status.text = "STATUS: PERSEGUIDO!"
		lbl_status.add_theme_color_override("font_color", Color(1.0, 0.35, 0.35))
	elif danger_level == 1:
		lbl_status.text = "STATUS: ELA ESTÁ POR PERTO..."
		lbl_status.add_theme_color_override("font_color", Color(1.0, 0.72, 0.78))
	else:
		lbl_status.text = "STATUS: FLORESTA CALMA"
		lbl_status.add_theme_color_override("font_color", Color(0.45, 0.95, 0.60))

	lbl_prompt.visible = prompt != ""
	lbl_prompt.text = prompt
