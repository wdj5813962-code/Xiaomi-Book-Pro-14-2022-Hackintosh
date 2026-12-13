# 小米 Book Pro 14 2022 · TM2117

在 Intel Core i5-1240P 和三星 OLED 内屏上运行 macOS Tahoe 的适配记录。主要成果是 WhateverXe 0.8.7 的内屏冷启动补丁。使用它以后，测试机可以从跑码结束后黑屏的状态进入桌面。

**这是供同配置用户研究和自行构建的源码仓库。没有可直接替换的完整 EFI。睡眠唤醒黑屏仍未解决。**

## 测试环境与结果

| 部件 | 测试机 | 进展 |
| --- | --- | --- |
| 系统 | Tahoe 26.7.3 / 25G342，OpenCore 1.0.8 | 已进入桌面，保留 Windows 双系统 |
| 核显 | Iris Xe 80 EU，8086:46A6 | 定制 WhateverXe 可点亮内屏。未单独验证完整 Metal 功能 |
| 内屏 | Samsung SDC416A，2880 × 1800 OLED | 冷启动正常。睡眠后系统有响应，屏幕仍可能全黑 |
| 音频 | Senary 14F1:1F86，HDAS | 内置扬声器出声。音量滑块曾无效，修正开关待复测 |
| 触控 | GXTP7936 触屏 / GXT7863 触控板 | 触屏资源补丁与 I2C1 轮询仍在测试 |
| 无线 | Intel AX211 | 使用实验性 ForbiddenItlwm，连接稳定性未验证 |
| 电池与 CPU | SMCBatteryManager / RestrictEvents | 已配置，显示结果待复核 |

## 从源码构建 OLED 驱动

[补丁](patches/samsung-oled.patch)针对 eDP 链路速率解析和首次设置显示模式时的面板电源时序。基线是 [WhateverXe 0.8.7](https://github.com/b00t0x/WhateverXe/tree/9092eb48c4865df1136d5f472339ae5c8c735e5c)。其他面板和固件可能黑屏。请先保留可启动的备用 U 盘。

在装有 Xcode Command Line Tools、Git、Python 3.9+ 的 Intel Mac 上，从仓库根目录执行以下命令。

```bash
python3 tools/build.py
```

脚本会下载固定版本的 WhateverXe、MacKernelSDK 和 Lilu，校验 SHA-256，在临时目录应用补丁，运行上游显示测试并编译。生成的 `WhateverXeOLED.kext` 放在当前目录，内部可执行文件仍叫 `WhateverXe`。脚本不会挂载或写入 EFI。离线构建可将 `TM2117_CACHE` 指向包含 WhateverXe.zip、MacKernelSDK.zip 和 Lilu.zip 的目录，归档必须符合脚本中的摘要。

## 组装与验证

1. 从 [OpenCorePkg 1.0.8](https://github.com/acidanthera/OpenCorePkg/releases/tag/1.0.8) 建立独立的测试 U 盘。使用 OpenRuntime.efi 和 [OpenHfsPlus.efi](https://github.com/acidanthera/OcBinaryData/tree/master/Drivers)。不要覆盖 Windows Boot Manager。
2. 用 ACPICA 的 `iasl` 编译 [ACPI](ACPI) 下三份 DSL，例子见下方。再从 OpenCore 的 Docs/AcpiSamples/Binaries 取 SSDT-PLUG-ALT.aml 和 SSDT-AWAC-DISABLE.aml。五份 AML 放在 EFI/OC/ACPI。
3. 复制 [配置模板](OpenCore/config.example.plist) 为本地 config.plist。自行生成 MacBookPro16,1 对应的 SystemSerialNumber、SystemUUID、MLB 和 ROM。模板已清空这些标识，不能直接使用。不要将自己的配置提交到公开仓库。
4. 按模板 Kernel → Add 的顺序补齐驱动及插件。测试机使用 [Lilu 1.7.2](https://github.com/acidanthera/Lilu/releases)、[VirtualSMC 1.3.8](https://github.com/acidanthera/VirtualSMC/releases) 及 SMCBatteryManager、[NVMeFix](https://github.com/acidanthera/NVMeFix)、[RestrictEvents](https://github.com/acidanthera/RestrictEvents)、[VoodooPS2](https://github.com/acidanthera/VoodooPS2)、[VoodooI2C](https://github.com/VoodooI2C/VoodooI2C)、[VoodooI2CHID](https://github.com/VoodooI2C/VoodooI2CHID) 和 [ForbiddenItlwm](https://github.com/retropineaple/ForbiddenItlwm/releases)。核对所有 BundlePath、ExecutablePath 和 PlistPath。
5. 核显只加载一份定制驱动。测试环境配套 [WhateverXe Graphics 0.4.6](https://github.com/b00t0x/WhateverXe-Graphics/releases) 与 [AMFIAnchor 0.1.2 和 Injector](https://github.com/b00t0x/AMFIAnchor/releases/tag/0.1.2)。安装前按上游说明核对系统构建号。模板使用降低部分 SIP 保护的 `03080000`，并禁用 OpenCore SecureBootModel。请先评估风险，不要直接套用到主力系统。
6. 声卡使用 [VoodooHDA_BL 3.7.1 alpha](https://github.com/CloverHackyColor/VoodooHDA/releases/tag/v3.7.1-alpha)。不要同时加载 AppleALC。可在该 kext 的 Contents/Info.plist 中将 IOKitPersonalities → VoodooHDA → VoodooHDAEnableVolumeChangeFix 设为布尔值 true 进行音量测试。首次播放前调低音量，避免使用耳机。
7. 使用同版本 ocvalidate 检查配置。先从 U 盘测试并确认备用启动路径可用。校验通过只说明配置结构符合要求。

```bash
for file in ACPI/*.dsl; do iasl "$file" || exit 1; done
ocvalidate OpenCore/config.example.plist
```

**机型限制**　模板包含 XMCC2117 专用的 FACP 重置补丁和 DSDT 触屏方法重命名。请核对原表长度、OEM Table ID、匹配次数和设备路径。触屏的重命名与 SSDT-TM2117-TPL1 必须配套启停。不同 BIOS 版本应重新检查，其他机器不要直接套用。

## 睡眠唤醒实验

测试机尝试 `-nodisplaysleepDC6 -noDC9 dc6config=0` 后仍会黑屏，因此模板没有保留这组参数。相关讨论见 [WhateverXe #63](https://github.com/b00t0x/WhateverXe/issues/63) 和 [#192](https://github.com/b00t0x/WhateverXe/issues/192)。不同 GPU 代际的寄存器补丁不能直接互用。

[Wake.command](tools/Wake.command) 是未完成真机验证的单次实验。保存工作、断开外接显示器，在 macOS 终端运行 `bash tools/Wake.command`。它会调用本机 clang 编译临时程序，等待唤醒通知，尝试切换相近显示模式并恢复原模式。若系统或显示服务没有响应，程序可能无法执行。可在睡眠前按 Control+C 取消。报告保存在桌面或主目录，分享前请清除个人信息。

## 许可与贡献

本项目原创部分采用 [BSD-3-Clause](LICENSE)。[WhateverXe](licenses/WhateverXe.txt) 补丁涉及的上游代码和 [OpenCorePkg](licenses/OpenCorePkg.txt) 衍生配置、EC 表保留各自许可。其他依赖请从上游获取。本仓库不分发 macOS、第三方驱动二进制、原始固件表或个人 EFI。

欢迎报告 BIOS 版本、面板型号、macOS 构建号、冷启动和唤醒结果。请勿上传整份 EFI、序列号、ROM、UUID 或未经脱敏的日志。
