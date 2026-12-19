class_name ShellParser
extends RefCounted
## The bash-like parts of reading a line (12.1, "a real Linux shell", x 19 Dec 2026): command
## lists (`;`, `&&`, `||`), output redirection (`>`, `>>`) and word expansion (quotes, `~`,
## `$VAR` / `${VAR}`, `*` and `?` globs). Static and side-effect free; Shell runs the result.
## Single quotes keep everything literal, double quotes still expand variables, and only an
## unquoted word gets `~` and globs, as in bash.


## Splits on `;`, `&&` and `||` outside quotes: [{"op": "" | ";" | "&&" | "||", "text": ...}].
## The op is the one in front of the text, so the first step has "".
static func split_list(line: String) -> Array[Dictionary]:
	var steps: Array[Dictionary] = []
	var text := ""
	var op := ""
	var quote := ""
	var i := 0
	while i < line.length():
		var c := line[i]
		var two := line.substr(i, 2)
		if quote != "":
			if c == quote:
				quote = ""
			text += c
		elif c == "\"" or c == "'":
			quote = c
			text += c
		elif two == "&&" or two == "||" or c == ";":
			steps.append({"op": op, "text": text.strip_edges()})
			op = two if c != ";" else ";"
			text = ""
			i += 1 if c == ";" else 2
			continue
		else:
			text += c
		i += 1
	steps.append({"op": op, "text": text.strip_edges()})
	return steps


## The pipeline text without its redirection, and where the output goes:
## {"text": ..., "target": "" (none) or the file word, "append": bool}.
static func split_redirect(text: String) -> Dictionary:
	var quote := ""
	for i in text.length():
		var c := text[i]
		if quote != "":
			if c == quote:
				quote = ""
		elif c == "\"" or c == "'":
			quote = c
		elif c == ">":
			var append := text.substr(i, 2) == ">>"
			var target := text.substr(i + (2 if append else 1)).strip_edges()
			var words := expand(target, null, {})
			return {"text": text.substr(0, i).strip_edges(), "append": append,
				"target": words[0] if not words.is_empty() else ""}
	return {"text": text, "target": "", "append": false}


## Words of `text` after quotes, variables (from `env`), `~` and globs (against `sys`; none
## when sys is null). A glob that matches nothing stays as typed.
static func expand(text: String, sys: VirtualSystem, env: Dictionary) -> PackedStringArray:
	var out: PackedStringArray = []
	var word := ""
	var quote := ""
	var quoted := false
	var started := false
	var i := 0
	while i <= text.length():
		var c := text[i] if i < text.length() else " "
		if quote == "'":
			if c == "'":
				quote = ""
			else:
				word += c
		elif c == "$" and i + 1 < text.length():
			var read := _variable(text, i + 1)
			word += "$" if read.name == "$" else str(env.get(read.name, ""))
			started = true
			i = read.end
			continue
		elif quote == "\"":
			if c == "\"":
				quote = ""
			else:
				word += c
		elif c == "\"" or c == "'":
			quote = c
			quoted = true
			started = true
		elif c == " " or c == "\t":
			if started or word != "":
				out.append_array(_finish(word, quoted, sys))
			word = ""
			quoted = false
			started = false
		else:
			word += c
		i += 1
	return out


## "$NAME" / "${NAME}" starting at `from` (just after the $): {"name", "end"}.
static func _variable(text: String, from: int) -> Dictionary:
	if text[from] == "?":
		return {"name": "?", "end": from + 1}
	if text[from] == "{":
		var close := text.find("}", from)
		if close > 0:
			return {"name": text.substr(from + 1, close - from - 1), "end": close + 1}
	var end := from
	while end < text.length() and (text[end] == "_" or text[end].is_valid_identifier() \
			or text[end].is_valid_int()):
		end += 1
	if end == from:
		return {"name": "$", "end": from}  # a lone "$" prints as itself
	return {"name": text.substr(from, end - from), "end": end}


## `~` and globs for an unquoted word.
static func _finish(word: String, quoted: bool, sys: VirtualSystem) -> PackedStringArray:
	if quoted or sys == null:
		return PackedStringArray([word])
	if word == "~" or word.begins_with("~/"):
		word = sys.scenario.home + word.substr(1)
	if not ("*" in word or "?" in word):
		return PackedStringArray([word])
	var slash := word.rfind("/")
	var dir_part := word.substr(0, slash + 1)
	var pattern := word.substr(slash + 1)
	var dir := sys.resolve(dir_part) if dir_part != "" else sys.cwd
	var found: PackedStringArray = []
	for name in sys.list_dir(dir):
		var bare := name.trim_suffix("/")
		if bare.begins_with(".") and not pattern.begins_with("."):
			continue
		if bare.match(pattern):
			found.append(dir_part + bare)
	found.sort()
	return found if not found.is_empty() else PackedStringArray([word])
