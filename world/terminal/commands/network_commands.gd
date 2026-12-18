extends TerminalCommands
## Network (12.7): ping, traceroute and the route table (route / route add / ip route).

const COUNT := 4


func handles() -> PackedStringArray:
	return ["ping", "traceroute", "tracepath", "route", "ip"]


func run(name: String, args: PackedStringArray) -> String:
	match name:
		"ping": return _ping(args)
		"traceroute", "tracepath": return _trace(name, args)
		"route": return _route(args)
		"ip": return _ip(args)
	return ""


func _ping(args: PackedStringArray) -> String:
	var count := COUNT
	var host := ""
	var i := 0
	while i < args.size():
		if args[i] == "-c" and i + 1 < args.size():
			count = clampi(int(args[i + 1]), 1, 10)
			i += 1
		elif not args[i].begins_with("-"):
			host = args[i]
		i += 1
	if host == "":
		return "ping: usage error: Destination address required"
	var ip := sys.ip_of(host)
	if ip == "":
		return "ping: %s: Name or service not known" % host
	var route := sys.route_for(ip)
	if route.is_empty():
		return "ping: connect: Network is unreachable"
	var lines: PackedStringArray = ["PING %s (%s) 56(84) bytes of data." % [host, ip]]
	var ok := sys.reachable(ip)
	for n in count:
		if ok:
			lines.append("64 bytes from %s: icmp_seq=%d ttl=62 time=%.1f ms" % [ip, n + 1, 0.8 + n * 0.1])
		else:
			lines.append("From %s icmp_seq=%d Destination Host Unreachable" % [route.via, n + 1])
	lines.append("")
	lines.append("--- %s ping statistics ---" % host)
	if ok:
		lines.append("%d packets transmitted, %d received, 0%% packet loss" % [count, count])
	else:
		lines.append("%d packets transmitted, 0 received, +%d errors, 100%% packet loss" % [count, count])
	return "\n".join(lines)


## Hops print while each one is reachable; the first one that is not shows the break as * * *.
func _trace(name: String, args: PackedStringArray) -> String:
	var host := ""
	for a in args:
		if not a.begins_with("-"):
			host = a
	if host == "":
		return "Usage: %s host" % name
	var ip := sys.ip_of(host)
	if ip == "":
		return "%s: unknown host" % host
	if sys.route_for(ip).is_empty():
		return "connect: Network is unreachable"
	var lines: PackedStringArray = ["traceroute to %s (%s), 30 hops max, 60 byte packets" % [host, ip]]
	var path: Array = sys.scenario.hops.get(ip, ["%s %s" % [ip, host]]).duplicate()
	# The first hop is whichever gateway the routing table picks now, so a fixed route shows.
	var gw := String(sys.route_for(ip).via)
	if path.size() > 1 and gw.is_valid_ip_address():
		path[0] = "%s %s" % [gw, _host_name(gw)]
	var n := 0
	for hop: String in path:
		n += 1
		var words := hop.split(" ", false)
		if not sys.reachable(words[0]):
			for k in 3:
				lines.append("%2d  * * *" % (n + k))
			break
		var hop_name := words[1] if words.size() > 1 else words[0]
		lines.append("%2d  %s (%s)  %.3f ms" % [n, hop_name, words[0], 0.4 + n * 0.3])
	return "\n".join(lines)


func _host_name(ip: String) -> String:
	for host: String in sys.scenario.hosts:
		if sys.scenario.hosts[host] == ip:
			return host
	return ip


func _table() -> String:
	var lines: PackedStringArray = ["Destination     Gateway         Genmask         Iface"]
	for r: Dictionary in sys.routes:
		var net := String(r.net)
		var dest := "0.0.0.0" if net == "default" else net.get_slice("/", 0)
		var bits := 0 if net == "default" else int(net.get_slice("/", 1))
		lines.append("%-15s %-15s %-15s eth0" % [dest, r.via, _mask_text(bits)])
	return "\n".join(lines)


static func _mask_text(bits: int) -> String:
	var mask := 0 if bits == 0 else (0xFFFFFFFF << (32 - bits)) & 0xFFFFFFFF
	return "%d.%d.%d.%d" % [(mask >> 24) & 255, (mask >> 16) & 255, (mask >> 8) & 255, mask & 255]


static func _mask_bits(mask: String) -> int:
	var bits := 0
	for part in mask.split("."):
		var v := int(part)
		while v & 128:
			bits += 1
			v = (v << 1) & 255
	return bits


## route [-n] | route add [-net] <net>[/bits] [netmask <mask>] gw <ip> | route add default gw <ip>
## | route del ...
func _route(args: PackedStringArray) -> String:
	var words: PackedStringArray = []
	for a in args:
		if a not in ["-n", "-net", "-host"]:
			words.append(a)
	if words.is_empty():
		return _table()
	var verb := words[0]
	if verb != "add" and verb != "del":
		return "route: invalid option -- '%s'" % verb
	var net := words[1] if words.size() > 1 else ""
	var via := ""
	for i in words.size():
		if words[i] == "gw" and i + 1 < words.size():
			via = words[i + 1]
		elif words[i] == "netmask" and i + 1 < words.size():
			net = "%s/%d" % [net, _mask_bits(words[i + 1])]
	return _change(verb, net, via, "SIOCADDRT")


## ip route [show] | ip route add <net>/<bits> via <ip> | ip route add default via <ip> | del
## | replace (add, or swap the gateway of a route that exists) | change (only one that exists)
func _ip(args: PackedStringArray) -> String:
	if args.is_empty() or args[0] not in ["route", "r", "ro"]:
		return "Usage: ip route { show | add | del } ..."
	if args.size() == 1 or args[1] in ["show", "list", "ls"]:
		var lines: PackedStringArray = []
		for r: Dictionary in sys.routes:
			lines.append("%s via %s dev eth0" % [r.net, r.via])
		return "\n".join(lines)
	var verb := args[1]
	var net := args[2] if args.size() > 2 else ""
	var via := ""
	for i in args.size():
		if args[i] == "via" and i + 1 < args.size():
			via = args[i + 1]
	if verb not in ["add", "del", "replace", "change"]:
		return "Command \"%s\" is unknown, try \"ip route help\"." % verb
	return _change(verb, net, via, "RTNETLINK")


func _change(verb: String, net: String, via: String, style: String) -> String:
	if net != "default" and not net.get_slice("/", 0).is_valid_ip_address():
		return "%s: bad address: %s" % ["route" if style == "SIOCADDRT" else "Error", net]
	if net != "default" and "/" not in net:
		net += "/32"
	if verb == "del":
		for r: Dictionary in sys.routes:
			if r.net == net:
				sys.routes.erase(r)
				return ""
		if style == "SIOCADDRT":
			return "SIOCDELRT: No such process"
		return "RTNETLINK answers: No such process"
	if not via.is_valid_ip_address():
		if style == "SIOCADDRT":
			return "route: gateway required"
		return "Error: an inet address is expected rather than \"%s\"." % via
	for r: Dictionary in sys.routes:
		if r.net == net:
			if verb == "add":
				return "SIOCADDRT: File exists" if style == "SIOCADDRT" else "RTNETLINK answers: File exists"
			r.via = via
			return ""
	if verb == "change":
		return "RTNETLINK answers: No such file or directory"
	sys.routes.append({"net": net, "via": via})
	return ""
