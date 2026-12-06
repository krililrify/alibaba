# Cloud Agent Cleaner

A unified entry point for supported Alibaba Cloud ECS and Tencent Cloud CVM / Lighthouse host agents.

## Run as root

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/krililrify/alibaba/main/install.sh)
```

The default action is cleanup. Installed paths, exact process names and known systemd service names select the provider backends. No cloud metadata request is made. If both providers' components are detected, both backends run; a failure in one does not prevent the other from running, but the final status is nonzero. No supported components means no changes.

Both backends are embedded, so process substitution works without sibling files or an additional Tencent script download.

## Inspect only

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/krililrify/alibaba/main/install.sh) --inspect
```

This reports provider detection and matching installed paths without running uninstallers, stopping services or writing cleanup logs. It is not a full inventory.

For explicit download error handling:

```bash
curl -fSL https://raw.githubusercontent.com/krililrify/alibaba/main/install.sh -o /tmp/cloud-agent-cleaner.sh &&
bash /tmp/cloud-agent-cleaner.sh --inspect
# Apply cleanup:
bash /tmp/cloud-agent-cleaner.sh --apply
```

## Scope

| Provider | Supported components | Method |
| --- | --- | --- |
| Alibaba | Aegis / Security Center, CloudMonitor, Cloud Assistant, Logtail / LoongCollector | Existing official-uninstall attempts and targeted residual cleanup |
| Tencent | BaradAgent, Sgagent / Stargate, YunJing (YDService / YDLive) | Local official uninstallers followed by residual checks |

Tencent uninstallers are executed directly from their own directories, including binary files named `.sh`. Supported locations:

- `/usr/local/qcloud/monitor/barad/admin/uninstall.sh`
- `/usr/local/qcloud/stargate/admin/uninstall.sh`
- `/usr/local/qcloud/YunJing/uninst.sh`
- `/var/lib/qcloud/YunJing/uninst.sh`

Private Tencent logs are saved under `/var/tmp/tencent-cleanup.*`. Uninstaller errors or checked residual processes, directories, known services or startup references cause a nonzero exit. No blanket qcloud deletion, shared cron edits or uninstall-protection bypass is attempted. Use the cloud console to disable uninstall protection if needed.

Tencent TAT (`tat_agent`), Nyanpass (`rel_nodeclient`), cloud-init, SSH and unrelated components are preserved. TAT alone does not trigger cleanup. The standalone `tencent.sh` remains available and defaults to inspection.

Alibaba uses the existing cleanup implementation, including official-uninstall attempts, supported process/file/package/startup cleanup and final verification. Aegis protection may prevent removal; residuals cause failure. Some protection must be disabled through the cloud console. Alibaba diagnostics: `/tmp/alibaba-agent-cleanup-diag.log`.

## Effects and verification

Agent-dependent monitoring, host security, Alibaba remote commands and log collection may stop. Infrastructure metrics may remain visible independently of host agents.

Detection and verification cover listed components rather than every version or custom installation. The unified entry prints success only if every invoked backend passes its checks. It returns nonzero if any fails. Reboot during maintenance if needed and inspect again afterwards.

The Tencent backend was exercised on an Ubuntu 22.04.5 LTS instance to remove BaradAgent / Sgagent / YunJing. The unified entry passed Bash syntax and isolated routing tests, including single-provider, both-provider, absent-agent, inspection, invalid-argument and failure cases. Full live regression on both providers has not been performed.

## Files and development checks

- `install.sh`: unified entry, defaults to cleanup
- `tencent.sh`: standalone Tencent entry, defaults to inspection
- `tests/test_routing.py`: routing tests that never run real uninstallers

```bash
bash -n install.sh
python3 tests/test_routing.py
```

Official references: [Tencent monitoring uninstall](https://cloud.tencent.com/document/product/248/53584), [Tencent host security uninstall](https://cloud.tencent.com/document/product/296/12236).
