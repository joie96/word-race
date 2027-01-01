extends RefCounted

# A fixed, verified map of PCK blocks travels with this game version. Only
# the compressed asset bytes are retrieved. The same stream works offline
# with Packages/vX.Y.Z/*.bin beside the game.
const STALL_MS := 35000
const READ_SIZE := 512 * 1024
const RETRIES := 3

var plan: Dictionary
var base: String
var target: String
var pack: String
var total := 0
var finished := 0
var _lock := Mutex.new()
var _cancelled := false
var _view := ["initial", 0, 0]
var _changed := 0
var _network_error := ""
var _client := HTTPClient.new()
var _buffer := PackedByteArray()
var _position := 0
var _last := 0
var _local: FileAccess


func _init(data: Dictionary, directory: String) -> void:
	plan = data
	base = directory
	target = base.path_join("WorldRace-%s-%s" % [plan.version,plan.platform])
	pack = target.path_join("WorldRace.pck")
	for package in plan.packages:
		for block in package.blocks:
			total += int(block.size)


func status() -> Array:
	_lock.lock()
	var result := _view
	_lock.unlock()
	return result


func cancel() -> void:
	_lock.lock()
	_cancelled = true
	_lock.unlock()


func stopped() -> bool:
	_lock.lock()
	var result := _cancelled
	_lock.unlock()
	return result


func progress(stage: String, current := 0, maximum := 0) -> void:
	var now := Time.get_ticks_msec()
	if stage == _view[0] and now - _changed < 75 and current < maximum:
		return
	_changed = now
	_lock.lock()
	_view = [stage,current,maximum]
	_lock.unlock()


func _hash(data: PackedByteArray) -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(data)
	return ctx.finish().hex_encode()


func _fingerprint(path: String) -> String:
	return "%s\n%d\n%s" % [path,FileAccess.get_modified_time(path),plan.sha]


func _receipt() -> String:
	return "user://world-race-" + str(plan.sha).left(18) + ".verified"


func _remember(path: String) -> void:
	var mark := FileAccess.open(_receipt(),FileAccess.WRITE)
	if mark:
		mark.store_string(_fingerprint(path))
		mark.close()


func _verified(path: String, cached: bool) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var file := FileAccess.open(path,FileAccess.READ)
	if not file or file.get_length() != int(plan.size):
		return false
	if cached and FileAccess.file_exists(_receipt()) and FileAccess.get_file_as_string(_receipt()) == _fingerprint(path):
		return true
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	var size := int(plan.size)
	while file.get_position() < size:
		if stopped():
			return false
		progress("verify",file.get_position(),size)
		var data := file.get_buffer(mini(4*1024*1024,size-file.get_position()))
		if data.is_empty():
			return false
		ctx.update(data)
	file.close()
	return ctx.finish().hex_encode() == plan.sha


func run(allow_download: bool) -> String:
	finished = 0
	for candidate in [pack,base.path_join("WorldRace.pck")]:
		if _verified(candidate,true):
			pack = candidate
			if not FileAccess.file_exists(_receipt()) or FileAccess.get_file_as_string(_receipt()) != _fingerprint(pack):
				_remember(pack)
			return "ready"
		if stopped():
			return "cancel"
	if not allow_download:
		return "ask"
	if DirAccess.make_dir_recursive_absolute(target) != OK:
		return "folder"
	var dir := DirAccess.open(target)
	var parent := DirAccess.open(base)
	if not dir or not parent or parent.is_link(target.get_file()):
		return "folder"
	for name in ["WorldRace.pck","WorldRace.pck.part","Licenses.txt","transfer.lock"]:
		if dir.is_link(name):
			return "folder"
	var guard := target.path_join("transfer.lock")
	if FileAccess.file_exists(guard):
		var pid := FileAccess.get_file_as_string(guard).to_int()
		if pid > 0 and pid != OS.get_process_id() and OS.is_process_running(pid):
			return "busy"
	var lock_file := FileAccess.open(guard,FileAccess.WRITE)
	if not lock_file:
		return "folder"
	lock_file.store_string(str(OS.get_process_id()))
	lock_file.close()
	var result := _build(dir)
	_disconnect()
	DirAccess.remove_absolute(guard)
	return result


func _build(dir: DirAccess) -> String:
	var partial := pack+".part"
	var resume := FileAccess.file_exists(partial)
	var output := FileAccess.open(partial,FileAccess.READ_WRITE if resume else FileAccess.WRITE_READ)
	if not output:
		return "folder"
	var available := dir.get_space_left()
	# The first ranges can be anywhere in the pack. Its length on disk
	# alone never proves that a single byte of a partial download is valid.
	if available > 0 and available < int(plan.size)-output.get_length()+32*1024*1024:
		return "space"
	var examined := 0
	var remaining: Array = []
	for package in plan.packages:
		var missing: Array = []
		for block in package.blocks:
			if stopped():
				return "cancel"
			if resume:
				progress("resume",examined,total)
				examined += int(block.size)
			if resume and _has_block(output,block):
				finished += int(block.size)
			else:
				missing.append(block)
		if not missing.is_empty():
			remaining.append([package,missing])
	if finished:
		print("Portable resume: %d bytes verified locally" % finished)
	for job in remaining:
		var result := _transfer(output,job[0],job[1])
		if not result.is_empty():
			return result
	if output.get_length() != int(plan.size) and output.resize(int(plan.size)) != OK:
		return "space"
	output.flush()
	output.close()
	if not _verified(partial,false):
		return "cancel" if stopped() else "checksum"
	var notices := FileAccess.open(target.path_join("Licenses.txt"),FileAccess.WRITE)
	if not notices:
		return "folder"
	notices.store_buffer(FileAccess.get_file_as_bytes("res://Licenses.txt"))
	notices.close()
	if DirAccess.rename_absolute(partial,pack) != OK:
		return "folder"
	_remember(pack)
	return "ready"


func _has_block(file: FileAccess, block: Dictionary) -> bool:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	for w in block.writes:
		var start := int(w[1])
		var count := int(w[2])
		if start+count > file.get_length():
			return false
		file.seek(start)
		var bytes := file.get_buffer(count)
		if bytes.size() != count:
			return false
		ctx.update(bytes)
	return ctx.finish().hex_encode() == block.written


func _write(file: FileAccess, block: Dictionary, encoded: PackedByteArray) -> String:
	if _hash(encoded) != block.encoded:
		return "checksum"
	var wrapped := PackedByteArray([0x78,0x9c])
	wrapped.append_array(encoded)
	wrapped.append_array(str(block.adler).hex_decode())
	var raw := wrapped.decompress(int(block.length),FileAccess.COMPRESSION_DEFLATE)
	if raw.size() != int(block.length):
		return "checksum"
	for w in block.writes:
		var start := int(w[0])
		var count := int(w[2])
		file.seek(int(w[1]))
		if not file.store_buffer(raw if count == raw.size() else raw.slice(start,start+count)):
			return "space"
	finished += int(block.size)
	progress("download",finished,total)
	return ""


func _transfer(file: FileAccess, package: Dictionary, blocks: Array) -> String:
	var i := 0
	while i < blocks.size():
		var j := i+1
		var end := int(blocks[i].offset)+int(blocks[i].size)
		while j < blocks.size() and int(blocks[j].offset) == end:
			end += int(blocks[j].size)
			j += 1
		var retries := 0
		while i < j:
			if stopped():
				return "cancel"
			if _open(package,int(blocks[i].offset),end):
				while i < j:
					if stopped():
						return "cancel"
					var data := _read(int(blocks[i].size),true)
					if data.is_empty():
						break
					var error := _write(file,blocks[i],data)
					if not error.is_empty():
						return error
					i += 1
					retries = 0
			_disconnect()
			if i < j:
				if retries >= RETRIES:
					print("Portable data: ",_network_error)
					return "network"
				retries += 1
				progress("retry",finished,total)
				for tick in range(10*retries):
					if stopped():
						return "cancel"
					OS.delay_msec(100)
	return ""


func _disconnect() -> void:
	_client.close()
	_local = null
	_buffer = PackedByteArray()
	_position = 0


func _wait(states: Array) -> bool:
	var deadline := Time.get_ticks_msec()+STALL_MS
	while _client.get_status() in states:
		if stopped() or Time.get_ticks_msec() > deadline or _client.poll() != OK:
			return false
		OS.delay_msec(2)
	return true


func _open(package: Dictionary, start: int, end: int) -> bool:
	_disconnect()
	var relative := "v%s/%s" % [package.version,package.name]
	var local_path := base.path_join("Packages").path_join(relative)
	if FileAccess.file_exists(local_path):
		_network_error = "Could not read the local package "+relative
		_local = FileAccess.open(local_path,FileAccess.READ)
		if not _local or _local.get_length() != int(package.size):
			return false
		_local.seek(start)
		return true
	var url := "https://github.com/%s/releases/download/" % plan.project + relative
	var headers := PackedStringArray(["User-Agent: WorldRace-Game/1","Accept-Encoding: identity",
		"Range: bytes=%d-%d" % [start,end-1]])
	_client.read_chunk_size = READ_SIZE
	for redirect in range(6):
		if not url.begins_with("https://"):
			return false
		var host := url.substr(8).get_slice("/",0)
		if host != "github.com" and not host.ends_with(".githubusercontent.com"):
			return false
		_network_error = "Connection failed for "+host
		_client.close()
		if _client.connect_to_host(host,443,TLSOptions.client()) != OK:
			return false
		if not _wait([HTTPClient.STATUS_RESOLVING,HTTPClient.STATUS_CONNECTING]) or _client.get_status() != HTTPClient.STATUS_CONNECTED:
			return false
		if _client.request(HTTPClient.METHOD_GET,url.substr(8+host.length()),headers) != OK:
			return false
		if not _wait([HTTPClient.STATUS_REQUESTING]) or not _client.has_response():
			return false
		var code := _client.get_response_code()
		var fields := {}
		for line in _client.get_response_headers():
			fields[line.get_slice(":",0).strip_edges().to_lower()] = line.substr(line.find(":")+1).strip_edges()
		if code in [301,302,303,307,308]:
			url = fields.get("location","")
			continue
		_network_error = "HTTP %d for %s" % [code,relative]
		if code == 206:
			var expected := "bytes %d-%d/%d" % [start,end-1,int(package.size)]
			if fields.get("content-range","") != expected:
				return false
		elif code != 200:
			return false
		_last = Time.get_ticks_msec()
		_network_error = "Interrupted transfer of "+relative
		# Some caching proxies return the whole object. Discard its prefix
		# in bounded chunks and verify every block before decoding it.
		if code == 200:
			while start > 0:
				var skip := mini(start,READ_SIZE)
				if _read(skip,false).size() != skip:
					return false
				start -= skip
		return true
	return false


func _read(count: int, report: bool) -> PackedByteArray:
	if _local:
		var data := _local.get_buffer(count)
		return data if data.size() == count else PackedByteArray()
	var result := PackedByteArray()
	while result.size() < count:
		if stopped():
			return PackedByteArray()
		if _position == _buffer.size():
			if _client.get_status() != HTTPClient.STATUS_BODY or _client.poll() != OK:
				return PackedByteArray()
			_buffer = _client.read_response_body_chunk()
			_position = 0
			if _buffer.is_empty():
				if Time.get_ticks_msec() - _last > STALL_MS:
					return PackedByteArray()
				OS.delay_msec(1)
				continue
			_last = Time.get_ticks_msec()
		var take := mini(_buffer.size()-_position,count-result.size())
		result.append_array(_buffer.slice(_position,_position+take))
		_position += take
		if report:
			progress("download",finished+result.size(),total)
	return result
