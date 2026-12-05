# 分支、PR 与发布规范

## 分支与 PR

- `main` 保持可构建、可发布；前后端仓库日常工作分支及其远端推送名称统一使用
  `MrYu/<主题>`，不再新建或推送 `codex/` 分支。
- PR 说明具体行为变化、验证结果和已知限制。稳定收尾 PR 同时核对版本、文档、
  固定后端提交和发布文件。
- 完成与修改范围相符的检查后再合并。文档修改只需检查内容、链接和格式；影响运行行为的
  修改需要相应测试，涉及原生代码或发布包时再执行平台构建。保留 PR 与提交记录，
  合并后删除短期分支。外部贡献流程见 [CONTRIBUTING.md](../CONTRIBUTING.md)。
- 清理未合并分支、未提交修改或旧验证记录前，先备份仍需保留的工作。删除含有独有提交
  的 Git 引用前，可用 `git bundle create <归档路径> --all` 保存历史；已经合并的工作
  分支由 GitHub 自动删除。旧检查点不作为正式版本标签。
- 保留 `v<语义版本>+<build number>` 正式发布标签，每次发布递增 build number。

本仓库不使用 GitHub Actions；文件检查、分析和测试都在本地运行。正式包在固定
本地环境生成，再通过 GitHub CLI 上传；退役的云端发布流程不参与当前版本发布。

## GitHub 仓库设置

- 公开 App 的 `main` 通过 PR 接收变更，合并前处理完评审讨论。主分支不能强制推送
  或删除。当前不要求第二名审批者，也不配置不存在的 CI 检查。
- `v*` 版本标签允许新建，创建后不能改写或删除。已发布的版本保留原标签和附件。
- 两个仓库都在 PR 合并后自动删除工作分支，保留合并记录。现有合并方式保持可用。
- 公开 App 启用密钥扫描和推送保护；安全问题通过 [SECURITY.md](../SECURITY.md)
  的私密入口报告。两个仓库均启用依赖漏洞告警，依赖更新由维护者评估。
- Rust 后端保持私有。当前账户套餐不支持该私有仓库的服务端分支规则，协作者仍按
  相同的 PR 流程提交和合并，不能把这项流程约定当作已经启用的 GitHub 保护。

## 发布步骤

1. 同步 `main`，确认工作区干净，建立收尾分支。
2. 先读取 `pubspec.yaml` 的当前版本，再确定本次版本号。将新版本作为
   `scripts/update_version.ps1` 的 `-Version` 参数，格式为 `主版本.次版本.修订号+构建号`。
   脚本同步 `pubspec.yaml`、`lib/assets/version.txt`、`ci/version.code.txt` 和本地
   Android 版本；随后更新 `ci/version.info.txt`、README 和 CHANGELOG。
3. 固定 `ci/backend.commit.txt`，核对后端检出和锁文件；按 [BUILDING.md](BUILDING.md)
   执行分析、测试、设备回归及 Android / Windows 构建。符号按版本保存在本机归档。
4. 校验 APK / AAB 的版本、架构、签名和 native 内容；核对 Android 签名证书与上一正式版
   一致。Windows 核对 EXE 文件版本、完整目录并测试启动。
   Android 发布脚本会运行 `verify_android_package.ps1` 并输出实际归档/native/资产字节数；
   将这些结果与包哈希一起归档。未重新构建时，不以源码或配置变化推断 APK/AAB 缩减量。
5. 创建并合并 PR，在合并后的精确提交上创建版本标签。源码相同的已验证构建可以复用，
   `build-info.json` 同时记录构建提交和发布标签提交。
6. 整理下面的文件，生成 SHA-256 校验和、来源记录和准确的发布说明。
7. 先创建 draft release，上传并核对完整附件及远端 digest，再发布为 latest。
8. 核对 `releases/latest`、标签和附件；清理已合并分支、旧 worktree 和临时产物。

## 附件与来源记录

| 文件名 | 内容 |
| --- | --- |
| `Jmcomic3-arm64-v8a-v<版本>+<编号>.apk` | ARM64 split APK |
| `Jmcomic3-armeabi-v7a-v<版本>+<编号>.apk` | ARM32 split APK |
| `Jmcomic3-universal-v<版本>+<编号>.apk` | 同时包含 ARM64 与 ARM32 的通用 APK |
| `Jmcomic3-android-v<版本>+<编号>.aab` | Android App Bundle，仅在需要商店分发时提供 |
| `Jmcomic3-windows-x64-v<版本>+<编号>.zip` | 完整 Windows portable 目录与声明 |
| `build-info.json` | 源码与发布 SHA、Rust SHA、工具链、锁文件哈希、证书指纹、验证结果、附件哈希 |
| `SHA256SUMS.txt` | 所有其他附件的 SHA-256 |

`build-info.json` 不记录账号、令牌、keystore 路径或口令。符号、日志和备份保存在
`dist/` 或 `build/`，不混入源码提交。

新发布的 Windows ZIP 应包含与该版本源码一致的 `LICENSE.md`、`REFERENCES.md`
及其引用的本地第三方声明，打包后检查相对链接。新增说明不回填已发布的旧包，
第三方组件的原有授权保持不变。

测试图片、验收截图、验证日志和本机任务计划只留在本地，不提交到 GitHub，也不作为
Release 附件上传。测试图片由测试代码在临时目录生成；版本库只保留
Android 启动图标与 Windows 应用图标。提交前检查待发布文件：

```powershell
.\scripts\verify_repository_files.ps1
# 暂存后再次检查准确的提交内容；此命令不会暂存或修改文件。
.\scripts\verify_repository_files.ps1 -IndexOnly
```

后端仓库可通过 `-RepositoryPath ..\jmcomic3-rust-backend` 使用相同检查。
`docs/*-plan.md` 是被忽略的本机工作记录；长期维护说明保存在 README、构建文档及
代码职责文档中。新增产品图片需要同时明确其消费者并更新文件检查的允许列表。

前端仓库不得包含 Rust 后端源码、Cargo 清单、FRB 后端适配器或后端源码压缩包。
只分发应用运行所需的已编译原生库；它们仍可能被逆向分析，因此不能把长期服务密钥
或签名私钥嵌入客户端。后端仓库保持私有，维护者发布的安装包不附带后端源码或符号目录。
这些仓库与打包安排不限制 MIT 对适用代码授予的许可权利。
检查脚本会拒绝已知后端源码路径、私钥/凭据/本地存储文件名，以及常见私钥和令牌内容；
这是提交检查，不代替人工审查或托管平台的 secret scanning。真实签名资料、`.env`、
账号 cookie/token 和运行数据只能保存在被忽略的本机位置中。
`android/key.properties.example` 仅保留占位值。若凭据曾经公开，删除文件不能撤销泄露，
应先撤销/轮换凭据，再单独授权历史清理。

本地发布命令示例（`$releaseSha` 必须是已验证的合并提交）：

```powershell
$tag = (Get-Content ci/version.code.txt).Trim()
git tag -a $tag $releaseSha -m "JMComic3 $tag"
git push origin $tag
gh release create $tag --verify-tag --draft --title "JMComic3 $tag" --notes-file ci/version.info.txt
$releaseDirectory = Join-Path 'dist' $tag
$releaseFiles = @(
  "Jmcomic3-arm64-v8a-$tag.apk",
  "Jmcomic3-armeabi-v7a-$tag.apk",
  "Jmcomic3-universal-$tag.apk",
  "Jmcomic3-windows-x64-$tag.zip",
  'build-info.json',
  'SHA256SUMS.txt'
) | ForEach-Object { Join-Path $releaseDirectory $_ }
foreach ($file in $releaseFiles) {
  if (-not (Test-Path -LiteralPath $file -PathType Leaf)) { throw "Missing release file: $file" }
  if ([IO.Path]::GetExtension($file) -in @('.apk', '.aab', '.zip')) {
    .\scripts\verify_release_archive.ps1 -PackagePath $file
  }
}
gh release upload $tag @releaseFiles
gh release view $tag --json tagName,isDraft,assets
gh release edit $tag --draft=false --latest
```

旧发布保留以供回退。正式发布标签及附件不通过强制推送或 `--clobber` 覆盖。
