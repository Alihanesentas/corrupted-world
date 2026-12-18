class_name ShellManual
extends RefCounted
## Built-in `man` pages and the `help` list (12.1). A TerminalScenario can add or replace pages.

const HELP := """Commands:
  ls [-l] [path]       list files            cd <path>         change folder
  cat <file>           print a file          pwd               where am I
  chmod +x <file>      make it executable    ./<file>          run a script
  ps aux               list processes        top               busiest processes
  kill -9 <pid>        stop a process        ping <host>       is it reachable?
  traceroute <host>    path to a host        route / ip route  routing table
  grep <text> <file>   find lines            sha256sum <file>  file fingerprint
  rm <file>, rm -r     delete files          hint              a nudge
  du -h <folder>       what takes the space  df -h             how full the disk is
  sqlite3 <db> "<SQL>" read a database       sqlite3 <db> .tables
  commit               finish the repair     circuit           circuit panel (if any)
  clear, exit, man <command>
Tab completes, Up/Down walk the history, `a | grep b` filters a command's output."""

const PAGES := {
	"circuit": "circuit - open this node's circuit panel\n  Left/Right pick a gate slot, Up/Down change its gate, Enter tests\n  every row of the truth table, H shows a hint, Esc goes back.\n  AND: 1 only if both are 1   OR: 1 if any is 1   NOT: flips its one input\n  NAND, NOR, XNOR: the opposite of AND, OR, XOR   XOR: 1 if they differ",
	"ls": "ls - list folder contents\n  ls        names\n  ls -l     long form: permissions, owner, size, name\n  ls -a     include hidden files\n  -rwxr-xr-x: owner can read, write, execute; others read and execute.",
	"cd": "cd - change the working folder\n  cd /path   absolute     cd name   relative\n  cd ..      one up       cd ~      home      cd -   back to the previous one",
	"cat": "cat - print files\n  cat notes.txt",
	"chmod": "chmod - change file permissions\n  chmod +x file     everyone may execute\n  chmod u+x file    only the owner\n  chmod 755 file    rwx r-x r-x (r=4 w=2 x=1 per digit)",
	"ps": "ps - report processes\n  ps         this terminal only\n  ps aux     every process: USER PID %CPU %MEM COMMAND\n  ps -ef     the same, System V style",
	"top": "top - processes sorted by CPU use (one snapshot here)",
	"kill": "kill - send a signal to a process\n  kill <pid>            SIGTERM (15): please stop\n  kill -9 <pid>         SIGKILL: stop now, cannot be ignored\n  kill -KILL <pid>, kill -s KILL <pid>   the same as -9\n  pkill <name>, killall <name>           by name instead of PID",
	"ping": "ping - send ICMP echo requests\n  ping host        4 packets here\n  ping -c 2 host   2 packets\n  'Network is unreachable': no route at all; 'Destination Host Unreachable': the route leads nowhere.",
	"traceroute": "traceroute - show every hop on the way to a host\n  The first '* * *' line is where the path breaks.",
	"route": "route - show or change the routing table\n  route -n\n  route add -net 10.0.3.0/24 gw 10.0.0.9\n  route add default gw 10.0.0.1\n  route del -net 10.0.3.0/24\n  One route per net: del the old one before add.\n  The same with ip: ip route add 10.0.3.0/24 via 10.0.0.9",
	"ip": "ip route - show or change the routing table\n  ip route\n  ip route add 10.0.3.0/24 via 10.0.0.9\n  ip route del 10.0.3.0/24\n  ip route replace 10.0.3.0/24 via 10.0.0.1   (swap the gateway)",
	"grep": "grep - print lines that match\n  grep text file      grep -i (any case)  -v (lines that do NOT match)  -n (line numbers)\n  grep -E 'a|b' file  extended regular expressions\n  ps aux | grep name  filter another command's output",
	"sha256sum": "sha256sum - SHA-256 fingerprint of a file\n  Change one byte and the whole fingerprint changes.",
	"rm": "rm - remove files\n  rm file\n  rm -r folder   the folder and everything in it",
	"du": "du - disk usage, folder by folder\n  du folder      every subfolder's total in KiB, the folder last\n  du -h folder   human sizes (K, M, G)\n  du -sh folder  only the total\n  du -ah folder  files too",
	"df": "df - free disk space\n  df -h   size, used, available and Use% of each disk",
	"sqlite3": "sqlite3 - read a database\n  sqlite3 db \".tables\"          its tables\n  sqlite3 db \".schema files\"    a table's columns\n  sqlite3 db \"SELECT * FROM files\"\n  ... WHERE owner = 'leakd'   only matching rows (=, !=, <, >, LIKE '%x%')\n  ... ORDER BY size DESC LIMIT 3",
	"commit": "commit - finish the repair\n  Checks the system: if everything is fixed the region is repaired, otherwise it says what is left.",
	"hint": "hint - one nudge at a time, each more exact than the last",
}
