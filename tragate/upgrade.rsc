# Upgrades an installed TraGate to the image in Files (tragate.tar, or the old name bp-hub.tar) or downloaded from https://raw.githubusercontent.com/tragate-io/releases/main/tragate.
# Only the container is replaced: veth, NAT, envs (panel password), mounts and /tragate/cfg (tunnels, license,
# trial) stay as they are. Running tunnels drop for the time the container is down (about a minute).
#   /tool fetch url="https://raw.githubusercontent.com/tragate-io/releases/main/tragate/upgrade.rsc"; /import upgrade.rsc
:local base "https://raw.githubusercontent.com/tragate-io/releases/main/tragate"
:local img "tragate.tar"
:if ([:len [/file find where name=$img]] = 0 && [:len [/file find where name="bp-hub.tar"]] > 0) do={:set img "bp-hub.tar"}
:local c [/container find where name="tragate"]
:if ([:len $c] = 0) do={:error "tragate is not installed. Use install.rsc."}
:if ([:len [/file find where name=$img]] = 0) do={
  :put ("tragate: downloading the image from " . $base)
  :do {/tool fetch url=($base . "/" . $img) dst-path=$img} on-error={:error "Download failed. Upload tragate.tar to Files and run this again."}}
:if ([/file get [find where name=$img] size] < 1000000) do={:error "The image file is too small; the download did not complete."}

# keep what the installer chose
:local ifc [/container get $c interface]
:local rd [/container get $c root-dir]
:local dns ""; :do {:set dns [:tostr [/container get $c dns]]} on-error={}
# installs before 2.1.14 may have none: give it one (see install.rsc), or the container does not start while the
# router is on DoH only (the panel's exit routing)
:if ($dns = "") do={:do {:set dns [:tostr ([/ip dns get servers]->0)]} on-error={}}
:if ($dns = "") do={:do {:set dns [:tostr ([/ip dns get dynamic-servers]->0)]} on-error={}}
:if ($dns = "") do={:set dns "1.1.1.1"}
:local dnsarg (" dns=" . $dns)

:put "tragate: stopping and removing the old container"
:do {/container stop $c} on-error={}
:for i from=1 to=24 do={:if ([:len [/container find where name="tragate" and !stopped]] > 0) do={:delay 5s}}
/container remove [find where name="tragate"]
:for i from=1 to=24 do={:if ([:len [/container find where name="tragate"]] > 0) do={:delay 5s}}
:if ([:len [/container find where name="tragate"]] > 0) do={:error "The old container is still being removed; run this again in a minute."}

# mounts: "mountlists=" on 7.21+, "mounts=" before (run-time :parse, as in install.rsc)
:local add ("file=" . $img . " name=tragate interface=" . $ifc . " root-dir=" . $rd . " envlists=tragate start-on-boot=yes logging=yes comment=tragate entrypoint=\"/bin/sh /entry.sh\"" . $dnsarg)
:do {[[:parse ("/container add mountlists=tragate " . $add)]]} on-error={[[:parse ("/container add mounts=tragate " . $add)]]}

:put "tragate: unpacking the new image and starting (up to 5 minutes)"
:local started false
:for i from=1 to=60 do={
  :if (!$started) do={
    :delay 5s
    # restart after a crash or an out-of-memory kill; set while still stopped (on a running container it restarts it),
    # skipped on RouterOS without restart-policy
    :do {:do {/container set [find where name="tragate"] restart-policy=on-failure} on-error={}
      /container start [find where name="tragate"]; :set started true} on-error={}}}
:do {/file remove [find where name=$img]} on-error={}
# since 2.1.19 a WireGuard exit clamps the TCP MSS to its MTU (1420): exits built before get it here. Without it, users
# routed through the exit by the router's own routing table get pages that half load (big packets dropped).
:foreach w in=[/interface wireguard find where name~"^tragate-wg-" and comment~"^tragate-"] do={
  :local nm [/interface wireguard get $w name]; :local c [/interface wireguard get $w comment]
  :if ([:len [/ip firewall mangle find where action=change-mss and out-interface=$nm]] = 0) do={
    /ip firewall mangle add chain=forward out-interface=$nm protocol=tcp tcp-flags=syn tcp-mss=1241-65535 action=change-mss new-mss=1240 passthrough=yes comment=$c
    /ip firewall mangle add chain=forward in-interface=$nm protocol=tcp tcp-flags=syn action=change-mss new-mss=clamp-to-pmtu passthrough=yes comment=$c}}
# since 2.1.8 the panel is HTTPS on the container's 8443 (8080 stays for tunnel probes inside)
:do {/ip firewall nat set [find where comment="tragate-web" and to-ports="8080"] to-ports=8443} on-error={}
:if ($started) do={:put ("TraGate upgraded and running: " . [/container get [find where name="tragate"] tag])} else={:put "Upgraded, but it did not start yet. Check /container print, then: /container start tragate"}
:put "  The panel is HTTPS now: https://<router IP>:<panel port>/<secret path>. The browser warns the first time (Advanced -> Proceed)."
:put "  The PANEL_URL env shows the new address about 10 seconds after the start."
