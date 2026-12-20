extends RefCounted

# 整台电脑上的陪伴模式共用检查偏好。跳过的版本、未完成事务不跟随 .yuhuan 文件迁移。
const CONFIG:="user://updates-v1.cfg"
const WORKER:="YuhuanUpdate.exe"
const CHECK:=251
const APPLY:=252
const AUTO:=253
const SKIP:=254
const CANCEL:=255
const DAY:=86400
const ACTIVE:=["checking","download","verify","probe","ready","restarting","cancel"]
var current:=str(ProjectSettings.get_setting("application/config/version","0.0.0"))
var installed:=false
var enabled:=false
var automatic:=true
var skipped:=""
var last:=0
var checked:=""
var phase:="idle"
var detail:=""
var offer:={}
var received:=0
var notify:=false
var token:=""
var pid:=-1
var manual:=false
var applying:=false
var handed_off:=false
var since:=.0
var interval:=.0
var wait_for:=22.
var serial:=0
var directory:=""
var helper:=""
var prefs:=""

func busy() -> bool:return phase in ACTIVE

func available() -> bool:
	return not offer.is_empty() and str(offer.get("version",""))!=skipped and phase not in ["current","success"]

func badge() -> String:
	if applying and busy():return "更新中…"
	if available():return "发现 "+str(offer.version)
	if phase=="error" and manual:return "检查失败 · 重试"
	return "v"+current+" · 检查更新"

func init() -> void:
	if not OS.has_feature("windows") or OS.has_feature("editor"):return
	helper=OS.get_executable_path().get_base_dir().path_join(WORKER)
	installed=FileAccess.file_exists(OS.get_executable_path().get_base_dir().path_join("卸载玉环.exe"))
	prefs=CONFIG
	directory=OS.get_environment("LOCALAPPDATA").path_join("YuhuanDesktop/updates")
	if not FileAccess.file_exists(helper) or not directory.is_absolute_path():
		_error("缺少更新组件，请完整安装或解压")
		return
	enabled=true
	var cfg:=ConfigFile.new()
	if cfg.load(prefs)==OK:
		automatic=bool(cfg.get_value("check","auto",true))
		skipped=str(cfg.get_value("check","skip",""))
		last=int(cfg.get_value("check","last",0))
		checked=str(cfg.get_value("check","date",""))
		var cached:Variant=cfg.get_value("check","offer",{})
		if cached is Dictionary and _valid(cached):offer=cached
		var pending:=str(cfg.get_value("check","pending",""))
		if pending.length()==32 and pending.is_valid_hex_number(false):
			token=pending
			phase="restarting"
			applying=true
		elif not offer.is_empty():phase="available" if available() else "skipped"
	_cleanup()

func _cleanup() -> void:
	var dir:=DirAccess.open(directory)
	if dir==null:return
	for name in dir.get_directories():
		if name.length()!=32 or not name.is_valid_hex_number(false) or name==token or dir.is_link(name):continue
		var path:=directory.path_join(name)
		if not FileAccess.file_exists(path.path_join("state.json")):continue
		var stamp:=FileAccess.get_modified_time(path.path_join("state.json"))
		if stamp>0 and Time.get_unix_time_from_system()-stamp<DAY:continue
		for f in ["state.json","state.json.new","cancel","commit",WORKER]:
			if FileAccess.file_exists(path.path_join(f)):DirAccess.remove_absolute(path.path_join(f))
		DirAccess.remove_absolute(path)

func _save() -> bool:
	if prefs=="":return true
	var cfg:=ConfigFile.new()
	cfg.set_value("check","auto",automatic)
	cfg.set_value("check","skip",skipped)
	cfg.set_value("check","last",last)
	cfg.set_value("check","date",checked)
	cfg.set_value("check","offer",offer)
	cfg.set_value("check","pending",token if phase=="restarting" else "")
	return preload("res://scripts/transfer.gd").write_file(prefs,cfg.encode_to_text())

func due(now:int) -> bool:
	return automatic and not busy() and (last==0 or now-last>=DAY or last-now>600)

func _valid(data:Dictionary) -> bool:
	var v:=str(data.get("version",""))
	var sha:=str(data.get("sha",""))
	if v.split(".").size()!=3 or data.get("installed")!=installed:return false
	var newer:=false
	for j in 3:
		var part:=v.get_slice(".",j)
		if not part.is_valid_int() or part.length()>4 or str(int(part))!=part or int(part)<0:return false
		if newer:continue
		var change:=int(part)-int(current.get_slice(".",j))
		if change<0:return false
		if change>0:newer=true
	return newer and sha.length()==64 and sha.is_valid_hex_number(false) and int(data.get("size",0))>0 and data.get("notes") is String

func _folder() -> String:return directory.path_join(token)

func _flag(name:String) -> bool:
	var file:=FileAccess.open(_folder().path_join(name),FileAccess.WRITE)
	if not file:return false
	file.store_8(1)
	file.close()
	return true

func cancel() -> void:
	if busy() and not handed_off and phase not in ["restarting","cancel"]:
		_flag("cancel")
		phase="cancel"
		serial+=1

func shutdown() -> void:
	if busy() and phase!="restarting":cancel()

func _error(message:String) -> void:
	phase="error"
	detail=message
	pid=-1
	applying=false
	serial+=1

func begin(by_user:bool,install:=false) -> void:
	if busy():return
	if not enabled:
		_error("请使用完整的 Windows 发行包")
		return
	if install and (not available() or not _valid(offer)):return
	manual=by_user
	applying=install
	detail=""
	since=0.
	interval=.0
	received=0
	phase="checking"
	notify=false
	serial+=1
	if not install:
		last=int(Time.get_unix_time_from_system())
		_save()
	token=Crypto.new().generate_random_bytes(16).hex_encode()
	var path:=_folder()
	if DirAccess.make_dir_recursive_absolute(path)!=OK:
		_error("无法创建更新缓存")
		return
	var args:=PackedStringArray(["apply" if install else "check",str(OS.get_process_id()),token])
	var exe:=helper
	if install:
		exe=path.path_join(WORKER)
		if DirAccess.copy_absolute(helper,exe)!=OK or FileAccess.get_sha256(helper)!=FileAccess.get_sha256(exe):
			_error("无法准备更新组件")
			return
		args.append(offer.version)
		args.append(offer.sha)
	pid=OS.create_process(exe,args,false)
	if pid<0:_error("更新组件启动失败")

func action(id:int) -> void:
	match id:
		CHECK:begin(true)
		APPLY:begin(true,true)
		AUTO:
			automatic=not automatic
			if not automatic:
				notify=false
				if busy() and not manual and not applying:cancel()
			if not _save():
				automatic=not automatic
				if not busy():_error("检查偏好保存失败")
		SKIP:
			if busy() or offer.is_empty():return
			skipped="" if skipped==offer.version else offer.version
			notify=false
			phase="skipped" if skipped!="" else "available"
			if not _save():_error("跳过偏好保存失败")
		CANCEL:cancel()
	serial+=1

func _accept(data:Dictionary) -> void:
	var status:=str(data.get("phase",""))
	if phase=="cancel" and status!="error":return
	if phase=="restarting" and status not in ["success","error"]:return
	if status=="checking":return
	var old:=phase
	if status in ["available","current"]:
		var fresh:Dictionary=data.offer if data.get("offer") is Dictionary else {}
		if status=="available" and not _valid(fresh):
			_error("发行包信息不完整")
			return
		checked=Time.get_datetime_string_from_system(false,true).left(16)
		var previous:=str(offer.get("version",""))
		offer=fresh if status=="available" else {}
		phase=status
		if status=="available":
			if skipped==offer.version:phase="skipped"
			notify=not manual and automatic and available() and previous!=offer.version
		_save()
	elif status=="error":
		var was_cancel:=phase=="cancel"
		_error(str(data.get("detail","更新失败")))
		if was_cancel:
			phase="available" if not offer.is_empty() else "idle"
			detail="已取消"
		if old=="restarting":_save()
	elif status=="success":
		offer={}
		skipped=""
		phase="success"
		detail=str(data.get("detail","更新完成"))
		applying=false
		_save()
	elif applying and status in ["download","verify","probe","ready"]:
		phase=status
		received=maxi(received,int(data.get("bytes",0)))
	else:return
	serial+=1

# 工作进程先通过自检，应用保存当前偏好后才写入 commit。普通退出与取消都不授权替换。
func commit() -> bool:
	if phase!="ready" or not applying:return false
	if pid<=0 or not OS.is_process_running(pid):
		_error("更新进程中断，当前版仍可使用")
		return false
	phase="restarting"
	if not _save() or not _flag("commit"):
		_flag("cancel")
		_error("无法保存更新状态，已中止")
		_save()
		return false
	handed_off=true
	return true

func tick(dt:float,can_check:bool) -> void:
	if not enabled or handed_off:return
	interval-=dt
	since+=dt
	wait_for-=dt
	if interval>0.:return
	if not busy():
		interval=2.
		if can_check and wait_for<=0. and due(int(Time.get_unix_time_from_system())):begin(false)
		return
	interval=.22
	var path:=_folder().path_join("state.json")
	var exited:=pid>0 and not OS.is_process_running(pid)
	if FileAccess.file_exists(path):
		var data:Variant=JSON.parse_string(FileAccess.get_file_as_string(path))
		if data is Dictionary:_accept(data)
	if not busy():return
	if phase=="restarting":
		if since>90.:
			_error("更新进程未响应，请检查当前版本")
			_save()
		return
	if exited:
		_error("更新进程中断，当前版仍可使用")
	elif since>(3600. if applying else 130.):
		_flag("cancel")
		_error("等待更新超时，请重新尝试")

# 与正式导出的无窗口自检一起运行，不读取用户配置，也不发起网络请求。
static func verify() -> bool:
	var u=load("res://scripts/updater.gd").new()
	if OS.has_feature("windows") and not OS.has_feature("editor"):
		if not FileAccess.file_exists(OS.get_executable_path().get_base_dir().path_join(WORKER)):return false
	u.current="0.9.9"
	u.last=50000
	if u.due(50000+DAY-1) or not u.due(50000+DAY):return false
	u.action(AUTO)
	if u.due(50000+DAY):return false
	u.action(AUTO)
	var test:={"version":"0.10.0","size":12000,"installed":false,"notes":"稳定版","sha":"a".repeat(64)}
	for v in ["0.9.9","0.9.8","0.10.0-rc","1.2.3.4","1.0.bad"]:
		test.version=v
		if u._valid(test):return false
	test.version="0.10.0"
	for setup in [true,false]:
		u.installed=setup
		test.installed=not setup
		if u._valid(test):return false
		test.installed=setup
		u.offer={}
		u._accept({"phase":"available","offer":test})
		if not u.available() or not u.notify:return false
		u.action(SKIP)
		u._accept({"phase":"available","offer":test})
		if u.available() or u.notify:return false
		u.action(SKIP)
		if not u.available():return false
		u._accept({"phase":"current"})
		if u.available():return false
	return true
