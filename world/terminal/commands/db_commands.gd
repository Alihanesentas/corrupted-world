extends TerminalCommands
## A small sqlite3 (12.1): the query goes in quotes after the database file, as with the real
## tool run from a script. Enough SQL to read a table: SELECT columns FROM table, one WHERE
## condition (=, !=, <, >, LIKE with %), ORDER BY a column (DESC) and LIMIT. Rows print in
## sqlite3's list mode, fields joined by "|". Dot commands .tables and .schema list what is
## there. Tables come from the scenario's `databases`; nothing here writes.


func handles() -> PackedStringArray:
	return ["sqlite3"]


func run(_name: String, args: PackedStringArray) -> String:
	if args.is_empty():
		return "Usage: sqlite3 FILE \"SQL\""
	var path := sys.resolve(args[0])
	if not sys.is_file(path):
		return "Error: unable to open database \"%s\": unable to open database file" % args[0]
	if not sys.scenario.databases.has(path):
		return "Error: file is not a database"
	if args.size() < 2:
		return "sqlite3: give the query in quotes, e.g. sqlite3 %s \".tables\"" % args[0]
	var tables: Dictionary = sys.scenario.databases[path]
	var sql := " ".join(args.slice(1)).strip_edges().trim_suffix(";").strip_edges()
	if sql.begins_with(".tables"):
		var names: PackedStringArray = []
		for t in tables:
			names.append(str(t))
		names.sort()
		return "  ".join(names)
	if sql.begins_with(".schema"):
		return _schema(tables, sql.trim_prefix(".schema").strip_edges())
	return _select(tables, sql)


func _schema(tables: Dictionary, only: String) -> String:
	var out: PackedStringArray = []
	for t in tables:
		if only == "" or only == str(t):
			var cols: Array = tables[t].columns
			out.append("CREATE TABLE %s(%s);" % [t, ", ".join(PackedStringArray(cols))])
	return "\n".join(out)


## SELECT a, b FROM t [WHERE col op value] [ORDER BY col [DESC]] [LIMIT n]
func _select(tables: Dictionary, sql: String) -> String:
	var re := RegEx.create_from_string("(?i)^select\\s+(.+?)\\s+from\\s+(\\w+)"
		+ "(?:\\s+where\\s+(\\w+)\\s*(=|!=|<>|<|>|like)\\s*('[^']*'|\"[^\"]*\"|[\\w.%-]+))?"
		+ "(?:\\s+order\\s+by\\s+(\\w+)(?:\\s+(asc|desc))?)?(?:\\s+limit\\s+(\\d+))?$")
	var m := re.search(sql)
	if m == null:
		var word := sql.get_slice(" ", 0)
		return "Parse error: near \"%s\": syntax error" % word
	var table := m.get_string(2)
	if not tables.has(table):
		return "Parse error: no such table: %s" % table
	var columns: Array = tables[table].columns
	var rows: Array = tables[table].rows.duplicate()
	var picked: Array[int] = []
	for col in m.get_string(1).split(","):
		var c := col.strip_edges()
		if c == "*":
			for i in columns.size():
				picked.append(i)
		elif c in columns:
			picked.append(columns.find(c))
		else:
			return "Parse error: no such column: %s" % c
	if m.get_string(3) != "":
		var at := columns.find(m.get_string(3))
		if at < 0:
			return "Parse error: no such column: %s" % m.get_string(3)
		var value := m.get_string(5).trim_prefix("'").trim_suffix("'")
		value = value.trim_prefix("\"").trim_suffix("\"")
		rows = rows.filter(func(r: Array) -> bool:
			return _match(str(r[at]), m.get_string(4).to_lower(), value))
	if m.get_string(6) != "":
		var by := columns.find(m.get_string(6))
		if by < 0:
			return "Parse error: no such column: %s" % m.get_string(6)
		rows.sort_custom(func(a: Array, b: Array) -> bool: return _less(a[by], b[by]))
		if m.get_string(7).to_lower() == "desc":
			rows.reverse()
	if m.get_string(8) != "":
		rows = rows.slice(0, int(m.get_string(8)))
	var out: PackedStringArray = []
	for r: Array in rows:
		var fields: PackedStringArray = []
		for i in picked:
			fields.append(str(r[i]))
		out.append("|".join(fields))
	return "\n".join(out)


func _match(field: String, op: String, value: String) -> bool:
	match op:
		"=": return field == value
		"!=", "<>": return field != value
		"<": return _less(field, value)
		">": return _less(value, field)
		"like":
			var pattern := "^" + value.to_lower().replace(".", "\\.").replace("%", ".*") + "$"
			return RegEx.create_from_string(pattern).search(field.to_lower()) != null
	return false


## Numbers compare as numbers, anything else as text.
func _less(a: Variant, b: Variant) -> bool:
	var sa := str(a)
	var sb := str(b)
	if sa.is_valid_float() and sb.is_valid_float():
		return sa.to_float() < sb.to_float()
	return sa < sb
