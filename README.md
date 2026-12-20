## Linux 解包使用

部署依赖、CentOS/Ubuntu/openEuler 安装方式和已知限制见 [DEPENDENCIES.md](DEPENDENCIES.md)。
源码目录执行 `python build_package.py` 生成 `dist/perf-kit.tar.gz`；包内脚本统一 LF 并设置执行权限。
目标机解包后执行 `bash check_deps.sh capture` 检查采样依赖，`bash check_deps.sh render` 检查火焰图依赖。
包内已包含完整 FlameGraph 和 perf-tools 子模块；perf 等系统依赖仍需目标机提供。

## Linux 换行符要求

Shell 和 Python 脚本使用 UTF-8（无 BOM）和 LF（`\n`）换行。
Windows 的 CRLF（`\r\n`）可能导致 Linux 报 `bad interpreter`、
`/usr/bin/env: 'bash\r': No such file or directory` 或 `$'\r': command not found`。
仓库通过 `.gitattributes` 固定脚本使用 LF，支持 EditorConfig 的编辑器也会遵循该设置。

如果 Linux 上已有通过复制等方式带入 CRLF 的脚本，可在仓库根目录修复：

```bash
sed -i 's/\r$//' ./*.sh ./*.py
```

通过 Git 克隆时脚本已有可执行权限；手动复制后如丢失权限，可执行 `chmod +x ./*.sh ./*.py`。
运行脚本请使用 `./脚本名.sh` 或 `bash 脚本名.sh`，其中部分脚本使用 Bash 专有语法。

## cmd_perf.sh使用

命令集合保存在脚本同目录的 `commands.conf`，通过 key 选择执行。
不传 key 时打印所有可用命令，不启动采样。默认频率为 99 Hz，命令退出后采样结束。
输出目录格式与 `attach_perf.sh` 一致，例如 `20261221-0050.087997`。

```bash
./cmd_perf.sh
./cmd_perf.sh DD_DIRECT_WR_1MBS_1024CNT
./cmd_perf.sh --freq 199 DD_DIRECT_WR_1MBS_1024CNT
./cmd_perf.sh -F 99 DD_DIRECT_WR_1MBS_1024CNT
```

配置文件每行使用 `KEY=命令`，KEY 使用字母、数字或下划线，等号前后无需空格，命令整体无需加引号。
支持空行和以 `#` 开头的注释；命令中的等号、引号和 `$(uuidgen)` 等写法会保留，执行所选命令时才展开。

```ini
LIST_FILES=ls -lh /tmp
```
现有 `NVMEDISK` 预设直接写入 `/dev/nvme0n1`，执行前请确认目标设备。


## attach_perf.sh使用

支持命令行选项，默认 `attach_time=30` 秒、`is_thread=false`、`freq=99` Hz。
不指定 PID 时使用 `perf -a` 采样整个系统，输出文件为 `system.perf.data`。
输出目录使用 `年月日-时分.六位微秒` 格式，例如 `20261221-0050.087997`。
指定 PID 时，`is_thread=true` 使用 `perf -t` 采样线程，`false` 使用 `perf -p` 采样进程。

```bash
./attach_perf.sh --attach_time 10  # 全系统采样 10 秒
./attach_perf.sh --pid 1234 --freq 199  # 以 199 Hz 采样进程
./attach_perf.sh --pid 1234 --attach_time 10 --is_thread false
./attach_perf.sh -p 1234 -a 10 -t true
./attach_perf.sh 1234  # 兼容原来的位置参数 PID
./attach_perf.sh --help
```

PID、采样时长和频率必须为正整数，`is_thread` 取值为 `true` 或 `false`。
频率选项也可写为 `-F 199`。


## startup_perf.sh使用

按进程名等待目标出现，发现后调用 `attach_perf.sh` 采样进程，默认采集 30 秒、99 Hz。

```bash
bash startup_perf.sh myprogram
bash startup_perf.sh --name myprogram --attach_time 10 --freq 199
```

每 0.1 秒检查一次，按进程名（comm，通常最多 15 字节）精确匹配，同名进程选择最新启动的一个。
目标已经运行时立即采样；一次只采集一个 PID，不持续跟踪重启。等待时可用 Ctrl+C 取消。
采样时长从发现目标后计算，轮询和 perf 启动会有延迟，可能遗漏启动初期或极短进程；
如需覆盖完整启动过程，使用 `cmd_perf.sh` 启动命令采样。
输出目录及文件命名沿用 `attach_perf.sh`。

## gen_html.sh使用

gen_html.sh <生成perf的目录，注意perf文件的后缀是.perf.data>

gen_html.sh 20241026-11

## perf-tools

https://github.com/brendangregg/perf-tools


## ftrace-tools

`func_ftrace.sh`、`event_ftrace.sh` 和 `func_graph_ftrace.sh` 使用独立 tracing instance。
命令结束或收到 Ctrl+C / SIGTERM 后，关闭该实例、输出 trace，并删除实例，保留命令退出码。
不会覆盖全局 tracer、事件开关、过滤器或 trace 缓冲区。三个 ftrace 入口均使用 `--` 分隔目标命令；函数过滤使用 `-f` / `--filter`。
`--` 后的选项全部原样传给目标命令，旧的位置参数调用方式不再支持：

```bash
sudo bash func_ftrace.sh -f '__sys_connect' -- /usr/bin/curl http://www.google.com
sudo bash event_ftrace.sh -- /usr/bin/curl http://www.google.com
sudo bash func_graph_ftrace.sh -f '__sys_connect' -- /usr/bin/curl http://www.google.com > trace.txt
```

trace 输出到 stdout，状态提示输出到 stderr；`func_graph_ftrace.sh` 不再自动写入 `/tmp/.trace_*`，可如上重定向保存。
需要已挂载的 tracefs 和支持实例内 function / function_graph tracer 的内核；不支持时直接报错，不回退修改全局配置。
脚本不自动挂载 tracefs，必要时先执行 `sudo mount -t tracefs nodev /sys/kernel/tracing`。
SIGKILL、断电无法触发清理；后台守护进程不属于这三个脚本的命令生命周期管理范围。


## trace-cmd

yum install trace-cmd

trace-cmd record -p function_graph -g __sys_connect curl -XGET http://www.baidu.com

trace-cmd report



### 概念
trace-cmd 是对 Linux 内核 ftrace 接口的完整封装。它的核心逻辑是：配置过滤器 -> 启动追踪 -> 收集数据到文件 -> 解析显示。

以下是 trace-cmd 的全指令深度解析，按功能逻辑分类：

1. 核心操作三部曲 (最常用)

record：记录追踪数据
这是最常用的命令，它会产生一个 trace.dat 二进制文件。

-p (tracer): 指定追踪器，如 function, function_graph, blk (块设备)。

-e (event): 指定事件，如 sched_switch, kmem:kmalloc。

-g (graph-function): 仅在 function_graph 下使用，指定要展开调用树的入口函数。

-l (filter): 限制只追踪哪些函数（支持通配符 vfs_*）。

-P (pid): 只追踪特定进程 ID。

-F (filter-task): 只追踪由 trace-cmd 后面接的那个命令所产生的任务。

report：解析并查看数据
读取 trace.dat 并将其转换为人类可读的文本。

-i: 指定输入文件（默认是 trace.dat）。

-f: 显示所有已定义的函数。

-P: 配合 grep 使用时，可以只显示特定进程的报告。

reset：清理环境
如果追踪意外中断，内核的 ftrace 可能会保持开启状态（占用性能）。

使用 trace-cmd reset 关掉所有追踪器，清空过滤器，释放缓冲区。

2. 进阶功能命令
list：查询可用资源
不知道你的内核支持哪些事件或函数？用这个查询：

trace-cmd list -e: 列出所有可用的事件。

trace-cmd list -f: 列出所有可被追踪的内核函数。

trace-cmd list -p: 列出当前可用的追踪器。

profile：实时统计分析
类似于 top 的交互感，它不会记录详细流水账，而是统计函数调用的次数和开销。

trace-cmd profile -F ls: 运行 ls 并统计期间所有内核函数的调用频率和耗时。

stack：开启栈追踪
如果你想知道某个内核函数是谁调用的：

trace-cmd stack: 开启内核栈记录，通常配合 record -p function 使用。


# trace-cmd生成火焰图

```bash
./fg2flame.sh record -d 10 -o out.svg

./fg2flame.sh record -d 5 -p 1234 -f "vfs_read vfs_write" -o out.svg

./fg2flame.sh record -d 5 -- myprogram --args

./fg2flame.sh convert -i trace.dat -o out.svg

./fg2flame.sh report  -i trace.dat > report.txt
```
