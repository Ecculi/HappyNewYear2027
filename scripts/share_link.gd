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


## Keeps the address bar shareable. An empty message clears it.
static func write_to_page(message: String) -> void:
	if OS.has_feature("web"):
		var fragment := "" if message.is_empty() else PREFIX + encode(message)
		JavaScriptBridge.eval("history.replaceState(null, '', location.pathname + location.search + '%s')" % fragment, true)


static func copy(message: String) -> void:
	if not OS.has_feature("web"):
		DisplayServer.clipboard_set(PREFIX + encode(message))
		return
	JavaScriptBridge.eval("""(function () {
		var url = location.origin + location.pathname + '%s';
		var ask = function () { window.prompt('Kopioi linkki:', url); };
		if (navigator.clipboard) navigator.clipboard.writeText(url).catch(ask); else ask();
	})()""" % (PREFIX + encode(message)), true)
