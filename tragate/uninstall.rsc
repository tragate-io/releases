# Removes TraGate and puts the router back as it was before it: the container and its network, and everything the
# panel made (tunnels, exits, the users' routing, WARP, emergency mode, VPN), all tagged with a tragate* comment or name.
# What the panel changed on the router's own objects (DNS, the PPP profiles' DNS server, mangle rules an exit took over)
# was saved in tragate/cfg/restore.rsc when it changed them; that file is run first.
#   /tool fetch url="https://raw.githubusercontent.com/tragate-io/releases/main/tragate/uninstall.rsc"; /import uninstall.rsc
:put "tragate: removing"

# the container's address (for the www service list), and whether the users were routed through an exit
:local cip ""
:do {:local a [:tostr [/interface veth get [find where comment="tragate"] address]]; :set cip ([:pick $a 0 [:find $a "/"]] . "/32")} on-error={}
:local routed ([:len [/routing table find where comment~"^tragate"]] > 0)

:do {/container stop [find where name="tragate"]} on-error={}
# stopping and removing can take a while (big root dir); wait for each, or the veth below is still in use
:for i from=1 to=24 do={:if ([:len [/container find where name="tragate" and !stopped]] > 0) do={:delay 5s}}
:do {/container remove [find where name="tragate"]} on-error={}
:for i from=1 to=24 do={:if ([:len [/container find where name="tragate"]] > 0) do={:delay 5s}}
:if ([:len [/container find where name="tragate"]] > 0) do={:error "tragate container is still being removed; run this again in a minute."}

# 1. the router's own settings back (mangle rules first: once their comment is theirs again, step 2 leaves them alone)
:local restored false
:if ([:len [/file find where name="tragate/cfg/restore.rsc"]] > 0) do={
  :do {/import file-name="tragate/cfg/restore.rsc" verbose=no; :set restored true} on-error={:put "tragate: restore.rsc stopped with an error; check DNS and PPP profiles by hand"}}
# older panels saved nothing: if the users' DNS went out through the exit, give the resolver an upstream again
:if (!$restored && $routed && [:len [/ip dns get servers]] = 0 && [/ip dns get use-doh-server] != "") do={
  /ip dns set use-doh-server="" servers=1.1.1.1,8.8.8.8
  :put "tragate: DNS was DoH through the exit; it is now 1.1.1.1, 8.8.8.8 (set your own servers if you had others)"}

# 2. everything tagged tragate* (watchers first, so they do not switch rules back while this runs)
:do {/tool netwatch remove [find where comment~"^tragate"]} on-error={}
:do {/system scheduler remove [find where comment~"^tragate" or name~"^tragate"]} on-error={}
:do {/ip firewall mangle remove [find where comment~"^tragate"]} on-error={}
:do {/ip firewall filter remove [find where comment~"^tragate"]} on-error={}
:do {/ip firewall nat remove [find where comment~"^tragate"]} on-error={}
:do {/ip firewall address-list remove [find where comment~"^tragate"]} on-error={}
:do {/ip route remove [find where comment~"^tragate"]} on-error={}
:do {/routing table remove [find where comment~"^tragate"]} on-error={}
:do {/interface wireguard peers remove [find where comment~"^tragate"]} on-error={}
:do {/interface ovpn-server server remove [find where name~"^tragate-vpn"]} on-error={}
:do {:if ([/interface l2tp-server server get default-profile] = "tragate-vpn") do={/interface l2tp-server server set enabled=no default-profile=default-encryption}} on-error={}
:do {/ppp profile remove [find where name="tragate-vpn"]} on-error={}
:do {/ip pool remove [find where name="tragate-vpn"]} on-error={}
:do {/certificate remove [find where name~"^tragate-vpn"]} on-error={}
:do {/container envs remove [find where list="tragate"]} on-error={}
:do {/container mounts remove [find where comment="tragate"]} on-error={}
:do {/user remove [find where name="tragate-api"]} on-error={}
:do {/user group remove [find where name="tragate-api"]} on-error={}
:do {/ip address remove [find where comment~"^tragate"]} on-error={}
:do {/interface wireguard remove [find where comment~"^tragate"]} on-error={}
:do {/interface bridge port remove [find where comment="tragate"]} on-error={}
:do {/interface veth remove [find where comment="tragate"]} on-error={}
:do {/interface bridge remove [find where comment="tragate"]} on-error={}

# 3. the www service: take the container's address out of its list, and turn it off again if it was off before
:if ($cip != "") do={
  :local prop "available-from"; :local was ""
  :do {:set was [[:parse ":return [/ip service get [find where name=\"www\" and !dynamic] available-from]"]]} on-error={
    :set prop "address"; :do {:set was [/ip service get [find where name="www" and !dynamic] address]} on-error={}}
  :local from ""; :local had false
  :foreach a in=$was do={:if ([:tostr $a] = $cip) do={:set had true} else={:if ($from != "") do={:set from ($from . ",")}; :set from ($from . $a)}}
  :if ($had && $from != "") do={:do {[[:parse ("/ip service set [find where name=\"www\" and !dynamic] " . $prop . "=\"" . $from . "\"")]]} on-error={}}}
:if ([:len [/file find where name="tragate/cfg/www.off"]] > 0) do={:do {/ip service set [find where name="www" and !dynamic] disabled=yes} on-error={}}

# what the kept /tragate/cfg says about router objects that are gone now (exits, the users' routing, VPN, the restore
# lines): removed, so a later install does not think they are still there. Tunnel configs stay.
:do {/file remove [find where name~"^tragate/cfg/(restore[.]rsc|www[.]off|exits/.+|web-meta/(rs-.*|route[.]conf|exitdns[.]conf|routed|.*[.]takeover|.*[.]auto|.*[.]autocmds|.*[.]exit|vpn[.].*))\$"]} on-error={}

:local left 0
:foreach p in={"/ip firewall mangle";"/ip firewall nat";"/ip firewall filter";"/ip route";"/interface wireguard"} do={
  :do {:set left ($left + [[:parse (":return [:len [" . $p . " find where comment~\"^tragate\"]]")]])} on-error={}}
:if ($left > 0) do={:put ("tragate: " . $left . " tragate* rules could not be removed; check them by hand")}
:put "tragate: removed. Tunnel config stays in /tragate/cfg (delete that folder in Files if not needed)."
