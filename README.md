# 你好，我是玉环

![玉环四爪着地，抬头望向「你好，我是玉环」](design/0.9.7/你好，我是玉环.jpg)

我是一只住在 Windows 桌面上的小公猫。你打字时，我偶尔也跟着敲几下。你忙的时候，我自己找球玩，困了就窝在桌角睡一觉。

**[下载 Windows 安装版（64 位）](https://github.com/polaris0326/yuhuan-desktop/releases/download/v0.9.7/Yuhuan-0.9.7-x64-Setup.exe)**　·　[便携版](https://github.com/polaris0326/yuhuan-desktop/releases/download/v0.9.7/Yuhuan-0.9.7-x64-Portable.zip)　·　[48 秒短片](https://github.com/polaris0326/yuhuan-desktop/releases/download/v0.9.7/Yuhuan-0.9.7-Demo.mp4)　·　[演示 PPT，含视频](https://github.com/polaris0326/yuhuan-desktop/releases/download/v0.9.7/Yuhuan-0.9.7-Demo.pptx)

## 第一次见面

- **摸摸我的头。** 长按我约半秒，选「摸摸头」，听听我的呼噜声。拖动就能换位置。
- **来玩一局。** 长按我，选「小鼠」。用方向键移动，按空格跳。换成小鸟可以扑翼，玩逗猫绳就用鼠标引我跑跳。按 Tab 切换六个场景，按 F1 至 F5 换外观。
- **给我留个角落。** 右击我或托盘里的猫脸，在「陪伴习惯」里选「安静些」。桌面巡航默认关闭。

![跟敲、摸头、独自玩球、换外观、追逐和入睡](design/0.9.7/短片分镜.jpg)

## 桌面玉环 0.9.7

[发行说明](https://github.com/polaris0326/yuhuan-desktop/releases/tag/v0.9.7)　·　[SHA-256 校验值](SHA256SUMS.txt)　·　[使用说明](使用说明.md)

如果旧版还在运行，先右击托盘猫脸退出。安装版可以选择路径、桌面快捷方式和开机启动。便携版请完整解压，保留同目录的 YuhuanPulse.dll，再运行「桌面玉环.exe」。两种版本均未附数字签名，同一用户下共享设置。

| 常用操作 | 入口 |
| --- | --- |
| 隐藏或唤回 | Ctrl + Alt + H |
| 开关额外互动手势 | Ctrl + Alt + Y |
| 迁移个人偏好 | 右击玉环，进入「桌面设置」，导出或导入 .yuhuan 文件 |

这次为五套外观重新对齐嘴线，修复了玉环叫唤时嘴边出现深色块的问题。[查看修复对照](design/0.9.7/口型对照.png)　·　[放映说明和验收记录](design/0.9.7/演示与验收.md)

## 开发

用 Godot 4.7 打开 [项目](项目/project.godot)。[构建说明](安装工程/构建说明.md)包括原生扩展、安装包、便携包和自检步骤。

[场景设计](design/关卡与动作.md)　·　[Godot 许可与第三方声明](GODOT-LICENSES.txt)
