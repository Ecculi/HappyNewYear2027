class_name ShareLink
## Message <-> URL fragment. The fragment is never sent to the web server.

const PREFIX := "#t="


static func encode(message: String) -> String:
	return Marshalls.utf8_to_base64(message).replace("+", "-").replace("/", "_").replace("=", "")


## Returns "" for anything that is not a valid message.
static func decode(code: String) -> String:
	var pattern := RegEx.create_from_string("^[A-Za-z0-9_-]{1,2000}$")
	if pattern.search(code) == null or code.length() % 4 == 1:
		return ""
	var padded := code.replace("-", "+").replace("_", "/")
	while padded.length() % 4 != 0:
		padded += "="
	return Marshalls.base64_to_utf8(padded)


static func read_from_page() -> String:
	if not OS.has_feature("web"):
		return ""
	var fragment = JavaScriptBridge.eval("window.location.hash", true)
	if fragment is String and fragment.begins_with(PREFIX):
		return decode(fragment.trim_prefix(PREFIX))
	return ""


## The page with the logo has an address of its own; see tools/write_wave_page.py.
## Elsewhere than on the web it is chosen with `-- --wave` on the command line.
static func is_wave_page() -> bool:
	if not OS.has_feature("web"):
		return "--wave" in OS.get_cmdline_user_args()
	return is_wave_path(str(JavaScriptBridge.eval("window.location.pathname", true)))


static func is_wave_path(path: String) -> bool:
	return path.trim_suffix("index.html").ends_with("/wave/")


## Whether the page was reloaded by hand; then it asks for a text even if the address
## has one. A link opened over the running page also reloads it, but leaves a mark
## (see html/head_include in export_presets.cfg).
static func is_reloaded() -> bool:
	if not OS.has_feature("web"):
		return false
	# As text: a JavaScript boolean does not arrive as a GDScript bool.
	return str(JavaScriptBridge.eval("""(function () {
		var opened = false;
		try { opened = sessionStorage.getItem('opened') !== null; sessionStorage.removeItem('opened'); } catch (e) {}
		var entry = performance.getEntriesByType('navigation')[0];
		return !opened && entry && entry.type === 'reload' ? 'yes' : 'no';
	})()""", true)) == "yes"


## Makes the address of the page a link to the message.
static func write_to_page(message: String) -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("history.replaceState(null, '', location.pathname + location.search + '%s')" % (PREFIX + encode(message)), true)


## Takes the message out of the address bar.
static func clear_page() -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("history.replaceState(null, '', location.pathname + location.search)", true)


static func copy(message: String) -> void:
	if not OS.has_feature("web"):
		DisplayServer.clipboard_set(PREFIX + encode(message))
		return
	JavaScriptBridge.eval("""(function () {
		var url = location.origin + location.pathname + '%s';
		var ask = function () { window.prompt('Kopioi linkki:', url); };
		if (navigator.clipboard) navigator.clipboard.writeText(url).catch(ask); else ask();
	})()""" % (PREFIX + encode(message)), true)
