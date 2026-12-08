extends RefCounted

const ROOT := "user://careers"
var current := ""

func allocate()->bool:
	var root_path:=ProjectSettings.globalize_path(ROOT)
	if DirAccess.make_dir_recursive_absolute(root_path)!=OK:return false
	var stem:="voyage-%d"%int(Time.get_unix_time_from_system()*1000.)
	for serial in 1000:
		var candidate:=ROOT.path_join(stem+"-%03d"%serial)
		if DirAccess.make_dir_absolute(ProjectSettings.globalize_path(candidate))==OK:
			current=candidate
			return true
	return false

func files(folder:String,group:String)->Array[String]:
	var found:Array[String]=[]
	var directory:=DirAccess.open(ProjectSettings.globalize_path(folder).simplify_path())
	if directory==null:return found
	for file in directory.get_files():
		if file.begins_with(group) and file.ends_with(".cfg"):found.append(folder.path_join(file))
	found.sort()
	found.reverse()
	return found

func list_paths(legacy:Array)->Array:
	var paths:Array=[]
	var directory:=DirAccess.open(ProjectSettings.globalize_path(ROOT).simplify_path())
	if directory!=null:
		for id in directory.get_directories():
			var folder:=ROOT.path_join(id)
			for path in files(folder,""):paths.append(path)
			if FileAccess.file_exists(folder+"/resume.cfg.bak"):
				paths.append(folder+"/resume.cfg.bak")
	paths.sort_custom(func(a,b):
		var ta:=FileAccess.get_modified_time(a)
		var tb:=FileAccess.get_modified_time(b)
		if ta!=tb:return ta>tb
		if a.ends_with(".bak")!=b.ends_with(".bak"):return b.ends_with(".bak")
		return a>b)
	for path in legacy:
		if FileAccess.file_exists(path):paths.append(path)
	return paths

func resume_paths(legacy:Array)->Array:
	var paths:=list_paths(legacy)
	var last:=ConfigFile.new()
	if FileAccess.file_exists(ROOT+"/last.ini") and last.load(ROOT+"/last.ini")==OK:
		var preferred:String=last.get_value("career","resume","")
		if preferred in paths:
			paths.erase(preferred)
			paths.push_front(preferred)
	return paths

func on_load(path:String):
	current=path.get_base_dir() if path.begins_with(ROOT+"/") else ROOT.path_join("original-voyage")

func atomic_save(cfg:ConfigFile,path:String)->bool:
	var full:=ProjectSettings.globalize_path(path)
	if DirAccess.make_dir_recursive_absolute(full.get_base_dir())!=OK:return false
	if cfg.save(full+".tmp")!=OK:return false
	if FileAccess.file_exists(full):
		if DirAccess.copy_absolute(full,full+".bak.tmp")!=OK:return false
		if DirAccess.rename_absolute(full+".bak.tmp",full+".bak")!=OK:return false
	return DirAccess.rename_absolute(full+".tmp",full)==OK

func store(cfg:ConfigFile,kind:String)->bool:
	if current.is_empty() and not allocate():return false
	if kind!="resume":
		var serial:=int(Time.get_unix_time_from_system()*1000000.)
		var name:=current.path_join("%s-%d.cfg"%[kind,serial])
		while FileAccess.file_exists(name):
			serial+=1
			name=current.path_join("%s-%d.cfg"%[kind,serial])
		if not atomic_save(cfg,name):return false
	if not atomic_save(cfg,current.path_join("resume.cfg")):return false
	var last:=ConfigFile.new()
	last.set_value("career","resume",current.path_join("resume.cfg"))
	if not atomic_save(last,ROOT+"/last.ini"):return false
	if kind=="auto":
		var autos:=files(current,"auto-")
		for i in range(3,autos.size()):DirAccess.remove_absolute(ProjectSettings.globalize_path(autos[i]))
	return true

func backup_inventory(path:String)->bool:
	var from:=ProjectSettings.globalize_path(path)
	var fingerprint:=FileAccess.get_sha256(from)
	if fingerprint.is_empty():return false
	var target:=from.get_base_dir().path_join("before-inventory-"+fingerprint+".backup")
	if FileAccess.file_exists(target):return FileAccess.get_sha256(target)==fingerprint
	if DirAccess.copy_absolute(from,target+".tmp")!=OK:return false
	if FileAccess.get_sha256(target+".tmp")!=fingerprint:return false
	return DirAccess.rename_absolute(target+".tmp",target)==OK
