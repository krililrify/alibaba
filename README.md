## 腾讯云支持（新增）

腾讯云使用独立入口 `tencent.sh`，原有 `install.sh` 仍只处理阿里云。

### 先检测（不修改服务器）

以 root 执行：

```bash
curl -fSL https://raw.githubusercontent.com/krililrify/alibaba/main/tencent.sh -o /tmp/tencent-cleaner.sh && bash /tmp/tencent-cleaner.sh --inspect
```

### 卸载云监控与主机安全

```bash
bash /tmp/tencent-cleaner.sh --apply
```

支持本机官方卸载程序：
- BaradAgent：`/usr/local/qcloud/monitor/barad/admin/uninstall.sh`
- Sgagent：`/usr/local/qcloud/stargate/admin/uninstall.sh`
- YunJing（YDService / YDLive）：`/usr/local/qcloud/YunJing/uninst.sh` 或 `/var/lib/qcloud/YunJing/uninst.sh`

卸载后会失去相应主机指标上报和主机安全能力；平台基础监控可能仍存在。
脚本从卸载程序所在目录运行，日志保存于权限受限的 `/var/tmp/tencent-cleanup.*`。
程序失败或检测到进程、目录、已知服务和启动引用残留时返回非零，不会强行删除整个 `/usr/local/qcloud`、修改共享 cron 或绕过防卸载保护。需要时在腾讯云控制台关闭防卸载后重试。
未发现目标组件时可重复执行。检查仅覆盖列出的路径、服务名和启动引用，不代表识别了所有腾讯云组件。

默认保留 TAT 自动化助手、`rel_nodeclient` 和其他未知组件，也保留 cloud-init、SSH、网络配置。进程名称本身不足以确认归属，未知组件需先核对实际可执行路径和 systemd unit。
当前只完成静态语法及参数检查，尚未在真实腾讯云实例上验证卸载。

官方参考：
- [卸载云监控组件](https://cloud.tencent.com/document/product/248/53584)
- [主机安全安装与卸载](https://cloud.tencent.com/document/product/296/12236)

---

# Alibaba Cloud Cleaner

一键清理 Alibaba Cloud ECS 中预装的主机级 Agent。

如果你购买了 Alibaba Cloud ECS，但不需要 CloudMonitor、Security Center、Cloud Assistant 等主机 Agent，可以使用本脚本进行检测、卸载和残留清理。

## ✨ 功能

本项目主要清理以下 Alibaba Cloud 主机 Agent：

* Alibaba Cloud Security Center / Aegis
* Alibaba CloudMonitor Agent
* Alibaba Cloud Assistant
* Logtail / LoongCollector（如果已安装）

脚本按 8 个阶段执行检测、停止/禁用、官方卸载尝试、属性解除、精确进程终止、文件清理、systemd/cron 清理和最终验证。最终验证失败时会列出残留并以非零状态退出；只有确认没有受检 Agent 残留时才输出 `Alibaba Cloud Agent Cleanup: SUCCESS`。

**Aegis 自保护说明：** 脚本会优先运行本机可用的官方卸载程序；如果没有则尝试从阿里云官方地址取得卸载脚本。官方卸载失败后仍会继续清理和验证。脚本会检查并尝试解除 Agent 目录上的 immutable (`i`) / append-only (`a`) 属性，再精确停止 Aegis 进程。如果内核、自保护或权限仍阻止停止/删除，最终结果会是 `FAILED / RESIDUALS DETECTED` 并显示具体项目，不会报告成功。某些系统级自保护可能需要在阿里云控制台关闭后重跑。

脚本不会使用模糊的 `pkill -f`，systemd 清理只针对已知 Agent unit 名称或明确引用 Agent 路径/程序的 unit；`cloud-init`、`systemd`、`sshd`、`lvm2-monitor` 和 `mdmonitor` 会被保留。Cron 清理只移除命中 Alibaba Agent 标识的行，并保留文件中的其他任务。

包卸载会识别 Debian/Ubuntu 的 `dpkg`/`apt` 和 RHEL 系的 `rpm`/`dnf`/`yum`，只卸载名称精确匹配已知 Agent 的包。

脚本会执行：

1. 检测 Alibaba Cloud Agent
2. 停止相关服务
3. 禁用开机启动
4. 尝试使用官方卸载方式
5. 清理残留进程
6. 清理已知 Agent 文件和目录
7. 清理相关 systemd unit
8. 检查 Cron 残留
9. 检查残留进程
10. 检查 Agent 网络连接
11. 最终执行完整检查

## 🚀 一键运行

以 `root` 身份执行：

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/krililrify/alibaba/main/install.sh)
```

或者使用 wget：

```bash
bash <(wget -qO- https://raw.githubusercontent.com/krililrify/alibaba/main/install.sh)
```

## 🧹 清理内容

### Security Center / Aegis

清理：

```text
AliYunDun
AliYunDunMonitor
AliYunDunUpdate
/usr/local/aegis
```

### CloudMonitor

清理：

```text
argusagent
cloudmonitor.service
/usr/local/cloudmonitor
```

### Cloud Assistant

清理：

```text
aliyun-service
aliyun.service
/usr/local/share/aliyun-assist
```

### Logtail / LoongCollector

如果检测到，也会尝试清理：

```text
loongcollector
ilogtail
logtail
```

## 🛡️ 不会删除什么？

本项目不会因为名称中包含 `cloud`、`monitor` 或 `agent` 就进行暴力删除。

以下正常系统组件会保留：

* `cloud-init`
* `systemd`
* `sshd`
* `lvm2-monitor`
* `mdmonitor`
* Linux kernel services
* 其他非 Alibaba Cloud Agent

这样可以尽量避免影响 ECS 的正常启动和 SSH 登录。

## 🔍 最终检查

脚本执行结束后，会自动检查：

```text
✓ Agent processes
✓ systemd services
✓ Agent directories
✓ systemd unit files
✓ Network connections
```

仅当最终状态满足脚本检查项时显示成功。Aegis 自保护或其他守护机制可能阻止自动卸载；此时请根据失败结果处理残留，再重新运行脚本。

建议清理完成后重启服务器：

```bash
reboot
```

重启后可以再次检查：

```bash
ps auxww | grep -Ei 'aliyun|aliyundun|aegis|argusagent|cloudmonitor|loongcollector|ilogtail|logtail' | grep -v grep
```

## ⚠️ 注意

卸载这些 Agent 后，依赖它们的 Alibaba Cloud 功能可能无法继续使用，例如：

* Cloud Assistant 远程命令
* CloudMonitor 主机级监控
* Security Center 主机安全功能
* Logtail / LoongCollector 日志采集

Alibaba Cloud ECS 本身提供的部分基础平台监控并不一定依赖这些 Agent，因此卸载后控制台仍可能显示 CPU、网络流量等基础数据。

## 📌 适用场景

适合以下场景：

* 新购买 Alibaba Cloud ECS 后进行初始化
* 不需要 Alibaba Cloud 主机监控
* 不使用 Cloud Assistant
* 不使用 Security Center
* 希望减少后台 Agent
* 希望降低不必要的资源占用
* 希望拥有一个可重复执行的一键清理脚本

## 📂 项目结构

```text
alibaba/
├── install.sh
├── README.md
└── README_EN.md
```

## 📄 License

MIT License
