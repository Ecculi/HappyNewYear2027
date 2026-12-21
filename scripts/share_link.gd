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


## Takes a shared message out of the address bar. A typed message is never put there:
## reloading the page or returning to it must ask for a text again.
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
