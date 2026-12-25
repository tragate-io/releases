# TraGate installer for RouterOS 7.20+ on x86_64. The same on the Iran and the abroad router;
# which side a router is gets chosen later in the panel. In the router terminal:
#   /tool fetch url="https://raw.githubusercontent.com/tragate-io/releases/main/tragate/install.rsc"; /import install.rsc
# It downloads the image, finds a free /30 and a free panel port, makes a random panel password,
# starts the container and prints the panel address and password at the end.
# Everything it makes carries comment tragate* (uninstall.rsc removes exactly that).

:local base "https://raw.githubusercontent.com/tragate-io/releases/main/tragate"
:local img "tragate.tar"

:put "tragate: checking the router"
:if ([/system resource get architecture-name] != "x86_64") do={:error "tragate needs an x86_64 router (CHR or x86)."}
:if ([:len [/system package find where name="container"]] = 0) do={:error "Install the container package first (System > Packages), then run this again."}
:if ([/system device-mode get container] != true) do={
  :put "Container mode is off. Run:  /system/device-mode/update container=yes"
  :put "then press the router's button or power-cycle it, and run this installer again."
  :error "container mode off"}
:if ([:len [/container find where name="tragate"]] > 0) do={:error "tragate is already installed. To reinstall, run uninstall.rsc first."}

# the names this installer uses must be free: a leftover interface of that name, or a rule, route or address of the
# router's own that points at it (e.g. a mangle rule in-interface=br-tragate from an older setup), would catch the
# container's traffic and the panel would never answer. Rules are matched by interface name, so they hit the new one too.
# Route gateways are compared as text: a blackhole route with an empty gateway matches gateway=<any name> in find.
:local clash ""
:foreach n in={"br-tragate";"veth-tragate"} do={
  :if ([:len [/interface find where name=$n]] > 0) do={:set clash ($clash . "\n  interface " . $n)}
  :if ([:len [/interface bridge port find where interface=$n]] > 0) do={:set clash ($clash . "\n  /interface bridge port with interface=" . $n)}
  :if ([:len [/ip address find where interface=$n]] > 0) do={:set clash ($clash . "\n  /ip address on " . $n)}
  :if ([:len [/ip route find where [:tostr $gateway]=$n]] > 0) do={:set clash ($clash . "\n  /ip route with gateway=" . $n)}
  :if ([:len [/ip firewall mangle find where in-interface=$n or out-interface=$n]] > 0) do={:set clash ($clash . "\n  /ip firewall mangle rule with in/out-interface=" . $n)}
  :if ([:len [/ip firewall filter find where in-interface=$n or out-interface=$n]] > 0) do={:set clash ($clash . "\n  /ip firewall filter rule with in/out-interface=" . $n)}
  :if ([:len [/ip firewall nat find where in-interface=$n or out-interface=$n]] > 0) do={:set clash ($clash . "\n  /ip firewall nat rule with in/out-interface=" . $n)}}
:if ($clash != "") do={
  :put ("These already use the names br-tragate / veth-tragate on this router:" . $clash)
  :put "Remove them, or point them at another interface, then run this again. If they are left from an older TraGate, run uninstall.rsc first."
  :error "names in use"}

# a free /30 for router <-> container: 172.30.90.0/30, else the next free 172.30.x.0/30
:local net ""
:for i from=90 to=130 do={
  :if ($net = "") do={
    :local c ("172.30." . $i)
    :if ([:len [/ip address find where address~("^172\\.30\\." . $i . "\\.")]] = 0) do={:set net $c}}}
:if ($net = "") do={:error "No free 172.30.90-130.0/30 range on this router."}

# a free port for the panel on the router: 9090, else the next one not used by a dst-nat or a service
:local port 0
:for p from=9090 to=9190 do={
  :if ($port = 0) do={
    :if ([:len [/ip firewall nat find where chain=dstnat dst-port=[:tostr $p]]] = 0 && [:len [/ip service find where port=$p]] = 0) do={:set port $p}}}
:if ($port = 0) do={:error "No free panel port in 9090-9190."}

:local pass [:rndstr length=12 from="abcdefghjkmnpqrstuvwxyzABCDEFGHJKLMNPQRSTUVWXYZ23456789"]
:local key [:rndstr length=24 from="abcdefghjkmnpqrstuvwxyz23456789"]

# the image file is tragate.tar; one uploaded under the old name bp-hub.tar is taken as well
:if ([:len [/file find where name=$img]] = 0 && [:len [/file find where name="bp-hub.tar"]] > 0) do={:set img "bp-hub.tar"}
# an image already uploaded to the router (Files: tragate.tar) is used as is: no download, works without GitHub access
:if ([:len [/file find where name=$img]] = 0) do={
  :put ("tragate: downloading the image (about 90 MB) from " . $base)
  :do {/tool fetch url=($base . "/" . $img) dst-path=$img} on-error={:error ("Download failed. Check that this router can open " . $base . " (DNS, internet, filtering), or upload tragate.tar to Files and run this again.")}
} else={:put ("tragate: using the " . $img . " already on the router")}
:if ([/file get [find where name=$img] size] < 1000000) do={:error "The downloaded image is too small; the download did not complete."}

:put ("tragate: network " . $net . ".0/30, panel port " . $port)
/interface bridge add name=br-tragate comment=tragate
/interface veth add name=veth-tragate address=($net . ".2/30") gateway=($net . ".1") comment=tragate
/interface bridge port add bridge=br-tragate interface=veth-tragate comment=tragate
# check again now that the names exist: on some RouterOS versions an older rule or address that named these
# interfaces attaches itself to the new ones. Then undo what was just made and stop.
:local clash2 ""
:foreach n in={"br-tragate";"veth-tragate"} do={
  :if ([:len [/ip address find where interface=$n and !(comment~"^tragate")]] > 0) do={:set clash2 ($clash2 . "\n  /ip address on " . $n)}
  :if ([:len [/ip route find where [:tostr $gateway]=$n and !(comment~"^tragate")]] > 0) do={:set clash2 ($clash2 . "\n  /ip route with gateway=" . $n)}
  :if ([:len [/ip firewall mangle find where (in-interface=$n or out-interface=$n) and !(comment~"^tragate")]] > 0) do={:set clash2 ($clash2 . "\n  /ip firewall mangle rule with in/out-interface=" . $n)}
  :if ([:len [/ip firewall filter find where (in-interface=$n or out-interface=$n) and !(comment~"^tragate")]] > 0) do={:set clash2 ($clash2 . "\n  /ip firewall filter rule with in/out-interface=" . $n)}
  :if ([:len [/ip firewall nat find where (in-interface=$n or out-interface=$n) and !(comment~"^tragate")]] > 0) do={:set clash2 ($clash2 . "\n  /ip firewall nat rule with in/out-interface=" . $n)}}
:if ($clash2 != "") do={
  :do {/interface bridge port remove [find where comment="tragate"]} on-error={}
  :do {/interface veth remove [find where comment="tragate"]} on-error={}
  :do {/interface bridge remove [find where comment="tragate"]} on-error={}
  :put ("Older settings on this router still point at br-tragate / veth-tragate:" . $clash2)
  :put "They would catch the container's traffic (the panel would never answer). Remove them, or point them at another interface, then run this again. Nothing was installed."
  :error "names in use"}
/ip address add address=($net . ".1/30") interface=br-tragate comment=tragate
/ip firewall nat add chain=srcnat src-address=($net . ".2") action=masquerade comment=tragate
/ip firewall nat add chain=dstnat dst-address-type=local protocol=tcp dst-port=[:tostr $port] action=dst-nat to-addresses=($net . ".2") to-ports=8443 comment=tragate-web
# the panel runs router commands itself through this user: only from the container's address
/user group add name=tragate-api policy=read,write,api,rest-api,test comment=tragate
/user add name=tragate-api group=tragate-api password=$key address=($net . ".2/32") comment=tragate
# the router's REST API (www service) must answer the container. An empty list means "from anywhere": leave it so,
# narrowing it would lock out every other REST client. The list is "available-from" on 7.21+ and "address" before.
:local www [/ip service find where name="www" and !dynamic]
:local wport [/ip service get $www port]
# the property name is only known at run time (:parse), so the script still loads on the older version
:local prop "available-from"; :local was ""
:do {:set was [[:parse ":return [/ip service get [find where name=\"www\" and !dynamic] available-from]"]]} on-error={
  :set prop "address"; :set was [/ip service get $www address]}
:if ([:len $was] > 0 && [:typeof [:find $was ($net . ".2/32")]] = "nil") do={
  # an array (several entries) or a single value: join with commas either way
  :local from ""
  :foreach a in=$was do={:set from ($from . $a . ",")}
  :set from ($from . $net . ".2/32")
  [[:parse ("/ip service set [find where name=\"www\" and !dynamic] " . $prop . "=\"" . $from . "\"")]]}
# remember whether www was off, so uninstall.rsc turns it off again (written once the container made tragate/cfg)
:local wwwoff [/ip service get $www disabled]
/ip service set $www disabled=no
:if ([:len [/ip firewall filter find]] > 0) do={
  /ip firewall filter add chain=input src-address=($net . ".2") protocol=tcp dst-port=$wport action=accept comment=tragate-api place-before=([/ip firewall filter find]->0)
} else={
  /ip firewall filter add chain=input src-address=($net . ".2") protocol=tcp dst-port=$wport action=accept comment=tragate-api}
:if ($wport != 80) do={/container envs add list=tragate key=ROS_PORT value=[:tostr $wport]}
/container envs add list=tragate key=PANEL_PASS value=$pass
/container envs add list=tragate key=ROS_PASS value=$key
# mounts: "list=" + container "mountlists=" on 7.21+, "name=" + "mounts=" before; run-time :parse so either version loads this file
:local cm "mountlists"
:do {[[:parse "/container mounts add list=tragate src=/tragate/cfg dst=/etc/backpack comment=tragate"]]} on-error={
  :set cm "mounts"; [[:parse "/container mounts add name=tragate src=/tragate/cfg dst=/etc/backpack comment=tragate"]]}
# DNS for the container, always set: RouterOS refuses to start a container without its own dns= while the router has
# no DNS servers, and the panel's exit routing turns the router to DoH only (servers="") - without this the container
# would not come up again after a reboot or a restart, and the users would stay on the kill-switch blackhole
:local dns ""
:do {:set dns [:tostr ([/ip dns get servers]->0)]} on-error={}
:if ($dns = "") do={:do {:set dns [:tostr ([/ip dns get dynamic-servers]->0)]} on-error={}}
:if ($dns = "") do={:set dns "1.1.1.1"}
:local dnsarg (" dns=" . $dns)
# entrypoint given explicitly: some RouterOS versions (7.20) do not take it from the image
[[:parse ("/container add file=" . $img . " name=tragate interface=veth-tragate root-dir=/tragate/root " . $cm . "=tragate envlists=tragate start-on-boot=yes logging=yes comment=tragate entrypoint=\"/bin/sh /entry.sh\"" . $dnsarg)]]

:put "tragate: unpacking the image and starting (up to 5 minutes)"
:local started false
:for i from=1 to=60 do={
  :if (!$started) do={
    :delay 5s
    # restart after a crash or an out-of-memory kill; set while still stopped (on a running container it restarts it),
    # skipped on RouterOS without restart-policy
    :do {:do {/container set [find where name="tragate"] restart-policy=on-failure} on-error={}
      /container start [find where name="tragate"]; :set started true} on-error={}}}
:do {/file remove [find where name=$img]} on-error={}

# the router's public address: the one on the interface of the default route
:local pub "<router public IP>"
:do {
  :local gw [:tostr [/ip route get ([/ip route find where dst-address=0.0.0.0/0 active routing-table=main]->0) immediate-gw]]
  :local ifc $gw; :local k [:find $gw "%"]
  :if ([:typeof $k] != "nil") do={:set ifc [:pick $gw ($k + 1) [:len $gw]]}
  # the WAN interface can carry several addresses (e.g. a leftover 192.168.88.1/24 next to the public /32): take the first public one
  :foreach i in=[/ip address find where interface=$ifc and !invalid] do={
    :local a [/ip address get $i address]; :local ip [:pick $a 0 [:find $a "/"]]
    :if ($pub = "<router public IP>" && !($ip ~ "^(10[.]|127[.]|192[.]168[.]|169[.]254[.]|172[.](1[6-9]|2[0-9]|3[01])[.]|100[.](6[4-9]|[7-9][0-9]|1[01][0-9]|12[0-7])[.])")) do={:set pub $ip}}
} on-error={}

:put ""
:if ($started) do={:put "TraGate is installed and running."} else={:put "TraGate is installed, but it did not start yet. Check /container print, then: /container start tragate"}
# the secret path the page answers under (hub.sh wrote it on first start; wait for it)
:local tp ""
:for i from=1 to=12 do={
  :if ($tp = "") do={
    :delay 5s
    :do {:set tp [/file get ("tragate/cfg/web.path") contents]} on-error={}
    :set tp [:pick [:tostr $tp] 0 [:find ([:tostr $tp] . "\n") "\n"]]}}
:if ($wwwoff) do={:do {/file add name="tragate/cfg/www.off" contents="www was disabled before TraGate"} on-error={}}
:put ("  Panel:    https://" . $pub . ":" . $port . "/" . $tp)
:put ("  Secret:   the path after the port is the panel's secret — keep it; a new one: remove /tragate/cfg/web.path and restart the container")
:if ([:len [/container envs find where list="tragate" and key="PANEL_URL"]] = 0) do={/container envs add list="tragate" key="PANEL_URL" value=("https://" . $pub . ":" . $port . "/" . $tp)} else={/container envs set [find where list="tragate" and key="PANEL_URL"] value=("https://" . $pub . ":" . $port . "/" . $tp)}
:put  "  User:     admin"
:put ("  Password: " . $pass)
:put  "Keep the password. It is also in /container envs (key PANEL_PASS); change it there and restart the container."
:put  "The panel is HTTPS with its own certificate: the browser warns the first time (Advanced -> Proceed)."
:put  "Next: open the panel. On the Iran router make the tunnel first; on the abroad router paste its connection code."
