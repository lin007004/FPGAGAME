# 暴走计划 FPGA 版

适用于科大数字电路实验 2026 Lab8 的 VGA 游戏设计方向。当前构建目标为 Nexys A7-100T，芯片为 XC7A100T-1CSG324C。

## 上板操作

把 VGA 显示器接到开发板的 VGA 口。使用电脑下载时，打开 Vivado Hardware Manager，选 Open Target → Auto Connect，在识别到 xc7a100t 后选 Program Device，再选择 `bitstream/riot_nexys_a7_100t.bit`。如用 Digilent Adept，可在自动识别板卡后选中 FPGA 栏加载同一文件。

把有线 USB 键盘插到开发板的 USB HOST 大口 J5。电脑和开发板之间的 JTAG 下载线接 PROG/UART 口。如果用 U 盘加载游戏，配置完成后拔下 U 盘，再将键盘接到 J5。

也可以用已有的 FAT32 U 盘或 microSD 卡。把 100T 的 .bit 作为根目录下唯一的 .bit 文件，接入板上对应接口。JP1 选 USB/SD，JP2 选 USB 或 SD，按 PROG。配置完成后看 DONE 灯和 VGA 画面。具体跳线位置按板上丝印或手册第 2.3 节核对。

这两种方式配置的是 FPGA，掉电后需要重新配置。

| 功能 | USB 键盘 | 板载按键 |
| --- | --- | --- |
| 开始或重开 | Enter 或空格 | 中央键 BTNC |
| 移动和转向 | WASD 或方向键 | 上下左右键 |
| 射击 | 空格，长按连发 | 中央键 BTNC，长按连发 |
| 回到标题 | Esc | CPU RESET |

射击方向会跟随角色朝向，斜走时水平方向优先。SW0 关闭为单发，开启为三弹道。LED 0–4 显示剩余生命。LED 5–7 分别表示 BOSS 在场、失败和胜利。

画面顶部从左到右是生命、剩余秒数和击倒数。关卡有 60 秒，余下 30 秒时 BOSS 进场。BOSS 蓄力时闪亮，接着沿选定方向发射三枚子弹。击败 BOSS 通关，生命耗尽或超时失败。

## 电路结构

- `rtl/nexys_riot.v` 同步并消抖板载按键，再合并键盘输入。快速按下的开始或射击指令会保留到下一帧。
- `rtl/ps2_keyboard.v` 接收板上 USB 主控转换出的 PS/2 键码，检查奇校验和停止位。分别记录按下与释放，允许移动时同时射击。
- `rtl/vga_scan.v` 使用 100 MHz 主时钟，每两个周期更新一个 VGA 像素，输出 800×600 的 72 Hz 时序。垂直消隐开始时输出一次游戏更新脉冲。
- `rtl/riot_core.v` 维护标题、战斗、胜利和失败四种状态。在消隐期间依次更新玩家、敌人、子弹和碰撞。四个敌人槽和十二个玩家子弹槽具有有效位，BOSS 占用第一个敌人槽。
- `rtl/riot_display.v` 根据当前像素坐标合成背景、角色、子弹和 HUD。角色像素从 `sprites.mem` 读出，采用 RGB444 和一位透明标记。BRAM 读取延迟与同步信号经过相同的流水线。
- `constraints/nexys_a7.xdc` 约束 100 MHz 时钟和物理输入输出引脚。键盘时钟与数据分别使用 F4 和 B2。

与讲义一样，游戏状态和显示是两个模块。这里直接按扫描坐标合成像素，角色图片存进 BRAM，省去整屏画布的存储和刷写。游戏状态集中在垂直消隐期间更新。

## 构建和仿真

仓库附带已通过 100 MHz 时序检查和 JTAG 启动验证的 100T 键盘版比特流。需要修改角色图像时，可编辑 `art/sprites.json`，再运行 `python scripts/export_sprites.py` 更新 ROM。

从 Vivado 的 Tcl Console 运行 `source {路径/fpga-lab8/scripts/create_vivado.tcl}`，默认建立 100T 的 Vivado 项目。项目创建后点 Generate Bitstream。命令行也可以运行 `vivado -mode batch -source scripts/create_vivado.tcl -tclargs 100t build`。

在 Linux 或 WSL 中，装有 Icarus Verilog 时可运行 `bash scripts/test.sh`。测试覆盖 VGA 一帧时序、游戏逻辑和键盘串行输入。键盘测试从顶层接口送入扫描码，检查开始、组合移动、按住空格连发、松开停火、坏帧恢复及板载按键。

装有 Yosys 和 openXC7 时，可将 `OPENXC7_DIR` 指向已解压工具目录，运行 `bash scripts/build_openxc7.sh 100t`。综合和布线报告在 `build/100t`。50T 需要单独构建，参数用 `50t`。

## 参考

- [Lab8 游戏设计](https://soc.ustc.edu.cn/Digital/2026/lab8/gamedesign/)
- [Lab8 实验练习](https://soc.ustc.edu.cn/Digital/2026/lab8/tasks/)
- [Digilent Nexys A7 手册](https://digilent.com/reference/_media/reference/programmable-logic/nexys-a7/nexys-a7_rm.pdf)
- [Digilent USB 键盘接口与键码](https://digilent.com/reference/_media/reference/programmable-logic/nexys-a7/nexys-a7_rm.pdf#page=16)
- [Digilent 板卡引脚约束](https://github.com/Digilent/digilent-xdc)
- [openXC7 工具链](https://github.com/openXC7/distribution)
