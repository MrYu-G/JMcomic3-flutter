# Android 阅读器设备回归

## 封面、启动展示与标签屏蔽回归

`app_presentation_test.dart` 覆盖启动动画/关闭、减少动画、JM 图标与分页计数；
`tag_block_test.dart` 覆盖封面点击导航/长按/滚动重试（含仍在缓存中的列表项与推荐 Wrap），以及标签读取、等级与冷却锁定、
保存确认、重复提交、账号切换和保存后刷新失败。全部服务响应使用合成夹具，不修改
真实账号的标签屏蔽机会。

```powershell
. .\scripts\enter_build_env.ps1 -Target Windows
flutter test --no-pub integration_test/app_presentation_test.dart -d windows --dart-define=PRESENTATION_CAPTURE_DIR=<仓库绝对路径>/build/checks/cover-startup-tag-block/presentation
flutter test --no-pub integration_test/tag_block_test.dart -d windows --dart-define=TAG_BLOCK_CAPTURE_DIR=<仓库绝对路径>/build/checks/cover-startup-tag-block/tags
```

截图来自实际 Windows Flutter 引擎，涵盖紧凑/宽屏、中英文、暗色和大字体；标签截图目录也保存封面重入后的错误状态。它们不能
替代 Android 设备验证或真实服务写入验收。原生后端更新后先按 BUILDING.md 重建。

## 阅读器

`reader_android_test.dart` 在真实 Android Flutter 引擎上复用
`test/reader_regression_test.dart` 的控件回归。测试覆盖缩放后单指拖动、缩放复原、
正反向连续阅读、图库与奇数双页、快速跳页、可见页进度保存、切章和图片资源释放。
实际数量以本次测试日志为准。

图片与后端响应由确定性夹具提供；设备实际执行手势、布局、帧调度、文件解码和缓存。
此回归无需个人账号，也不代替在线登录、服务器可用性或不同机型验收。
截图直接捕获设备引擎渲染的阅读器 RepaintBoundary，避免调整测试视口后 Android
ImageView 截图等待下一 native 帧而阻塞；截图不包含系统状态栏。

## 前置条件

1. 从仓库根目录加载 `scripts/enter_build_env.ps1` 并运行 `flutter pub get`。
2. 使用 `adb devices` 确认设备在线。默认设备为 `emulator-5556`，本机回归 AVD 为
   `jmcomic3-api35-regression`（Android API 35 / x86_64）。
3. 如需普通模拟器应用，运行 `scripts/build_android_emulator.ps1`，该脚本重建
   x86_64 JNI。集成回归使用自己的测试入口。
4. 同一项目没有其他 Gradle 构建或设备安装任务运行。

```powershell
. .\scripts\enter_build_env.ps1 -SkipVisualStudio
.\scripts\test_reader_android.ps1 -DeviceId emulator-5556
```

脚本构建并安装测试 APK。结束后保留退出阅读器后的进程；继续使用普通应用前应重新
安装普通应用 APK。发布版本在对应 ABI 设备上另行验证安装和签名更新兼容性。

## 输出

脚本的 transcript 和驱动截图保存在 `dist/device-test/`，包括
`reader_android.log`、`reader_exit_memory.txt` 和截图。日志中的 `All tests passed`
及命令退出码是本次结果；同目录历史报告不作为当前测试通过的依据。

退出后的 `dumpsys meminfo` 包含引擎、JNI 和运行时分配，其数值不等于图片缓存容量。
报告、截图及日志按版本归档，避免下次回归覆盖发布证据。
这些文件仅保存在本地被忽略的目录，不提交到 GitHub，也不上传为 Actions 或 Release
附件。自定义输出路径时仍应使用 `build/` 或 `dist/` 下的目录。

## Windows 登录界面回归

`login_layout_test.dart` 在 Windows 原生 Flutter 引擎上复用
`test/login_layout_test.dart`，覆盖输入校验、密码显示、键盘操作、登录与游客请求等待、
失败重试、已保存账号加载、弹窗关闭和紧凑/宽屏布局。界面使用应用主题与中英文文案；
后端调用全部由合成数据拦截，不读取真实账号，也不请求在线服务。

```powershell
. .\scripts\enter_build_env.ps1 -Target Windows
flutter test --no-pub integration_test/login_layout_test.dart -d windows
```

需要本地截图时，追加
`--dart-define=LOGIN_CAPTURE_DIR=<仓库绝对路径>/build/checks/login-layout/native`。
截图来自实际原生引擎的 RepaintBoundary，不含系统窗口边框。紧凑尺寸及键盘 inset
由测试设置，不能替代 Android 真机键盘、系统栏或输入法验收。截图仍只保存在本地；
不提交、不上传。Windows 构建前置条件见 [BUILDING.md](../docs/BUILDING.md)。

## Windows 最新列表分页回归

`browse_pagination_test.dart` 复用分类列表回归，验证空/短首页、连续两页无新增内容自动略过、
第三页手动继续、失败原页重试、末页边界及滚动后跳页显示。略过页仍计入“已加载 N / M 页”，
条目数只计去重后的内容。方法通道使用合成数据，不访问真实账号。
同一入口复用评论分页回归，检查 320 宽度下的中文两倍字体、390 普通尺寸与
1100 英文暗色布局，验证按钮可见、上一页禁用边界及前后翻页请求。

```powershell
. .\scripts\enter_build_env.ps1 -Target Windows
flutter test --no-pub integration_test/browse_pagination_test.dart -d windows
```

追加 `--dart-define=BROWSE_CAPTURE_DIR=<仓库绝对路径>/build/checks/stream-auto-skip/browse`
保存实际引擎截图。紧凑/宽屏 Windows 测试不能替代 Android 设备验收。

## Windows 桌面窗口生命周期回归

`desktop_window_test.dart` 在真实 Windows 引擎中调整当前测试宿主窗口，检查原生尺寸
事件的逻辑像素、配置保存以及注销后不再保存；测试结束恢复原尺寸。配置写入均由
合成通道拦截，不读取或修改个人设置，也不操作其他窗口。

```powershell
. .\scripts\enter_build_env.ps1 -Target Windows
flutter test --no-pub integration_test/desktop_window_test.dart -d windows
```

## Windows 网络设置回归

`network_settings_test.dart` 复用 API/图片分流及代理输入控件回归，检查手动输入的取消、
返回、遮罩关闭、确认保存与重叠弹窗的独立输入；测速覆盖等待、成功和失败，并确认打开
编辑器不会重新测速。代理用例同时检查默认输入对话框的密码隐藏、取消和确认行为。
全部请求使用合成夹具，不访问线上服务、不读写个人网络配置。

同一入口还验证刷新率选项的中英文标签、跟随系统、旧值兼容、取消、保存失败恢复与
退出后完成的请求。Windows 使用模拟显示模式，只验证控件与配置合同；Android 原生
模式切换和实际刷新率仍需在支持相应刷新率的设备上验收。

```powershell
. .\scripts\enter_build_env.ps1 -Target Windows
flutter test --no-pub integration_test/network_settings_test.dart -d windows --dart-define=NETWORK_CAPTURE_DIR=<仓库绝对路径>/build/checks/legacy-refactor/network
```

截图包含宽屏亮色分流列表、手动输入、紧凑暗色测速状态和默认代理输入；实际 Windows
引擎渲染不能替代 Android 输入法或系统栏验收。截图仅保存在本地任务输出目录。

## Windows 漫画详情加载回归

`comic_detail_layout_test.dart` 复用详情控件回归，在原生 Flutter 引擎中检查待完成请求下
的页面框架、返回、失败重试和独立 API 发布日期补充，并复用列表日期与布局回归。
发布时间与更新时间分别断言；后端响应全部来自合成夹具。

```powershell
. .\scripts\enter_build_env.ps1 -Target Windows
flutter test --no-pub integration_test/comic_detail_layout_test.dart -d windows
```

追加 `--dart-define=DETAIL_CAPTURE_DIR=<仓库绝对路径>/build/checks/detail-loading/native`
可保存检查点截图。紧凑/宽屏和中英文状态由测试设置；Windows 截图不代替 Android
设备、系统栏或真实服务验收。截图仅保存在本地输出目录。

## Windows 下载选章、通知与更新回归

`download_selection_layout_test.dart` 复用下载选章、API 通知与更新界面的控件回归，
检查重复提交、失败重试、真实进度与完成状态、后台/遮挡时停止刷新、过期响应竞争，
以及无复选框选择、固定操作区、弹窗上层反馈和安装授权状态。
后端与 Android 安装桥接均使用合成夹具，不访问个人数据或在线服务。

```powershell
. .\scripts\enter_build_env.ps1 -Target Windows
flutter test --no-pub integration_test/download_selection_layout_test.dart -d windows
```

追加 `--dart-define=DOWNLOAD_CAPTURE_DIR=<仓库绝对路径>/build/checks/download-feedback/native`
可保存实际引擎的截图。用例覆盖 320/390 紧凑宽度、700 中等宽度、1100 宽屏、暗色、中英文、
大字体和滚动后的固定操作；
Windows 中的安装权限状态是模拟响应，仍需在 Android 设备上验证系统授权页、拒绝后
重试与安装器交接。APK 仅在用户点击安装后请求权限，已有许可时直接打开系统安装器。

同一入口也复用 `test/download_detail_refresh_test.dart`，验证离线详情与在线详情共用的
流式章节按钮、长标题、上次阅读标记，以及返回后刷新历史。可用
`--name 'offline chapter flow'` 单独运行布局用例；截图仍写入 `DOWNLOAD_CAPTURE_DIR`。

同一入口的 `Legacy component styling` 用例使用临时合成目录，检查新 Material
应用中的旧文件选择组件：亮暗主题、顶栏尺寸、点击效果、关闭与文件选择，以及更新
说明的代码背景色。可用 `--name 'Legacy component styling|Update notifications'`
单独运行；截图仍写入 `DOWNLOAD_CAPTURE_DIR`。Windows 原生渲染可检查这些 Flutter
组件，但不能替代 Android 系统目录选择及权限验收。

## Windows 下载失败文本回归

`download_failure_test.dart` 复用下载卡片和选章页的简略失败文本回归，覆盖紧凑中文
大字体亮色布局与宽屏英文暗色布局。请求由合成数据拦截，不访问账号或在线服务。

```powershell
. .\scripts\enter_build_env.ps1 -Target Windows
flutter test --no-pub integration_test/download_failure_test.dart -d windows --dart-define=DOWNLOAD_FAILURE_CAPTURE_DIR=<仓库绝对路径>/build/checks/reliability-efficiency/native
```

截图来自实际 Windows 引擎，仅保存在本地任务输出目录。紧凑视口不能替代 Android
设备验收。对应的启动顺序和可见性轮询检查在 `test/startup_config_test.dart` 与
`test/download_polling_test.dart` 中运行。

## Windows 沉浸阅读与设置面板回归

`reader_ui_test.dart` 复用阅读器、状态栏与沉浸阅读设置的控件回归，检查紧凑/宽屏下
切换后保存进度、重新打开的偏好、统一设置按钮、预加载入口、中英文与大字体布局。
方法通道和图片均来自合成夹具；未配置的后端通道请求会直接失败，不访问真实数据。

```powershell
. .\scripts\enter_build_env.ps1 -Target Windows
flutter test --no-pub integration_test/reader_ui_test.dart -d windows --name 'quiet|compact reader settings|chapter replacement'
```

追加 `--dart-define=READER_UI_CAPTURE_DIR=<仓库绝对路径>/build/checks/reader-ui/native`
可保存实际引擎截图。内部用例名保留 `quiet`，可见名称为“沉浸阅读 / Immersive reading”。
两项长时轮询检查只在 `flutter test --no-pub test/reader_info_bar_test.dart` 的虚拟时钟
中执行，避免原生测试等待真实分钟数。紧凑 Windows 视口不能替代 Android 设备、
系统栏或系统手势验收。
