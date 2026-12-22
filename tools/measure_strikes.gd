extends SceneTree
func _initialize():
	go()
func go():
	await process_frame
	for f in ["Knight","Skeleton_Minion"]:
		var n: Node = load("res://assets/characters/%s.glb"%f).instantiate()
		root.add_child(n)
		pass
		var sk: Skeleton3D = n.find_children("*","Skeleton3D")[0]
		var ap: AnimationPlayer = n.find_children("*","AnimationPlayer")[0]
		var bones=[]
		for i in sk.get_bone_count(): bones.append(sk.get_bone_name(i))
		if f!="Knight": 
			for a in ["2H_Melee_Attack_Chop","1H_Melee_Attack_Jump_Chop","Unarmed_Melee_Attack_Punch_A","Spellcast_Raise","Throw"]: an(ap,sk,a)
			continue
		for a in ap.get_animation_list():
			if "Attack" in a or a.begins_with("Dodge") or a.begins_with("Spell") or a in ["Block_Attack","Jump_Start","Interact","Use_Item"]: an(ap,sk,a)
	quit()
func an(ap,sk,a):
	var L=ap.get_animation(a).length
	var o=""
	for side in ["handslot.r","handslot.l","toes.r"]:
		if side=="handslot.l" and not "Dual" in a: continue
		if side=="toes.r" and not "Kick" in a: continue
		var prev=null; var v=[]
		var t=0.0
		while t<=L:
			ap.play(a); ap.seek(t,true)
			var g=sk.get_bone_global_pose(sk.find_bone(side))
			var p=g*Vector3(0,1.2,0)
			if prev!=null: v.append(p.distance_to(prev)*30)
			prev=p; t+=1.0/30
		var peaks=[]
		for i in range(1,v.size()-1):
			if v[i]>=v[i-1] and v[i]>v[i+1] and v[i]>9: peaks.append("%.2f(%d)"%[(i+0.5)/30,v[i]])
		o+=side.right(1)+":"+" ".join(peaks)+"  "
	print(a," L=%.2f "%L,o)
