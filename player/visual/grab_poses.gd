class_name GrabPoses
extends RefCounted
## What each grab looks like. Ids match TrickNames.GRABS; hands and points follow RiderPose.


static func apply(id: int, board: bool, p: RiderPose) -> void:
	if board:
		_board(id, p)
	else:
		_ski(id, p)


static func _ski(id: int, p: RiderPose) -> void:
	p.pelvis = Vector3(0, 0.46, 0.10)
	p.pelvis_rot = Vector3(-0.35, 0, 0)
	p.chest_rot = Vector3(-0.55, 0, 0)
	p.head_rot = Vector3(0.45, 0, 0)
	p.hand_l = Vector3(-0.62, 0.42, 0.02)
	p.hand_r = Vector3(0.62, 0.42, 0.02)
	match id:
		1:  # Safety: same hand, outside edge under the boot
			p.pelvis_rot = Vector3(-0.25, -0.25, -0.35)
			p.chest_rot = Vector3(-0.45, -0.1, -0.45)
			p.grab_r = 1.0
			p.point_r = Vector3(0.09, 0.03, 0.02)
			p.gear_l_rot = Vector3(0.10, 0.10, 0)
		2:  # Mute: hand crosses to the other ski, tips crossed
			p.gear_l_rot = Vector3(0.12, -0.42, 0)
			p.gear_r_rot = Vector3(0.12, 0.42, 0)
			p.gear_l = Vector3(-0.10, 0.02, 0)
			p.gear_r = Vector3(0.10, -0.03, 0)
			p.chest_rot = Vector3(-0.70, 0.45, 0.15)
			p.grab_r = 1.0
			p.grab_r_left = true
			p.point_r = Vector3(0.02, 0.05, -0.30)
		3:  # Japan: reach behind the knee, tweak hard
			p.pelvis_rot = Vector3(-0.10, 0.45, 0.45)
			p.chest_rot = Vector3(-0.35, 0.35, 0.25)
			p.gear_l_rot = Vector3(-0.45, 0.35, 0.30)
			p.gear_r_rot = Vector3(-0.35, 0.30, 0.30)
			p.grab_r = 1.0
			p.grab_r_left = true
			p.point_r = Vector3(0.06, 0.05, 0.24)
		4:  # Tail
			p.gear_r_rot = Vector3(0.55, 0.05, 0)
			p.gear_r = Vector3(0.14, 0.10, 0.02)
			p.gear_l_rot = Vector3(-0.15, 0, 0)
			p.pelvis_rot = Vector3(0.10, -0.35, -0.10)
			p.chest_rot = Vector3(0.05, -0.55, -0.35)
			p.grab_r = 1.0
			p.point_r = Vector3(0.0, 0.08, 0.66)
		5:  # Truck Driver: both tips
			p.pelvis = Vector3(0, 0.50, 0.22)
			p.gear_l_rot = Vector3(0.50, 0, 0)
			p.gear_r_rot = Vector3(0.50, 0, 0)
			p.pelvis_rot = Vector3(-0.35, 0, 0)
			p.chest_rot = Vector3(-0.80, 0, 0)
			p.grab_l = 1.0
			p.grab_r = 1.0
			p.point_l = Vector3(0, 0.09, -0.74)
			p.point_r = Vector3(0, 0.09, -0.74)
		6:  # Stale: far hand behind the leg
			p.pelvis_rot = Vector3(-0.15, -0.5, -0.30)
			p.chest_rot = Vector3(-0.35, -0.35, -0.35)
			p.gear_l_rot = Vector3(-0.25, 0.15, -0.2)
			p.gear_r_rot = Vector3(-0.35, 0.10, -0.2)
			p.grab_l = 1.0
			p.grab_l_left = false
			p.point_l = Vector3(-0.06, 0.05, 0.22)
		7:  # Double Safety
			p.gear_l = Vector3(-0.24, 0, 0)
			p.gear_r = Vector3(0.24, 0, 0)
			p.gear_l_rot = Vector3(0.12, 0.35, 0.25)
			p.gear_r_rot = Vector3(0.12, -0.35, -0.25)
			p.chest_rot = Vector3(-0.72, 0, 0)
			p.grab_l = 1.0
			p.grab_r = 1.0
			p.point_l = Vector3(-0.08, 0.03, 0.0)
			p.point_r = Vector3(0.08, 0.03, 0.0)
		8:  # Rocket Air: sit back, skis to the sky
			p.pelvis = Vector3(0, 0.44, 0.40)
			p.gear_l_rot = Vector3(1.05, 0, 0)
			p.gear_r_rot = Vector3(1.05, 0, 0)
			p.pelvis_rot = Vector3(0.10, 0, 0)
			p.chest_rot = Vector3(-0.55, 0, 0)
			p.grab_l = 1.0
			p.grab_r = 1.0
			p.point_l = Vector3(0, 0.07, -0.55)
			p.point_r = Vector3(0, 0.07, -0.55)


static func _board(id: int, p: RiderPose) -> void:
	# regular stance: the body faces +X, left hand leads
	p.pelvis = Vector3(-0.08, 0.44, 0.0)
	p.pelvis_rot = Vector3(-0.35, -1.15, 0)
	p.chest_rot = Vector3(-0.50, 0.15, 0)
	p.head_rot = Vector3(0.35, 0.55, 0)
	p.hand_l = Vector3(-0.62, 0.40, 0.05)
	p.hand_r = Vector3(0.62, 0.40, 0.05)
	match id:
		1:  # Indy: back hand, toe edge
			p.grab_r = 1.0
			p.point_r = Vector3(0.15, 0.03, 0.08)
			p.gear_l_rot = Vector3(0.10, 0, 0.18)
		2:  # Mute: front hand, toe edge
			p.grab_l = 1.0
			p.point_l = Vector3(0.15, 0.03, -0.06)
			p.gear_l_rot = Vector3(-0.08, 0.25, 0.15)
		3:  # Melon: front hand, heel edge
			p.pelvis = Vector3(0.02, 0.44, 0.04)
			p.pelvis_rot = Vector3(0.05, -1.0, 0.1)
			p.chest_rot = Vector3(-0.05, 0.35, 0.45)
			p.grab_l = 1.0
			p.point_l = Vector3(-0.15, 0.03, -0.04)
			p.gear_l_rot = Vector3(0.12, -0.30, -0.18)
		4:  # Tail
			p.pelvis_rot = Vector3(-0.10, -1.20, -0.15)
			p.chest_rot = Vector3(-0.25, 0.10, -0.60)
			p.grab_r = 1.0
			p.point_r = Vector3(0.02, 0.10, 0.72)
			p.gear_l_rot = Vector3(0.42, 0, 0.0)
			p.gear_l = Vector3(0, 0.05, -0.03)
		5:  # Method: heel edge, board pulled up behind the back
			p.pelvis = Vector3(0.20, 0.52, 0.04)
			p.pelvis_rot = Vector3(0.45, -0.85, 0.10)
			p.chest_rot = Vector3(0.30, 0.45, 0.45)
			p.head_rot = Vector3(0.0, 0.55, 0)
			p.hand_r = Vector3(0.55, 0.62, 0.05)
			p.grab_l = 1.0
			p.point_l = Vector3(-0.15, 0.03, -0.10)
			p.gear_l_rot = Vector3(0.18, -0.75, -0.55)
		6:  # Stalefish: back hand, heel edge
			p.pelvis = Vector3(0.04, 0.44, 0.0)
			p.pelvis_rot = Vector3(0.0, -1.35, -0.1)
			p.chest_rot = Vector3(-0.05, -0.30, -0.50)
			p.grab_r = 1.0
			p.point_r = Vector3(-0.15, 0.03, 0.10)
			p.gear_l_rot = Vector3(0.0, 0.35, -0.12)
		7:  # Nose
			p.pelvis_rot = Vector3(-0.15, -1.05, 0.15)
			p.chest_rot = Vector3(-0.30, 0.20, 0.60)
			p.grab_l = 1.0
			p.point_l = Vector3(0.02, 0.10, -0.72)
			p.gear_l_rot = Vector3(-0.42, 0, 0)
		8:  # Rocket Air
			p.pelvis = Vector3(-0.02, 0.46, 0.34)
			p.pelvis_rot = Vector3(-0.05, -0.55, 0.0)
			p.chest_rot = Vector3(-0.55, 0.35, 0)
			p.grab_l = 1.0
			p.grab_r = 1.0
			p.point_l = Vector3(-0.08, 0.10, -0.68)
			p.point_r = Vector3(0.08, 0.10, -0.68)
			p.gear_l_rot = Vector3(1.0, 0, 0)
