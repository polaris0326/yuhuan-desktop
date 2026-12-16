# 桌面玉环

一只住在 Windows 桌面上的猫。你打字时，玉环偶尔伸出两只爪子跟着敲。她也会自己找球玩、喝水、蜷起来睡觉。想陪她玩时，长按猫身就能摸摸头，或者带她进猫屋追逐。

**[下载 Windows x64 安装版](https://github.com/polaris0326/yuhuan-desktop/releases/download/v0.9.6/Yuhuan-0.9.6-x64-Setup.exe)**　·　**[下载便携版](https://github.com/polaris0326/yuhuan-desktop/releases/download/v0.9.6/Yuhuan-0.9.6-x64-Portable.zip)**　·　[全部发布附件](https://github.com/polaris0326/yuhuan-desktop/releases/tag/v0.9.6)

![五套玉环外观](五套外观.png)

## 三点，陪我玩

[观看 48 秒短片](https://github.com/polaris0326/yuhuan-desktop/releases/download/v0.9.6/Yuhuan-0.9.6-Demo.mp4)　·　[下载内嵌短片的 PowerPoint](https://github.com/polaris0326/yuhuan-desktop/releases/download/v0.9.6/Yuhuan-0.9.6-Demo.pptx)　·　[放映说明与检查记录](design/0.9.6/放映与验收.md)

![玉环在桌边跟敲、拍球、追小鼠和入睡](design/0.9.6/短片分镜.jpg)

## 第一次见面

1. 已有旧版时，右击托盘猫脸退出。安装版运行安装程序即可。便携版请完整解压，保留同目录的 YuhuanPulse.dll，再运行「桌面玉环.exe」。
2. 直接拖动可换位置，长按约半秒打开陪玩面板。右击猫身或托盘图标可换外观、调大小、设置自发活动和开机启动。桌面巡航默认关闭。
3. 选「小鼠」进入追逐，方向键移动，空格跳跃。换成小鸟时用空格扑翼，逗猫绳由鼠标控制。Tab 切换六个场景，F1 至 F5 更换外观。

| 常用操作 | 入口 |
| --- | --- |
| 隐藏或唤回 | Ctrl + Alt + H |
| 开关额外互动手势 | Ctrl + Alt + Y |
| 迁移个人偏好 | 右击玉环，进入「桌面设置」，导出或导入 .yuhuan 文件 |

安装版和便携版共用同一账户的设置。两者均未附数字签名，可用 [SHA-256 清单](SHA256SUMS.txt) 校验下载的文件。[完整使用说明](使用说明.md)中还有互动、关卡和猫叫来源。

## 0.9.6 动作更新

五套外观分别调整了抬爪、翻掌与落爪的弧度。吃喝时区分碗的前沿、后沿和口鼻，玩玩具时按实际接触位置调整前爪遮挡。

[看 25 秒新旧对比](https://github.com/polaris0326/yuhuan-desktop/releases/download/v0.9.6/Yuhuan-0.9.6-Motion-Review.mp4)　·　[招手](design/0.9.6/招手对照.jpg)　·　[吃喝](design/0.9.6/吃喝分层.jpg)　·　[玩具](design/0.9.6/玩具分层.jpg)

## 开发

用 Godot 4.7 打开 [项目](项目/project.godot)。[构建说明](安装工程/构建说明.md)包括原生扩展、安装包、便携包与自检步骤。[历史动作回放包](https://github.com/polaris0326/yuhuan-desktop/releases/download/v0.9.6/Yuhuan-0.9.4-Review.zip)保留 0.9.4 的逐帧素材，供对照使用。

[场景设计](design/关卡与动作.md)　·　[产品演示分镜](design/0.9.6/创意与分镜.md)　·　[Godot 许可与第三方声明](GODOT-LICENSES.txt)
