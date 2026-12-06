# 云服务器 Agent 清理工具

统一清理阿里云 ECS、腾讯云 CVM / 轻量应用服务器中受支持的主机 Agent。
以 root 执行同一条命令，自动检测本机已安装组件，再调用对应清理流程。

## 一键清理（阿里云 / 腾讯云通用）

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/krililrify/alibaba/main/install.sh)
```

或使用 wget：

```bash
bash <(wget -qO- https://raw.githubusercontent.com/krililrify/alibaba/main/install.sh)
```

**不带参数即执行清理。** 无需手动选择云厂商。自动检测使用已知安装路径、精确进程名和已知 systemd 服务名，不访问云元数据、不按主机名猜测厂商。同一台机器发现两家的组件时，两套流程都会执行；一方失败仍会继续处理另一方，最终返回失败状态。没有发现受支持组件时不做修改。

入口已内置两家的处理代码，支持上述进程替换运行方式，不需要从当前目录寻找其他脚本，也不额外下载腾讯云处理脚本。

## 仅检测，不卸载

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/krililrify/alibaba/main/install.sh) --inspect
```

输出检测到的厂商组件和命中的安装路径；不会运行卸载程序、停止服务或写入清理日志。检测范围仅限已知组件，不是服务器完整软件审计。

也可以先下载后运行，以便发现下载失败：

```bash
curl -fSL https://raw.githubusercontent.com/krililrify/alibaba/main/install.sh -o /tmp/cloud-agent-cleaner.sh &&
bash /tmp/cloud-agent-cleaner.sh --inspect
# 确认后清理：
bash /tmp/cloud-agent-cleaner.sh --apply
```

## 清理范围

| 厂商 | 组件 | 处理方式 |
| --- | --- | --- |
| 阿里云 | Security Center / Aegis | 官方卸载尝试、残留进程与文件清理 |
| 阿里云 | CloudMonitor | 停止及卸载、已知残留清理 |
| 阿里云 | Cloud Assistant | 已知服务、进程、目录及包清理 |
| 阿里云 | Logtail / LoongCollector | 检测到时清理 |
| 腾讯云 | BaradAgent | 调用本机官方卸载程序 |
| 腾讯云 | Sgagent / Stargate | 调用本机官方卸载程序 |
| 腾讯云 | YunJing（YDService / YDLive） | 调用本机官方卸载程序，兼容二进制 .sh 文件 |

### 腾讯云

支持的本机卸载路径：

- `/usr/local/qcloud/monitor/barad/admin/uninstall.sh`
- `/usr/local/qcloud/stargate/admin/uninstall.sh`
- `/usr/local/qcloud/YunJing/uninst.sh`
- `/var/lib/qcloud/YunJing/uninst.sh`

从卸载程序所在目录直接执行，日志位于权限受限的 `/var/tmp/tencent-cleanup.*`。
程序返回错误或存在受检进程、目录、已知服务或启动引用残留时，返回非零状态。不会强删整个 `/usr/local/qcloud`、修改共享 cron 或绕过防卸载保护；需要时在腾讯云控制台关闭防卸载后重试。

**保留 TAT 自动化助手 `tat_agent`、Nyanpass 的 `rel_nodeclient` 和其他未知组件。**
只检测到 TAT 时不会触发腾讯云清理。原有独立入口 `tencent.sh --inspect / --apply` 仍可使用。

### 阿里云

沿用原有清理流程：尝试官方卸载，停止/禁用已识别服务，处理受支持 Agent 的进程、文件、软件包及启动项，最后验证残留。不会按通用的 `cloud`、`monitor`、`agent` 关键词删除任意软件。

Aegis 自保护可能阻止卸载。脚本会尝试处理文件属性并清理，但无法保证绕过内核保护；存在残留时会报告失败。请根据报告处理，必要时先在控制台关闭自保护。诊断日志：`/tmp/alibaba-agent-cleanup-diag.log`。

## 影响与验证

卸载后，相应的云监控指标上报、主机安全防护、阿里云远程命令和日志采集能力可能停止。
平台自身提供的基础监控仍可能显示，不代表 Agent 没卸载。

保留 cloud-init、SSH、正常系统服务和网络配置；自动检测和残留检查只覆盖脚本列出的组件，不能保证识别所有版本或自定义安装路径。

每个已调用的清理流程都会执行自己的最终检查；仅当所有已调用流程返回成功时，统一入口显示 `Unified cleanup: SUCCESS`。失败会返回非零退出码。建议维护期间按需重启，重启后再执行 `--inspect`，检查组件是否重新出现。

验证情况：
- 腾讯云后端已在 Ubuntu 22.04.5 LTS 实例完成 BaradAgent / Sgagent / YunJing 卸载验证。
- 统一入口通过 Bash 语法检查及隔离的路由测试，覆盖单厂商、双厂商、无组件、只检测、参数错误和失败传播。
- 统一入口尚未在两家真实实例上全面回归；模拟测试不会运行真实卸载程序。

## 项目结构

- `install.sh`：统一自动检测与清理入口（默认清理）
- `tencent.sh`：腾讯云独立入口（默认只检测）
- `tests/test_routing.py`：隔离的入口路由测试
- `README.md` / `README_EN.md`：中英文说明

开发验证：

```bash
bash -n install.sh
python3 tests/test_routing.py
```

## 官方参考

- [腾讯云监控组件卸载](https://cloud.tencent.com/document/product/248/53584)
- [腾讯云主机安全卸载](https://cloud.tencent.com/document/product/296/12236)
