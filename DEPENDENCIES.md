# Linux 部署与依赖

本包面向 CentOS、Ubuntu、openEuler。脚本包不区分 x86_64/aarch64；
系统二进制和动态库使用目标发行版的软件包。当前尚未在这些发行版上实际采样验收。

## 功能依赖

| 功能 | 目标机依赖 |
| --- | --- |
| attach_perf.sh / cmd_perf.sh | Bash >= 4、perf、GNU coreutils（date 支持 `%6N`）、/proc |
| startup_perf.sh | 上述依赖，加 pgrep（procps/procps-ng）、sed |
| gen_html.sh | perf、Perl（含核心模块 Getopt::Long）、findutils、随包 FlameGraph |
| fg2flame.sh | trace-cmd、Python >= 3.6、Perl、GNU 常用工具、随包 FlameGraph |
| func_ftrace.sh / event_ftrace.sh / func_graph_ftrace.sh | awk、mkdir、rmdir、cat、已挂载 tracefs、实例内 function / function_graph tracer 支持 |
| commands.conf 中的 dd 场景 | dd、可用的输入输出路径；文件写场景另需 uuidgen |

Python 解析器只使用标准库，不需要 pip 包。Perl 不需要 CPAN 包。
FlameGraph 和 perf-tools 两个子模块的完整受 Git 跟踪内容均已随包提供，包括工具、文档、示例和许可证。
解包后使用不需要 Git 或联网下载。perf-tools 各工具的额外环境要求见其 README 和手册；
`check_deps.sh` 仅覆盖顶层脚本，不代表 perf-tools 中全部工具通过运行检查。

## 系统安装

Ubuntu 常规发行版内核：

```bash
sudo apt-get install linux-tools-common "linux-tools-$(uname -r)" bash perl procps coreutils findutils sed util-linux uuid-runtime
# 仅使用 ftrace 转换功能时需要：
sudo apt-get install trace-cmd python3 gawk
```

自定义、云厂商或旧内核可能没有对应的 `linux-tools-$(uname -r)` 包，需使用内核供应方的工具。
仅安装 `linux-tools-common` 不保证 perf 能实际启动。

CentOS / openEuler 通常使用：

```bash
sudo yum install perf bash perl procps-ng coreutils findutils sed util-linux
# 仅使用 ftrace 转换功能时需要；软件源应提供 Python >= 3.6：
sudo yum install trace-cmd python3 gawk
```

也可使用对应系统的 dnf。具体包是否可用取决于版本和启用的软件源；旧 CentOS 需准备可用仓库或离线 RPM。
使用 `command -v uuidgen` 验证场景依赖，不同版本可能将其拆分到其他包。

## 解包与检查

```bash
tar -xzf perf-kit.tar.gz
cd perf-kit
bash check_deps.sh capture  # 默认：采样、进程等待相关依赖
bash check_deps.sh render   # perf 转火焰图相关依赖
bash check_deps.sh ftrace   # trace-cmd 转换和 tracefs 相关依赖
bash check_deps.sh all

sudo bash attach_perf.sh --attach_time 5
bash gen_html.sh <本次输出目录>
```

检查脚本只读取环境，不安装软件、不修改 sysctl、不启动采样。
检查通过不等于实际采样通过：还需验证权限、PMU 可用性和调用栈质量。
示例先执行全系统短采样，不会运行配置文件中的裸盘写入命令。

## 不能随脚本包解决的环境要求

- 内核需启用 perf_events；全系统或内核采样通常需要 root 或管理员配置的合适能力。
  容器、虚拟机、LSM、内核限制和未开放的硬件 PMU 都可能限制采样。
- 当前采样方式固定为 DWARF；分析端 perf 需具备对应架构的 libunwind/libdw 等展开能力。
  `perf version --build-options` 可检查编译功能，运行库由发行版包管理器解析。
- `gen_html.sh` 使用 `perf script --no-inline`；旧版 perf 应先验证该选项是否可用。
- 符号解析需要目标程序和共享库；调试符号用于改善函数、源码信息。
  如果将 perf.data 移到其他机器分析，应同时保留匹配的二进制、库和符号文件。
- ftrace 依赖 tracefs、function/function_graph tracer 及权限，不能仅靠附带 trace-cmd 解决。

## 打包范围与已知限制

在源码目录使用 `python build_package.py`（Linux 也可使用 `python3`），生成 `dist/perf-kit.tar.gz`。
打包需 Python 和 Git，先执行 `git submodule update --init --recursive` 初始化子模块；
解包和 perf 采样不依赖 Python 或 Git。
打包时统一文本为 LF，保留子模块 Git 记录的执行权限，并恢复 Windows 检出时可能变成普通文件的符号链接。
图片和压缩示例保持原始字节，不修改子模块工作区。
不包含 Git 元数据、本地采集的 perf 数据、系统二进制或安装包。

核心流程为 attach/cmd/startup 采样和 gen_html 转换。ftrace 辅助脚本仍需目标内核验收：
三个 ftrace 入口均使用独立 instance，正常退出及 INT/TERM 时清理。
`func_graph_ftrace.sh` 已移除全局配置修改、固定 PID 临时文件和强制 kill -9 的旧逻辑。

离线且系统依赖尚未安装的主机，仍需按发行版、版本、架构以及内核准备 RPM/DEB 及其依赖。
当前 tar.gz 是脚本发行包，不能称为任意 Linux 上零依赖运行的二进制包。

参考：

- [perf 编译功能查询](https://man7.org/linux/man-pages/man1/perf-version.1.html)
- [Linux perf 权限说明](https://docs.kernel.org/admin-guide/perf-security.html)
- [Ubuntu perf 包说明](https://manpages.ubuntu.com/manpages/jammy/man1/perf.1.html)
- [RHEL perf 安装说明](https://docs.redhat.com/en/documentation/red_hat_enterprise_linux_for_real_time/7/html/tuning_guide/about_perf)
