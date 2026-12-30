# 更新记录

## v1.8.40+169 — 2026-12-30

- 下载导入现已支持 JM 图片 ZIP 归档（包括本应用导出的 `.jpegs.zip`），导入后可在下载列表中离线阅读。
- Import JM image ZIP archives, including `.jpegs.zip` exports from JMComic3, as offline downloads.
- 优化长章节画廊的缩放控制器回收，减少离屏资源积累和逐页重复重置，并保持连续缩放平移期间的阅读进度稳定。
- Reduce retained zoom-controller resources in long chapter galleries, avoid repeated per-page resets, and keep continuous-reader progress stable while panning zoomed images.
- 更新部分后端接口。
- Update some backend interfaces.

## v1.8.33+162 — 2026-12-22

- 新增「导出命名」设置（支持「代码 + 标题」「仅代码」「仅标题」，默认保持「代码 + 标题」），可在「设置 → 下载与导出」、批量导出页及含未完成导出页直接切换，覆盖全部导出格式，并在开启「导出时重命名」时按所选模式预填默认名称（#44）；更新部分后端接口。
- Add an "Export naming" setting ("Code + Title", "Code only", and "Title only", defaulting to "Code + Title") accessible from Settings → Downloads & Export, Batch export, and Batch export (including unfinished downloads) across all export formats, with matching default input when "Rename on export" is enabled (#44); update some backend interfaces.

## v1.8.31+160 — 2026-12-22

- 漫画详情页标题下方元数据栏新增总页数显示（中英文适配，缺失时自动隐藏）；更新部分后端接口。
- Show total page count in the comic detail header metadata row (localized for Chinese and English, hidden when unavailable); update some backend interfaces.

## v1.8.30+159 — 2026-12-20

- 新增「显示已收藏标记」设置开关（默认开启，位于设置 → 外观与显示），在已收藏漫画的图文卡片与封面上显示橙色书签标（标题叠加模式下位于右上角），结合列表/详情响应状态与本地收藏操作同步更新，并支持在设置中查看加载状态与手动刷新。
- 新增 Android 13+ 系统主题单色矢量图标（Material You / 动态取色自适应图标），支持系统按壁纸主题色与浅色/深色模式统一着色。
- 新增「请求协议」网络设置（自动 / 仅 HTTP/1.1 / 优先 HTTP/2，默认自动），优化 HTTP/1.1 与 HTTP/2 智能切换与异常自动降级，提升弱网及代理环境稳定性；更新部分后端接口。
- 润色中英文界面文案、错误提示与术语一致性，统一支持/发电提示措辞，并完善用户协议与免责声明。
- Add a "Show favorite badges" setting (enabled by default under Settings → Appearance & Display) to display an orange bookmark badge on favorited comic covers and info cards (top-right when titles overlay covers), coordinating list/detail response flags with local favorite updates and manual refresh.
- Add an Android 13+ monochrome adaptive launcher icon vector layer so supported launchers tint the app icon with the system dynamic theme in light and dark modes.
- Add a "Request protocol" network setting (Auto / HTTP/1.1 only / Prefer HTTP/2, defaulting to Auto) with smart HTTP/1.1 and HTTP/2 switching and automatic fallback; update some backend interfaces.
- Polish Chinese and English UI copy, terminology consistency, and supporter prompts, and refine the user agreement and disclaimer.

## v1.8.26+155 — 2026-12-09

- 移除 `window_manager` 依赖及其附带的原生库，改为在 Windows 原生运行器中直接通过 Win32 API 处理窗口尺寸读写与缩放监听，减小 Android 安装包体积并加快构建。
- 新增 Android 首次下载时的通知权限请求、漫画下载进度通知与前台下载服务，支持应用更新在后台继续下载并从通知栏返回安装或重试，保留官方校验与手动安装授权。
- 缓存近期访问过的漫画详情，重复进入同一漫画时不再反复请求，保留浏览记录更新、收藏同步与下拉刷新强制获取最新内容。
- 修复线路保存失败后选中项不一致、导出目录修改失败缺少提示，以及窄屏大字体下评论翻页按钮被截断的问题。
- 迁移到当前 Flutter Material、返回导航、图片解码和滚动 API，更新文件选择、权限与缩放列表依赖，保留现有样式、Windows 文件选择及阅读操作。
- 刷新率设置改为清晰的 Hz 与分辨率选项，补充「跟随系统」，保留旧设置兼容与原有样式。
- 拆分线路设置、弹窗与测速管理，减少阅读器重复计算和退出后残留的图片任务与缓存，精简响应处理与缓存管理。
- 统一全站亮暗主题配色、字重层级与语义色板，区分手机端紧凑交互与桌面端宽屏布局，重做漫画翻页启动页并清理旧按钮与重复操作。
- 并行加载独立的启动配置，合并下载页面的轮询管理，页面被遮挡或应用进入后台时暂停刷新，下载状态以简短文字提示失败阶段。
- 更新部分后端接口，清理旧实现。
- Remove the `window_manager` dependency and its bundled native library, handling Windows window size read/write and resize events directly in the Windows runner with Win32 APIs to reduce Android package size and speed up builds.
- Request Android notification permission on the first download, show comic download progress notifications in a foreground service, and support background Android app-update downloads with notification reopen, cancel, retry and preserved SHA-256 verification and user-driven installation.
- Cache recently viewed comic details to avoid re-requesting on repeated entry while preserving history updates, favorite invalidation and pull-to-refresh.
- Fix route selection after failed saves, missing export-folder error feedback, and clipped comment pagination on narrow screens with large text.
- Migrate to current Flutter Material, back-navigation, image decoding and scrolling APIs, and update file-picker, permission and zoomable-list dependencies while preserving existing styling, Windows file selection and reader interactions.
- Show readable Hz/resolution refresh-rate choices and a System default option, retaining saved-setting compatibility and the existing styling.
- Separate route settings, dialogs and probe management, reduce repeated reader work and lingering image requests/caches after exit, and simplify response/cache handling.
- Unify light/dark color schemes, semantic tones, and typography weights across compact phone and expanded desktop layouts, redesign the comic page-flip startup splash, and remove legacy widgets and duplicate actions.
- Load independent startup preferences concurrently, share visibility-aware download polling, and show brief download failure reasons within the existing status layout.
- Update some backend interfaces and remove obsolete code.

## v1.8.15+144 — 2026-12-06

- 压缩 API 与图片分流弹窗，打开即测速。延迟与地址同行，长地址单行省略，选中线路用底色高亮。
- Make the API and image routing dialogs more compact. Routes test on open, long addresses stay on one line, and the selected route uses a highlight color.

## v1.8.14+143 — 2026-12-06

- 更新部分后端接口，清理旧实现。
- 优化 API 与图片分流弹窗，区分「当前 API」与「全部分流」，完整展示地址，支持按需测速并保留自定义地址。
- 优化数据解析与错误提示，提升兼容性。
- Update some backend interfaces and remove obsolete code.
- Refine API and image routing dialogs with current-API and all-route groups, full addresses, on-demand speed tests and custom address support.
- Improve data parsing, error feedback and compatibility.
- 前后端采用 MIT 作为项目默认许可证，保留第三方版权和许可声明；移除将上游使用约定作为项目自有代码限制的表述。
- Adopt MIT as the default project license in both repositories, preserve third-party notices, and remove wording that applied upstream usage terms as additional restrictions on project-owned code.
- 补充授权状态、贡献指南、安全报告入口和问题、PR 模板；纠正代码来源与私有后端构建范围的说明。
- 完善 GitHub 仓库介绍、主分支与版本标签保护，以及可用的安全设置。
- Add licensing status, contribution and security guides, issue forms and PR templates; clarify source attribution and the private backend build requirements.
- Configure repository metadata, main-branch and version-tag protection, and available security settings.

## v1.8.11+140 — 2026-12-05

- 发布时间改用 API 搜索和列表的 `adddate`，多章节详情按首章取得发布日期；补齐解析与详情传递，跨时区保持原日历日期。
- `update_at` 保留 API 的整本更新时间含义，与发布时间独立显示，不以最新章节时间替代。
- 详情复用列表已有日期，缺失日期异步补充，不阻塞章节与阅读操作；移除 HTML 网页请求。
- 整理网络设置输入与测速组件，隔离每个弹窗的输入状态；清除未使用的图片批量回退和重复整数解析，合并后端响应转换、批量图片结果及 Android 原生编译逻辑。
- Read publication dates from API `adddate`, use the first chapter's publication date for multi-chapter details, and preserve it through lists and details without shifting the calendar day across time zones.
- Keep `update_at` as the API's whole-comic update field, separate from publication, without replacing it with the latest chapter's timestamp.
- Reuse known list dates and fetch missing publication dates asynchronously without delaying chapters or reading controls; remove HTML fetching.
- Share network settings dialogs and probe presentation with independent input state; remove unused image-batch fallback and duplicate integer parsing, and consolidate backend response conversion, batch image results and Android native compilation.

## v1.8.7+136 — 2026-12-04

- 标签屏蔽说明修正为每月可修改一次，以独立说明区解释接口重复结果、应用去重与条目计数差异，优化文字层级与排版；实际资格及下次修改日期仍以服务端为准。
- 最新/分类列表按接口的单页容量计算页数，空页或条目不足不会错误截断；流式加载连续无新增内容时最多自动跳过两页，第三页显示手动下一页按钮，保留去重与失败重试。
- 连续列表保留“已加载 N / M 页”文案，N 包含已略过的重复页；跳页后显示实际目标页码，并返回目标页顶部，继续加载时显示后续页码。
- 操作提示气泡停留时间由 4 秒缩短为 2 秒。
- Explain monthly tag-block edits and add a clearly laid-out information section for duplicate service results and item-count differences after deduplication, while retaining service-owned eligibility and dates.
- Keep browse pagination available after empty or sparse pages; stream loading automatically skips up to two consecutive pages with no new items, then offers a manual next-page button on the third.
- Keep the "Loaded N / M pages" label, including skipped duplicate pages in N, show the actual page after a jump, reset its scroll position, and advance the number as subsequent pages load.
- Shorten transient feedback bubbles from four seconds to two.

## v1.8.6+135 — 2026-12-04

- 封面优先使用所选图片线路，失败时尝试官方备用线路；错误封面单击仍进入详情，保留长按重载与滚动重新进入后的重试。
- 减轻列表页数/项目统计的字号、字重和颜色，启动时显示 JM 标识与轻量翻页动效，“关于”页同步使用 JM 图标。
- 在账号设置中新增标签屏蔽，显示官方等级、冷却状态及下次修改时间；保存前核对全部标签，避免重复提交和账号切换后的误保存。
- Prefer the selected cover route and try known service mirrors after failure. Failed covers keep tap navigation, long-press reload and retry on list reentry.
- Soften list counters and add an animated JM startup identity shared with About.
- Add account tag blocking with server eligibility and cooldown dates, explicit save review and protection against duplicate or stale-account submissions.

## v1.8.3+132 — 2026-12-01

- Add saved Immersive reading (沉浸阅读) controls in Settings and the reader panel to hide battery, time, network and page status while preserving reading progress and controls. Unify reader and preload settings as responsive tiles, with localized save-failure feedback.
- Use title-sized, wrapping chapter chips in download selection, with soft selection colors and full-width singleton rows. Share chapter buttons between online and downloaded comic details, reuse text measurements and retain lazy download rows. Remove only the duplicate total-chapter count.

## v1.8.0+129 — 2026-11-29

- Make large-text download layout checks wait for lazy chapter rows to render before comparing positions.

- Keep card layout regression fixtures localized so translated publication and update labels remain covered.

- Report image-save permission and file failures with localized feedback; safely handle cancelled pickers and closed previews.

- Make support and access-key screens retryable, localized and safe when requests finish after navigation.

- Reject malformed login responses before saving credentials or publishing signed-in account state.

- Preserve existing pictures by atomically choosing unused filenames for repeated and concurrent saves.

- Clear account state reliably when leaving Settings during logout; prevent repeated requests and allow retry after failure.

- Translate comic card publication and update labels into the selected app language.

- Reject unreadable image payloads and failed page transforms before marking downloads complete.

- Restore clear disabled and selected color states for buttons and selection controls.

- Restore validated page files from ZIP download backups for offline reading.

- Record repeated comic visits and restore deleted history when reopening cached details.

- Use the app language for Android biometric prompt labels.

- Synchronize release-draft package filenames when updating the project version.

- Refresh daily sign-in state when the local day or account changes and ignore stale results.

- Keep Android biometric verification pending after a nonmatching attempt and cancel prompts on timeout or teardown.

- Resolve Windows portable storage beside the executable regardless of shortcut working directory.

- Avoid recursively locking stored settings when WebDAV reconciles AVIF downloads.

- Reconnect each Windows console stream only after its reopen succeeds.

- Pass Windows application storage paths to Rust as validated UTF-8.

- Report Android gallery write failures and clean up incomplete MediaStore entries.

- Show comment likes as a count and preserve the row action for opening replies.

- Keep desktop app-lock credentials local during WebDAV sync and sanitize legacy remote snapshots.

- Reconcile synced download completion against image files actually present on this device.

- Report Android export-directory creation failures instead of returning success.

- Refresh posted replies and their parent discussion, with a separate retry if refresh fails.

- Resolve Android Rust staging directories before entering the backend crate.

- Keep environment probe output separate from its Boolean result so failed tools cannot pass validation.

- Keep downloads incomplete until every selected chapter has image metadata.

- Show a reading-history retry action instead of silently starting at page one after a history read failure.

- Refresh offline chapters and reading history after returning from a reader or online detail page.

- Retry empty download metadata while preserving a concurrent successful metadata response.

- Bypass both cover caches on an explicit retry so missing local covers can be fetched again.

- Ignore comment UI completions after leaving the comment or reply screen.

- Prevent parallel unfinished-download exports while the folder picker is open.

- Reserve batch exports before confirmation to prevent duplicate exports and preserve the submitted selection.

- Ignore authentication-setting UI completions after the settings control is disposed.

- Prevent duplicate category saves and preserve the previous order after a failed save.

- Hide proxy credentials in settings summaries and mask the proxy editor.

- Finish every duplicate image row for one download job so completed tasks leave the queue.

- Requests and authentication recovery remain bound to their initiating account; stale responses cannot restore logout cookies or act as a new account.

- Search history deletion refreshes mounted panels and handles late failures safely.

- History deletion handles storage failures and ignores updates after leaving the screen.

- Manual WebDAV synchronization ignores feedback after its settings screen is closed.

- Cancelling manual API entry preserves the routing chooser without an asynchronous type error.

- WebDAV settings conceal stored passwords in both the summary and editor.

- Application passwords are concealed by default with explicit localized visibility controls.

- WebDAV merge preserves remote data and cached snapshots when reads fail or return malformed data.

- Image downloads send session cookies only to trusted HTTPS origins and strip them across redirects.

- Password verification and setup now prevent duplicate submissions and handle navigation and storage failures safely.

- Cancelling manual CDN entry now preserves the routing chooser and saved host.

- 修复 API 分流拉取结果被弹窗遮罩挡住的问题，统一通知为顶层气泡并避免重复拉取。
- 重做下载选章页：对齐章节列表，固定底部选择与下载操作，适配宽屏、暗色和大字体。
  明确显示已下载、排队、暂停和失败状态；提交前核对已有任务，开始下载后提示并更新选择。
- 下载选章使用纯绿色对勾标记完成，原主题色向下箭头配绿灰进度环显示实时图片进度。
  移除复选框，以背景和侧边色条表示选择；手机使用紧凑单列与合并计数按钮，桌面保留双列和独立计数。
- Android 更新安装包校验通过后可直接安装，按需请求安装来源权限并打开系统安装器；
  拒绝授权后可重试，保留保存安装包功能。

## v1.7.45+74 — 2026-11-24

- 漫画详情进入后立即显示封面、已有标题、分页与操作区，加载失败时保留页面框架并可重试。
- 将可选的网页上架日期查询移出详情主请求，章节和阅读操作不再等待网页响应。

## v1.7.43+72 — 2026-11-24

本版启用新的 Android 签名密钥，无法覆盖安装更早版本：请先备份数据，卸载旧版后再安装。
Android 发布 ARM64、ARM32 和同时包含两种架构的通用 APK，本版不提供 AAB。
APK 内的原生库改为压缩存储并排除模拟器架构，下载体积约减半；安装时由系统解压。

- 修复下载列表长按标题只弹出标题提示、无法打开下载操作菜单的问题。
- 修复阅读器回归测试之间共享图片队列导致的用例互相影响，校正收藏夹与导出测试夹具。
- 修复批量导出返回列表或重试加载时 setState 回调返回 Future 的异常 保留有效的选择状态
- 移除设置展开列表的额外左侧留白 保留正常内边距与点击区域
- 漫画详情顶部返回 下载与收藏按钮改为无底色图标 图标略微放大并保留点击反馈
- 修复登录失败时展示完整响应的问题 改为简洁的中英文错误提示
- 根据实际接口返回修复签到会话恢复 保留真实失败并校验签到确认信息
- 手机个人中心的 Pro 设置与关于更新入口恢复至顶部栏 宽屏保留紧凑按钮组
- 阅读器恢复原有紧凑样式设置 加大加载图标 修复底部进度条占满屏幕及重试时旧错误残留
- 阅读进度页码使用固定宽度与等宽数字 切换页码位数时进度条不再左右抖动
- 规范使用协议的中英文表述 保留原有条款含义 统一关闭操作文案
- 整理本轮登录改动 协议界面独立为共享组件 合并重复入口并移除临时验证入口
- 重做首次登录页与账号登录弹窗：账号密码直接输入，增加密码可见切换、明确的登录与
  游客按钮、表单校验及原位加载/错误反馈；连接设置收纳为折叠区域，适配窄屏和大字体。
  移除顶部重复标题，居中显示应用图标，内容整体略高于屏幕中心，暗色模式反转图标颜色。
  弹窗等待登录完成后再关闭，避免登录后原操作过早判断失败。
- 清理仓库中的历史测试图片和临时文件，改为运行时生成测试夹具；阻止截图、验证输出和
  本机任务记录混入提交，发布附件使用明确的文件列表。
- 增加前端后端源码隔离、凭据文件和常见令牌检查，发布归档检查源码、私钥、测试输出及
  调试符号，保留运行所需的原生库、Flutter 资产和公开签名信息。
- Windows 构建不再依赖 Android 环境，支持 Visual Studio 自带 CMake/Ninja，并补齐
  Flutter 原生资产 DLL 的安装规则。移除 GitHub Actions，文件检查、分析和测试改为只在本地运行。
- 整理历史代码：拆分桥接传输、响应缓存、图片文件与解码职责，统一公共对话框和反馈，
  合并重复导出选择页，移除无调用的旧组件、HTTP 实现和剪贴板插件。
- 修复异步缓存失效后旧请求重新写入的问题；输入对话框独立管理控制器，取消保存目录
  选择时正常退出。Rust 按业务模块组织，默认原生构建不再包含可选 FRB 运行时。
- 统一构建脚本的后端路径解析，明确资产及 ABI 打包范围，增加重复文件和包内容检查；
  单架构 AAB 仅包含指定架构。实际安装包大小需重新构建后测量。
- 提升移动端界面密度：压缩个人中心、设置、下载、导入、缓存、更新及阅读器面板中的
  重复留白，统一文字与图标对齐；下载列表增加可见操作菜单并整理顶部工具栏。
  图标和提示明确区分导入、导出、刷新、暂停与校验，保留 48 像素触控目标和大字体换行。
- 修复更新来源被替换的风险：仅从官方 GitHub 仓库直接获取版本信息，拒绝错误仓库、
  非法版本及降级提示，清除旧镜像缓存；安装包必须通过大小与 SHA-256 校验后才能保存。
- 首页更新通知与关于页显示完整更新日志；下载弹窗显示版本、百分比、大小、官方线路和
  校验状态，支持取消、失败重试与系统文件保存。
- 移除官方已下线的每周必看「韩漫」分类，去重书架推荐菜单。
- 登录过期后自动重新认证并重试原操作一次；修复在线收藏资料夹的创建、删除、重命名
  与漫画移动，保留操作错误并及时刷新文件夹列表。
- 重做下载导入页，提供说明卡、导入方式卡、状态反馈和权限提示；运行日志的「仅错误」
  筛选保持错误图标与选中颜色。
- 阅读器支持关闭预加载或选择 1、2、4、6 页，可独立选择向前、向后或双向；默认前后
  各 2 页。可见页与预加载共享图片缓存键，图片请求最多同时执行 4 个。
- 阅读图片优先使用缓存，合并重复请求，并复用同章解密参数；阅读器临时图片在退出时
  或下次启动时清理。图片尺寸查询不再阻塞显示，失败图标保持正常大小。
- 优化图片拼接和尺寸缓存，将封面缓存清理移至后台；改进连接复用、超时和空闲连接池。
- 下载进度最多每秒写入一次，暂停、继续、完成和失败立即保存；新增暂停/继续菜单。
  下载优先使用用户选择的目录，显示实际完整路径，同一文件系统优先使用硬链接。
- 图片缓存支持按日期查看文件数量和占用空间，并支持多选、全选清理，保留下载文件。
- 漫画详情的发布日期使用网页明确标注的上架日期，不再把最新更新日期当作发布日期。
- 优化页面切换动画；修复跨章节后的网络和电池显示，稳定恢复阅读时的初始位置。
  阅读进度使用原生滑块和最大可见面积页码，打开操作栏时直接显示当前进度。
- Flutter / Dart 升级至 3.50.1 / 3.14，更新直接第三方依赖及锁文件；迁移新版
  file_picker、window_manager、Rust JNI、HTTP、加密、压缩和 Flutter Rust Bridge API。

从本地环境重新构建 Android ARM64 / ARM32 / 通用 APK 和 Windows x64 ZIP，提供校验和与来源记录。

## v1.7.26+55 — 2026-10-12

此稳定版收录 v1.7.25+54 发布后已合并到主分支的改进，并完成文档和发布维护。

- 重写阅读器：统一连续阅读和图库缩放交互，修复放大后的单指平移、反向阅读和滚动边界。
- 以实际可见页保存阅读进度，修复快速跳页、切章与退出时的异步进度覆盖。
- 修复收藏尾页导致总页数膨胀，改善短列表自动补页与本地历史分页。
- 重写漫画详情页，增加适配明暗主题的彩色标签和流式章节目录。
- 整理个人中心、响应式导航和阅读进度条，统一紧凑字体与控件布局。
- 保留封面原始比例，改善已加载图片重访与离线阅读兼容行为。
- 重写中英文说明，集中构建和发布规范，补充 Jasmine 与 JMComic-Crawler-Python 引用。
- 移除退役的分析计划、失效的平台构建流程和脚本；固定本次 Rust 后端源码提交。
- 修复发布脚本的失败退出与产物路径检查，并改用设备引擎截图避免测试截图阻塞。
- 修复 Windows EXE 文件属性停留在默认版本的问题，使其与应用版本同步。
- 限制正式 AAB 的架构，排除没有完整 Flutter 运行库的模拟器 JNI 残留。
- 从本地环境重新构建 Android ARM64 / ARM32 APK、AAB 和 Windows x64 ZIP，
  提供校验和与来源记录。

## v1.7.25+54 — 2026-10-07

- 修复漫画封面拉伸、快速返回已加载阅读页的黑屏闪烁和连续阅读的跨页滚动。
- 发布本地构建的 Android ARM64 / ARM32 APK、AAB 和 Windows x64 ZIP。
- 此版启用新的 Android 发布签名密钥；此前使用旧密钥的安装需要备份数据后重新安装。

更早版本的记录见 [GitHub Releases](https://github.com/MrYu-G/JMcomic3-flutter/releases)。
