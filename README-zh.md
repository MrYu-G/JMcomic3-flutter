# JMComic3 Flutter

[![版本](https://img.shields.io/github/v/release/MrYu-G/JMcomic3-flutter)](https://github.com/MrYu-G/JMcomic3-flutter/releases/latest)

简体中文 · [English](README.md)

JMComic3 是使用 Flutter 构建界面、内嵌 Rust 后端的漫画阅读器。本仓库维护 Flutter
应用、Android / Windows 平台入口、测试和本地发布工具。当前开发源码为
**v1.8.13+142（尚未发布）**，下文介绍已发布的 **v1.8.11+140**。

## 下载与安装

从 [GitHub Releases](https://github.com/MrYu-G/JMcomic3-flutter/releases/latest)
下载本地构建的发布包。

| 文件 | 用途 |
| --- | --- |
| `Jmcomic3-arm64-v8a-*.apk` | 适用于大多数当前 Android 设备 |
| `Jmcomic3-armeabi-v7a-*.apk` | 适用于需要 32 位 ARM 的 Android 设备 |
| `Jmcomic3-universal-*.apk` | 同时包含 ARM64 与 ARM32，体积更大，不确定架构时使用 |
| `Jmcomic3-windows-x64-*.zip` | 完整解压后运行 `jmcomic3.exe` |
| `SHA256SUMS.txt` / `build-info.json` | 校验下载文件并查看源码、工具链及验证信息 |

- **Windows：** 压缩包中的 EXE、DLL 与 `data` 目录需要一起保留。程序未进行代码签名，
  部分系统需要安装 Visual C++ 运行库。
- **Android：** 本版沿用 v1.7.43+72 起使用的签名，可使用相同 APK 类型覆盖安装
  v1.7.43+72 及后续版本。v1.7.26+55 及更早版本需先备份数据、卸载旧版后再安装。
- **平台范围：** 发布平台为 **Android ARM64 / ARM32 与 Windows x64**；
  其他平台不在本版本的发布范围内。

## 主要功能

- 漫画浏览、搜索、分类、详情、彩色标签和章节目录。
- 收藏、阅读历史、每周必看与评论。
- 普通连续、自由缩放连续、单页和双页阅读，支持阅读方向切换与实际可见页进度保存。
- 离线章节阅读、下载管理、导入导出与 WebDAV 同步。
- 响应式导航、主题、语言和网络线路配置。

版本更新内容见 [CHANGELOG.md](CHANGELOG.md)。

### 已发布的 1.8.11 版本

本版修正发布时间，并整理设置与内部维护逻辑。

- 发布时间使用 API 的 `adddate`；多章节漫画取首章发布日期，跨时区保持原日历日期。
- `update_at` 保留 API 的整本更新时间含义，与发布时间独立显示，不以最新章节时间替代。
- 详情复用列表已有日期，缺失的发布日期异步补充，不阻塞章节和阅读操作；移除 HTML 网页请求。
- 网络分流输入弹窗各自保存输入状态，共用测速状态展示；清除未使用的图片批量回退，
  合并响应转换与 Android 原生编译逻辑。

相关行为回归与 Windows 原生界面检查使用合成数据。本版未执行 Android 设备运行验收。
发布包校验及 Windows 打包、启动验证结果随发布记录于 `build-info.json`。

## 开发与维护

本公开仓库包含 Flutter 与平台入口源码，以及 `android/app/src/main/jniLibs/` 中
预编译的 Android JNI 库。Rust 后端源码位于独立的私有
[jmcomic3-rust-backend](https://github.com/MrYu-G/jmcomic3-rust-backend)
仓库，需要单独获得访问权限。完整重建原生后端需要该仓库源码，仅检出公开仓库无法
完成这一步。发布使用的后端提交记录在 [ci/backend.commit.txt](ci/backend.commit.txt)。

Flutter 版本由 [.fvmrc](.fvmrc) 固定。后端源码、本地工具链、签名密钥和其他构建输出
不提交到本仓库；已跟踪的 Android JNI 库是明确保留的例外。Android 构建可使用这些
现有后端二进制文件，但这不能验证后端源码修改。

没有私有后端权限也可以贡献文档、翻译、界面和测试。贡献流程及公开仓库可执行的
检查见 [CONTRIBUTING.md](CONTRIBUTING.md)。

### 仓库结构

| 路径 | 内容 |
| --- | --- |
| `lib/` | 应用代码：页面、阅读器、桥接调用、设置与本地化 |
| `android/`、`windows/` | 平台入口与原生桥接调用 |
| `test/`、`integration_test/`、`test_driver/` | 单元与控件测试、Android 设备回归 |
| `third_party/` | 内置的 `zoomable_positioned_list` 及本地补丁 |
| `scripts/`、`ci/`、`docs/` | 本地构建工具、版本与后端固定记录、构建和发布规范 |

### 常用检查

使用固定版本的 Flutter SDK，从仓库根目录运行。以下检查不需要私有后端检出，
也不需要加载 `enter_build_env.ps1`：

```powershell
flutter pub get --enforce-lockfile
flutter analyze --no-pub --no-fatal-infos lib test integration_test test_driver
flutter test --no-pub --concurrency=1
```

当前窗口管理依赖使用原生资产，Windows 控件测试需要 MSVC 和 Windows SDK。
完整原生重建与发布验收还需要后端权限和对应平台工具链，详见
[BUILDING.md](docs/BUILDING.md)。按修改范围选择检查，并说明缺少哪些环境条件。

### 文档

- [代码职责与维护](docs/CODE_STRUCTURE.md)
- [参与贡献](CONTRIBUTING.md)
- [报告安全问题](SECURITY.md)
- [MIT 许可证](LICENSE.md)
- [构建与测试](docs/BUILDING.md)
- [分支、PR 与发布规范](docs/RELEASING.md)
- [Android 阅读器回归](integration_test/README.md)

## 引用与致谢

- [ComicSparks/jasmine](https://github.com/ComicSparks/jasmine)：本项目的 Flutter 前端
  基于其代码开发，包括阅读器结构与交互，所用提交为
  [`e514be1`](https://github.com/ComicSparks/jasmine/commit/e514be163ec39a6f9e0d2799580d132324e23470)。
- [hect0x7/JMComic-Crawler-Python](https://github.com/hect0x7/JMComic-Crawler-Python)：
  独立 Rust 后端的移动端 API 协议、请求签名与请求头、登录和域名回退参考；
  本应用没有将该 Python 项目作为运行时依赖。
- `zoomable_positioned_list` 1.1.0：内置的连续阅读组件，保留上游版权和许可证，
  本地补丁见 [PATCHES.md](third_party/zoomable_positioned_list/PATCHES.md)。

详细引用范围和第三方声明见 [REFERENCES.md](REFERENCES.md)。相关项目名称及版权
归各自作者所有，本项目独立维护。

## 统一开源许可证

项目采用 [MIT 许可证](LICENSE.md) 作为默认许可证。第三方代码保留原有版权与许可
声明，具体范围及 Jasmine 来源代码尚未明确的授权状态见 [REFERENCES.md](REFERENCES.md)。
项目许可证不会补授尚未取得的上游权利。

应用访问第三方服务，服务可用性取决于外部站点。软件许可证不授予漫画、封面及其他
第三方内容的使用权利。
