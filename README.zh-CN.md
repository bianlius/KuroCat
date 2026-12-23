# KuroCat · 编译与运行

[← 返回七款皮肤图鉴](README.md)

![内置角色皮肤；一家鼠见动作图](docs/skins/lineup.png)

想使用图中的新增角色，请从本分支获取源码。已经运行本分支的用户可以直接右键点击桌宠，打开 **猫咪皮肤 🐱** 选择角色。

```sh
git clone --recurse-submodules https://github.com/bianlius/KuroCat.git
cd KuroCat
```

以下命令均从仓库根目录开始执行。

## macOS

准备好 Xcode 命令行工具和 CMake，然后运行。

```sh
bash build.sh
open KuroCat.app
```

首次启动时，按提示在 **系统设置 → 隐私与安全性 → 输入监控** 中允许 KuroCat，再从菜单栏重启应用。试着敲几个键，看看桌宠的爪子是否跟着移动。

## Windows

使用带有 C++ 桌面开发工具的 Visual Studio，在 x64 开发者命令提示符中运行。

```bat
cd windows
call build.bat
KuroCat.exe
```

## Linux

Linux 版内置了月亮伊布、谜拟丘、耿鬼、迪莫和一家鼠。在 Debian 或 Ubuntu 上，可以用以下命令安装依赖、编译并启动。

```sh
sudo apt install g++ pkg-config libgtk-3-dev libcairo2-dev libx11-dev libxi-dev
cd linux
bash build.sh
./kurocat
```

有关输入设备权限和安装方式，请参阅 [Linux 安装说明](linux/安装说明.txt)。
