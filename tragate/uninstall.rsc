# Removes TraGate and everything install.rsc made (comment tragate*). Tunnels made from the panel carry
# comment tragate-<tunnel>; delete them in the panel first if their router rules should go too.
#   /tool fetch url="https://raw.githubusercontent.com/tragate-io/releases/main/tragate/uninstall.rsc"; /import uninstall.rsc
:put "tragate: removing"
:do {/container stop [find where name="tragate"]} on-error={}
# stopping and removing can take a while (big root dir); wait for each, or the veth below is still in use
:for i from=1 to=24 do={:if ([:len [/container find where name="tragate" and !stopped]] > 0) do={:delay 5s}}
:do {/container remove [find where name="tragate"]} on-error={}
:for i from=1 to=24 do={:if ([:len [/container find where name="tragate"]] > 0) do={:delay 5s}}
:if ([:len [/container find where name="tragate"]] > 0) do={:error "tragate container is still being removed; run this again in a minute."}
:do {/container envs remove [find where list="tragate"]} on-error={}
:do {/container mounts remove [find where comment="tragate"]} on-error={}
:do {/ip firewall filter remove [find where comment="tragate-api"]} on-error={}
:do {/ip firewall nat remove [find where comment="tragate" or comment="tragate-web"]} on-error={}
:do {/user remove [find where name="tragate-api"]} on-error={}
:do {/user group remove [find where name="tragate-api"]} on-error={}
:do {/ip address remove [find where comment="tragate"]} on-error={}
:do {/interface bridge port remove [find where comment="tragate"]} on-error={}
:do {/interface veth remove [find where comment="tragate"]} on-error={}
:do {/interface bridge remove [find where comment="tragate"]} on-error={}
:put "tragate: removed. The www service was left as it is; tunnel config stays in /tragate/cfg (delete that folder in Files if not needed)."
