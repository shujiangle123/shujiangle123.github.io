---
title: 2. GPU 架构、CUDA 兼容与驱动安装
linkTitle: 2. GPU 架构与驱动安装
description: 理解 sm_90/sm_100/sm_120 架构代号、cubin 与 PTX 兼容规则，以及按 GPU 型号在 Linux、Windows、WSL2 与容器环境安装和验收 NVIDIA 官方驱动。
weight: 20
tags: [GPU, CUDA, Blackwell, NVIDIA驱动, Docker]
search_keywords: [sm_120, sm_100, sm_90, kernel-open, proprietary, runfile, nvidia-container-toolkit, Fabric Manager, NVSwitch, WSL2]
---

## 2.1 怎样读 `sm_90`、`sm_100`、`sm_120` {#gpu-arch}

SM（Streaming Multiprocessor）是 GPU 内执行线程的单元。计算能力（Compute Capability，CC）描述设备支持的功能；例如 CC 12.0 对应编译目标 `sm_120`。代号里的 120 既不表示 SM 数量，也不能直接用于比较两张卡的速度（见 [NVIDIA 型号与计算能力表](https://developer.nvidia.com/cuda/gpus)）。

| 计算能力与编译目标 | 代表设备 | 读算子说明时应关注什么 |
| --- | --- | --- |
| 9.0，`sm_90` / `sm_90a` | Hopper，如 H100、H200 | 特化内核可使用 WGMMA，让一组 warp 协作进行异步矩阵乘累加；TMA 可帮助在显存和共享内存之间搬运数据 |
| 10.0，`sm_100` / `sm_100a` | Blackwell，如 B200、GB200 中的 GPU | 部分矩阵内核使用 `tcgen05` 指令与专用张量内存 TMEM。检查构建产物是否面向该目标 |
| 10.3，`sm_103` | Blackwell Ultra，如 B300、GB300 中的 GPU | 选 vLLM 镜像时查算子对 CC 10.3 的支持；驱动和 B200 都使用开放模块，但算子的编译目标仍需单独核对 |
| 12.0，`sm_120` / `sm_120a` | RTX PRO 6000 **Blackwell** 系列、RTX 5090 | 这条 Blackwell 产品线使用适配自身的矩阵指令路径，如 `mma.sync` 相关变体。针对 B200 编写的特化内核需要另查 SM120 实现 |
| 8.9，`sm_89` | RTX 6000 **Ada**、RTX 4090 | 名称相近的 RTX 6000 Ada 属于另一代 GPU；找镜像时要带完整型号 |
{.wide}

`a` 后缀表示使用架构专有特性。比较兼容性时要看具体目标和指令；`sm_100a` 的机器码不会因为 120 数字更大就能在 RTX 5090 上执行。某些工具链还用 `f` 表示同一架构家族内的特性，适用范围以对应工具链说明为准（参考 [NVIDIA Blackwell 兼容性指南](https://docs.nvidia.com/cuda/blackwell-compatibility-guide/index.html) · [PTX 指令集](https://docs.nvidia.com/cuda/parallel-thread-execution/)）。

## 2.2 为什么 PyTorch 认卡，模型仍可能启动失败 {#cubin-ptx}

CUDA 程序可以携带 **cubin**（包含设备可执行的机器指令，通常称 SASS），也可以携带 **PTX**（虚拟指令）。运行时会选兼容的 cubin，或在驱动支持该 PTX 版本和目标特性时即时编译（JIT）。一个镜像里的 PyTorch、注意力后端、量化矩阵乘和 MoE 扩展可能分别构建。普通张量运算成功，只证明了该次运算经过的路径（参考 [NVIDIA 编译与运行兼容规则](https://docs.nvidia.com/cuda/blackwell-compatibility-guide/index.html)）。

在 GPU 服务器上先查驱动和拓扑，再到运行模型的同一个 Python 环境执行第三条命令。容器部署时，第三条应在容器内运行：

```bash {title="检查驱动、拓扑与 PyTorch 可见设备"}
nvidia-smi
nvidia-smi topo -m
python -c "import torch; print('torch', torch.__version__, 'build CUDA', torch.version.cuda); print([(i, torch.cuda.get_device_name(i), torch.cuda.get_device_capability(i)) for i in range(torch.cuda.device_count())])"
```

- `nvidia-smi` 显示驱动、设备、显存和正在占用显存的进程。页首 CUDA Version 表示驱动支持的 CUDA 版本上限；查看本地编译器用 `nvcc --version`，仅运行预编译程序的镜像也可能没有 `nvcc`。
- `torch.version.cuda` 给出当前 PyTorch 构建所用的 CUDA 版本。若容器内设备列表为空，先查设备映射和容器运行时；若显示 `(12, 0)` 而启动时报 kernel 错误，记录**首个失败算子、后端、精度及镜像版本**。
- `nvidia-smi topo -m` 展示 GPU 间路径。TP 或 EP 频繁交换数据时，同样的卡数在不同互连拓扑下可能产生不同延迟。

## 2.3 不同 GPU 怎样安装 NVIDIA 官方驱动 {#nvidia-driver}

> [!IMPORTANT] 选型三步原则
> **先看 GPU 完整型号，再选操作系统，最后核对模型镜像的 CUDA 要求。** 例如四张 RTX PRO 6000 Blackwell 在原生 Ubuntu 上由同一套 NVIDIA 开放内核模块驱动；一张 V100 要选仍支持 Volta 的专有内核模块；同一张 RTX 5090 换到 WSL2，驱动则装在 Windows 宿主机。这三种情况的安装入口不同（见 [NVIDIA 内核模块选型](https://developer.nvidia.com/blog/nvidia-transitions-fully-towards-open-source-gpu-kernel-modules/) · [CUDA on WSL](https://docs.nvidia.com/cuda/wsl-user-guide/index.html)）。

### 第一步：按 GPU 型号查 `.run` 安装参数 {#driver-matrix}

RTX PRO 6000 Blackwell 使用 `sudo ./NVIDIA-Linux-x86_64-*.run -m=kernel-open`。下表面向原生 Linux，前三列用来查型号，最后一列是放在 `.run` 文件名后面的参数。`x86_64` 指宿主机 CPU 架构，可用 `uname -m` 确认；下载时还需在所选驱动版本的 *Supported Products* 中核对完整型号（见 [NVIDIA 安装器参数](https://download.nvidia.com/XFree86/Linux-x86_64/580.95.05/README/kernel_open.html)）。

| GPU 型号（常见示例） | 架构 | 能用 `-m=kernel-open` 吗？ | 应使用的参数或安装方式 |
| --- | --- | --- | --- |
| **RTX PRO 6000 Blackwell**（工作站版、Max-Q、服务器版）；GeForce RTX 5090、5080、5070 Ti、5070、5060 Ti、5060 | Blackwell | **必须使用开放模块** | `-m=kernel-open` |
| **B300**（HGX B300 / DGX B300，x86_64 主机） | Blackwell Ultra | **必须使用开放模块** | `-m=kernel-open`；八卡 NVSwitch 系统还需配套的 Fabric Manager 和 NVLSM |
| B100、B200（x86_64 HGX 平台） | Blackwell | **必须使用开放模块** | `-m=kernel-open`；八卡 NVSwitch 系统按整机要求配置 Fabric Manager 和 NVLSM |
| **H20、H20-3e**；H20 NVL16 | Hopper | **可以，推荐使用开放模块** | `-m=kernel-open`；按 HGX 八卡或 MGX NVL16 的实际底板配置互连服务 |
| H20 BFX（发行说明中也写作 H20BFX） | Blackwell | **必须使用开放模块** | `-m=kernel-open`；下载时查 H20 BFX 对应的系统支持清单 |
| H100、H200、H800 | Hopper | **可以，官方推荐** | `-m=kernel-open` |
| RTX 4090、4080、4070、4060；**RTX 6000 Ada**；L4、L40、L40S | Ada | **可以，官方推荐** | `-m=kernel-open` |
| RTX 3090、3080、3070、3060；**RTX A6000**；A100、A800、A40、A10 | Ampere | **可以，官方推荐** | `-m=kernel-open` |
| RTX 2080 Ti、2080、2070、2060；GTX 1660、1650；**Quadro RTX 6000**；T4 | Turing | **可以，官方推荐** | `-m=kernel-open` |
| Tesla V100、TITAN V | Volta | **不能** | 选支持该型号的 R580 专有模块安装包，使用 `-M=proprietary` |
| Tesla P100、P40、P4；GTX 1080 Ti、1080、1070、1060；Quadro P6000 | Pascal | **不能** | 支持该型号的 R580 安装包，使用 `-M=proprietary` |
| Tesla M40、M60；GTX 980、970 | Maxwell | **不能** | 支持该型号的 R580 安装包，使用 `-M=proprietary` |
| Tesla K80 | Kepler | **不能** | 选明确列出 K80 的 R470 数据中心驱动，直接运行该 `.run`，无需模块类型参数 |
| GH200、GB200、**GB300 NVL72**（Grace CPU 主机） | Grace Hopper / Grace Blackwell / Grace Blackwell Ultra | **必须使用开放模块** | `uname -m` 为 `aarch64` 时选平台支持的 ARM64/SBSA 驱动；采用官方独立安装器时用 `sudo sh ./NVIDIA-Linux-aarch64-*.run -m=kernel-open` |
| Jetson AGX Orin、Orin NX、Orin Nano | Jetson 嵌入式平台 | **此命令不适用** | 用对应开发板的 JetPack / Jetson Linux 安装驱动 |
{.wide}

**三种 x86_64 命令对照**（开放模块使用小写 `-m` 选择构建目录；R580 专有模块使用大写 `-M` 选择模块类型；参考 [R580 模块选项](https://download.nvidia.com/XFree86/Linux-x86_64/580.95.05/README/kernel_open.html) · [R470 安装说明](https://download.nvidia.com/XFree86/Linux-x86_64/470.256.02/README/installdriver.html)）：

| 如果你的卡是 | 实际执行的命令 |
| --- | --- |
| H20、H20-3e、HGX B300、B200、RTX PRO 6000 Blackwell、RTX 4090、A100、T4 等 x86_64 开放模块机型 | `sudo ./NVIDIA-Linux-x86_64-*.run -m=kernel-open` |
| V100、P100、M40 等表中 R580 专有模块机型 | `sudo ./NVIDIA-Linux-x86_64-580.*.run -M=proprietary` |
| 使用相应 R470 数据中心安装包的 K80 | `sudo sh ./NVIDIA-Linux-x86_64-470.*.run` |

表中的“开放”指 NVIDIA 官方提供的 Linux GPU **内核模块**，与 Linux 社区的 Nouveau 驱动是两个项目。多张同型号卡只装一套驱动；混插时必须找同时覆盖全部型号的**同一分支和模块类型**（例如 V100 要专有模块、RTX 5090 要开放模块，无法在同一原生 Linux 驱动栈下同时使用，需分机部署；参考 [架构与末代驱动分支表](https://docs.nvidia.com/datacenter/tesla/drivers/latest/cuda-toolkit-driver-and-architecture-matrix.html) · [JetPack 安装说明](https://docs.nvidia.com/jetson/jetpack/install-setup/index.html)）。

### 第二步：确认宿主机、驱动现状和镜像要求 {#host-preflight}

在**原生 Linux 宿主机**运行下列只读命令（若缺少 `lspci` 先安装 `pciutils`），记录设备 ID、发行版、CPU 架构与当前内核：

```bash {title="宿主机只读基线检查"}
lspci -nnk -d 10de:
cat /etc/os-release
uname -m
uname -r
command -v nvidia-smi && nvidia-smi -L
```

- **已有驱动且每张卡可见**：记录版本并与目标镜像发布说明比对。例如 CUDA 13.x 的小版本兼容起点为 R580，CUDA 12.x 为 R525。大分支只是初筛条件，精确最低版本、PTX 即时编译和新特性可能要求更高的驱动（见 [CUDA 小版本兼容条件](https://docs.nvidia.com/deploy/cuda-compatibility/minor-version-compatibility.html)）。
- **驱动、CUDA Toolkit 与容器工具分层**：驱动装在宿主机；Toolkit 提供 `nvcc` 等开发工具；NVIDIA Container Toolkit 把宿主 GPU 暴露给容器。使用预构建 vLLM 镜像时，镜像已自带用户态运行库，仅为启动镜像通常无需在宿主机安装完整 CUDA Toolkit（见 [Container Toolkit 安装前提](https://docs.nvidia.com/datacenter/cloud-native/container-toolkit/latest/install-guide.html)）。
- **已有生产任务**：将升级与重启安排在维护窗口，从 APT/DNF 切换为 `.run` 前先按原方式卸载冲突驱动包（见 [NVIDIA 安装方式选择](https://docs.nvidia.com/datacenter/tesla/driver-installation-guide/latest/choose-an-installation-method.html)）。

### Ubuntu 实操：官网 `.run` 驱动编译安装 {#ubuntu-runfile}

> [!NOTE] H20 / B300 选包示例
> 例如 Linux 数据中心驱动 **580.178.04** 的发行说明列出了 HGX H20 八卡、HGX H20-3e 八卡及 HGX B300 八卡（见 [580.178.04 支持清单](https://docs.nvidia.com/datacenter/tesla/tesla-release-notes-580-178-04/index.html) · [H20 平台支持](https://docs.nvidia.com/datacenter/cloud-native/gpu-operator/26.3/platform-support.html)）。在整机和系统匹配的 x86_64 主机上，完成依赖准备后第 4 步可写成 `sudo sh ./NVIDIA-Linux-x86_64-580.178.04.run -m=kernel-open`。生产环境仍应以服务器厂商验证的版本为准。

以下以 **RTX PRO 6000 Blackwell、原生 Ubuntu 24.04、x86_64、GCC 13** 为例，四张同型号 GPU 执行一次即可：

1. **下载并校验与型号匹配的驱动文件**：在 [NVIDIA 官方驱动下载](https://www.nvidia.com/en-us/drivers/) 按 GPU 完整型号和 Linux 64-bit 搜索并核对 *Supported Products*，选择以 `NVIDIA-Linux-x86_64-` 开头的独立驱动安装器（不要误选包含 Toolkit 的 `cuda_…_linux.run`）。

   ```bash {title="赋予权限并校验自解压包完整性"}
   ls -lh ./NVIDIA-Linux-x86_64-*.run
   chmod u+x ./NVIDIA-Linux-x86_64-*.run
   ./NVIDIA-Linux-x86_64-*.run --check
   ```

2. **安装与当前运行内核匹配的编译依赖**：`$(uname -r)` 对应当前运行内核。核对内核编译器、默认 GCC 与头文件目录；若内核用 GCC 13 而默认 `gcc` 指向其他版本，第 4 步可在命令开头用 `sudo env CC=/usr/bin/gcc-13 CXX=/usr/bin/g++-13` 指定。

   ```bash {title="安装编译依赖并核对工具链"}
   sudo apt update
   sudo apt install -y gcc-13 g++-13 make build-essential dkms linux-headers-$(uname -r)

   cat /proc/version
   gcc --version
   ls -ld "/lib/modules/$(uname -r)/build/"
   ```

3. **释放 GPU 并处理 Nouveau / Secure Boot**：停止占用 GPU 的服务与容器；桌面机切到文本终端或停掉 `display-manager`。用 `lspci -nnk -d 10de:` 检查绑定，若为 `nouveau` 则先禁用 Nouveau、重建 initramfs 并重启；启用 Secure Boot 时需让内核信任模块签名密钥（见 [NVIDIA 安装器说明](https://download.nvidia.com/XFree86/Linux-x86_64/580.95.05/README/installdriver.html)）。

4. **运行官网安装器**：Blackwell 机型使用开放内核模块（安装器询问 DKMS 时建议注册）。若目标卡是 V100 / P100 等旧卡，先选支持该型号的 R580 专有包并改用 `-M=proprietary`。

   ```bash {tab="Blackwell / 开放模块机型" group="driver-run" value="open"}
   sudo ./NVIDIA-Linux-x86_64-*.run -m=kernel-open
   ```
   ```bash {tab="V100 / P100 专有模块机型" value="proprietary"}
   sudo ./NVIDIA-Linux-x86_64-*.run -M=proprietary
   ```

5. **重启并验收**：维护窗口执行 `sudo reboot`，重新登录后核对 `Open Kernel Module` 字样、四张物理卡及 DKMS 状态。

   ```bash {title="重启后检查驱动与 DKMS"}
   cat /proc/driver/nvidia/version
   nvidia-smi -L
   nvidia-smi
   dkms status
   ```
{.steps}

安装器报错时先查 `/var/log/nvidia-installer.log` 中最早的构建或加载错误；如需卸载回退，停用 GPU 后运行 `sudo nvidia-uninstall`。

### Windows、Windows Server 与 WSL2 {#windows-wsl2}

1. **取得完整型号**：打开“设备管理器 → 显示适配器”（若仅显示 Microsoft 基本显示适配器，查看“属性 → 详细信息 → 硬件 ID”中的 `VEN_10DE` / `DEV_…`），并用 `winver` 确认系统版本。
2. **从官网手动选产品**：GeForce 桌面卡与 Laptop GPU 分开选；专业工作站查 NVIDIA RTX / RTX PRO 的 RTX Enterprise 分支；Windows Server 计算卡查 Data Center 类别并核对支持清单（见 [NVIDIA Windows 安装指南](https://docs.nvidia.com/datacenter/tesla/driver-installation-guide/latest/windows.html)）。
3. **安装与确认**：运行签名安装程序并重启，在 PowerShell 执行 `nvidia-smi -L` 和 `nvidia-smi` 核对卡数与版本。
4. **WSL2 使用 Windows 驱动**：在 PowerShell 用 `wsl -l -v` 确认为版本 2 后，进入 WSL 运行 `/usr/lib/wsl/lib/nvidia-smi -L`。WSL 内跳过原生 Linux `.run` 与 DKMS 步骤；如需在 WSL 编译 CUDA，按官方指南仅安装 `cuda-toolkit-X-Y`。
{.steps}

### 多卡、Docker 与 vLLM：安装后的分层验收 {#layered-verify}

**第一层：验收宿主机**（四卡案例应看到 4 个物理 GPU 与 4 个不同 PCI 总线地址；`modinfo -F license nvidia` 辅助核对模块类型，参考 [NVIDIA 内核模块说明](https://docs.nvidia.com/datacenter/tesla/driver-installation-guide/latest/kernel-modules.html)）：

```bash {title="记录宿主机 GPU 基线"}
nvidia-smi -L
nvidia-smi --query-gpu=index,name,pci.bus_id,driver_version,memory.total --format=csv
cat /proc/driver/nvidia/version
```

**第二层：验收容器运行时**（按 [Container Toolkit 官方指南](https://docs.nvidia.com/datacenter/cloud-native/container-toolkit/latest/install-guide.html) 安装 `nvidia-container-toolkit` 后配置 Docker 并跑最小测试）：

```bash {title="配置 Docker NVIDIA 运行时并做最小测试"}
sudo nvidia-ctk runtime configure --runtime=docker
sudo systemctl restart docker
sudo docker run --rm --runtime=nvidia --gpus all ubuntu nvidia-smi
```

**第三层：验收多卡基础计算**（在带 CUDA 版 PyTorch 的目标镜像内运行，正常时每张卡返回 `16.0`；随后再按 [第 7 章](/docs/concepts/07-bench-and-verify/) 做真实模型请求验收）：

```python {title="多卡矩阵乘最小计算验证"}
import torch

count = torch.cuda.device_count()
if count == 0:
    raise SystemExit("当前容器未发现可用 GPU")
for i in range(count):
    a = torch.ones((16, 16), device=f"cuda:{i}")
    print(i, torch.cuda.get_device_name(i), (a @ a)[0, 0].item())
```

**HGX H20 与 HGX/DGX B300 的 NVSwitch 互连验收**：HGX H20 八卡采用第三代 NVSwitch，需安装与驱动版本匹配的 Fabric Manager；HGX/DGX B300 八卡采用第四代 NVSwitch，还需 NVLSM（由 Fabric Manager 按平台拉起，见 [Fabric Manager 用户指南](https://docs.nvidia.com/datacenter/tesla/fabric-manager-user-guide/)）。服务应为 `active`，每卡 Fabric 状态应为 `State: Completed` / `Status: Success`：

```bash {title="NVSwitch Fabric Manager 验收"}
sudo systemctl enable --now nvidia-fabricmanager
systemctl status nvidia-fabricmanager --no-pager
nvidia-smi -q | grep -A 8 '^[[:space:]]*Fabric$'
sudo journalctl -u nvidia-fabricmanager -b --no-pager | tail -n 50
```

### 驱动安装故障速查 {#driver-debug}

| 现象 | 如何定位 | 接下来做什么 |
| --- | --- | --- |
| `lspci` 完全看不到预期 GPU | 在物理宿主机核对卡数和 PCI ID；虚拟机核对直通或 vGPU 分配 | 先解决硬件枚举或虚拟化分配，再安装目标环境对应的驱动 |
| 重启后驱动模块未加载 | 用 `lspci -nnk -d 10de:` 查看绑定，运行 `sudo journalctl -k -b` 查签名、构建或设备错误 | 密钥拒绝查 Secure Boot 与 MOK；DKMS 失败核对当前内核与头文件；绑定到 Nouveau 则禁用冲突驱动 |
| `Failed to initialize NVML: Driver/library version mismatch` | 对比 `cat /proc/driver/nvidia/version` 与 `.run` 文件名版本 | 刚升级时先按计划重启；仍有冲突再排查残留的另一套安装来源 |
| 宿主机正常，Docker 报无法选择 GPU 驱动 | 用最小容器命令复现，核对 Toolkit、Docker 运行时和 GPU 设备声明 | 最小容器通过后，再检查 Compose 实际展开的配置及镜像要求 |
| 容器报告 `unsatisfied condition: cuda>=…` 或驱动版本不足 | 记录镜像标签、CUDA 要求和宿主机的确切驱动版本 | 选择同样支持该 GPU 的合适驱动分支，或改用兼容的镜像版本 |
| 简单矩阵乘成功，vLLM 报 `no kernel image` | 记录失败扩展、量化格式、实际 CC 和镜像版本 | 回看 [2.2 节](#cubin-ptx)，查扩展是否包含该架构的可执行代码或兼容 PTX |
{.wide}
