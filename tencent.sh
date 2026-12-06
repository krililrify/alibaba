#!/usr/bin/env bash
# Tencent Cloud host-agent uninstaller. Default: read-only inspection.
set -uo pipefail
export LC_ALL=C
mode=${1:---inspect}
case "$mode" in --inspect|--apply) ;; --help|-h) echo "Usage: bash tencent.sh [--inspect|--apply]"; exit 0;; *) echo "Unknown option: $mode" >&2; exit 2;; esac
[[ $(uname -s) == Linux ]] || { echo "Linux only." >&2; exit 2; }
[[ $EUID -eq 0 ]] || { echo "Run with sudo/root." >&2; exit 2; }
roots=(/usr/local/qcloud/monitor/barad /usr/local/qcloud/stargate /usr/local/qcloud/YunJing /var/lib/qcloud/YunJing)
scripts=(/usr/local/qcloud/monitor/barad/admin/uninstall.sh /usr/local/qcloud/stargate/admin/uninstall.sh /usr/local/qcloud/YunJing/uninst.sh /var/lib/qcloud/YunJing/uninst.sh)
# TAT and unknown agents are reported, never removed.
matches(){
    local p exe
    for p in /proc/[0-9]*; do
        exe=$(readlink "$p/exe" 2>/dev/null) || continue
        case "$exe" in
            /usr/local/qcloud/monitor/barad/*|/usr/local/qcloud/stargate/*|/usr/local/qcloud/YunJing/*|/var/lib/qcloud/YunJing/*)
                printf '%s %s\n' "${p##*/}" "$exe";;
        esac
    done
}
inventory(){
    echo "== OS =="; cat /etc/os-release 2>/dev/null || true
    echo "== Known target processes (PID / executable) =="; matches
    echo "== Related process names (not proof of ownership) =="
    ps -eo pid,ppid,comm | awk 'NR==1 || $3 ~ /^(YDService|YDLive|barad_agent|sgagent|tat_agent|rel_nodeclient)$/'
    echo "== Known target directories =="
    local d
    for d in "${roots[@]}"; do [[ ! -e $d && ! -L $d ]] || printf '%s\n' "$d"; done
    echo "== Related service names =="
    if command -v systemctl >/dev/null; then
        systemctl list-unit-files --no-pager --no-legend 2>/dev/null | awk 'tolower($1) ~ /barad|stargate|sgagent|yunjing|ydservice|ydlive|tat_agent|nodeclient/' || true
    fi
    echo "== Available local uninstallers =="
    for d in "${scripts[@]}"; do [[ ! -f $d ]] || ls -l "$d"; done
}
inventory
[[ $mode == --apply ]] || { echo "Inspection only. Use --apply to uninstall BaradAgent, Sgagent and YunJing."; exit 0; }
echo "Uninstalling host monitoring and host security. Their console metrics/security features will stop."
echo "TAT, rel_nodeclient, cloud-init, SSH and unrelated qcloud files are preserved."
umask 077
logdir=$(mktemp -d /var/tmp/tencent-cleanup.XXXXXXXX) || exit 1
echo "Logs: $logdir"
failed=0
for script in "${scripts[@]}"; do
    [[ -f $script ]] || continue
    # Run from the vendor script's own directory for relative-path compatibility.
    name=${script#/}; name=${name//\//_}
    if (cd -- "${script%/*}" && bash "./${script##*/}") > "$logdir/$name.log" 2>&1; then
        echo "Uninstaller exited successfully: $script"
    else
        echo "Uninstaller failed: $script (see log; use cloud console if uninstall protection is enabled)"
        failed=1
    fi
done
echo "== Final verification =="
remaining=$(matches)
if [[ -n $remaining ]]; then printf 'Processes remain:\n%s\n' "$remaining"; failed=1; fi
for d in "${roots[@]}"; do
    if [[ -e $d || -L $d ]]; then echo "Directory remains (manual inspection required): $d"; failed=1; fi
done
# Inspect startup references without editing shared files or user jobs.
re='/usr/local/qcloud/(monitor/barad|stargate|YunJing)(/|[[:space:]]|$)|/var/lib/qcloud/YunJing(/|[[:space:]]|$)'
for f in /etc/crontab /etc/cron.d/* /var/spool/cron/* /var/spool/cron/crontabs/* /etc/rc.local /etc/rc.d/rc.local; do
    [[ -f $f ]] || continue
    if grep -Eq "$re" "$f"; then echo "Startup reference remains: $f"; failed=1; fi
done
if command -v systemctl >/dev/null; then
    while read -r unit _; do
        [[ $unit =~ ^(barad_agent|barad|sgagent|stargate|yunjing|YunJing|YDService|YDLive)\.service$ ]] || continue
        if systemctl is-active --quiet "$unit" || systemctl is-enabled --quiet "$unit" 2>/dev/null; then
            echo "Active/enabled service remains: $unit"; failed=1
        fi
    done < <(systemctl list-unit-files --no-pager --no-legend 2>/dev/null)
fi
if (( failed )); then
    echo "FAILED / RESIDUALS DETECTED. No forced deletion was attempted. Logs: $logdir"
    exit 1
fi
echo "SUCCESS: checked target processes, directories and startup references are absent."
echo "Scope: BaradAgent / Sgagent / YunJing only; other components are not covered."
