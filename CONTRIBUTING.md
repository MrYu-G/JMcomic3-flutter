# 参与贡献 / Contributing

欢迎报告问题、改进文档与翻译，或提交界面、测试和代码修复。中文和英文都可以。
项目采用 [MIT 许可证](LICENSE.md)。提交原创贡献时，请确认你有权按 MIT 条款授权。
第三方代码需注明来源并保留原有许可；现有来源与授权范围见 [REFERENCES.md](REFERENCES.md)。

## 提出问题

先查找是否已有相同 Issue。报告故障时说明应用版本、平台、复现步骤、预期与实际结果；
建议功能时说明要解决的问题和使用场景。安全漏洞请按 [SECURITY.md](SECURITY.md)
私下报告。不要公开账号、密码、cookie、token 或个人应用数据。

## 修改与验证

公开仓库包含 Flutter 和平台入口源码，以及预编译 Android JNI 库。Rust 后端源码
位于独立的私有仓库，需要单独的访问权限。没有后端权限也可以贡献公开部分；
完整原生重建由具备权限和环境的维护者验证。

1. 从当前 `main` 创建 `MrYu/<主题>` 分支，每个 PR 聚焦一项变更。较大的行为或接口
   调整先通过 Issue 说明方案，避免重复工作。
2. 遵循现有代码结构。界面文案同时支持简体中文和英文；修改第三方代码时保留版权
   声明，并更新已有补丁说明。不要将私有后端源码复制到本仓库。
3. 按 [BUILDING.md](docs/BUILDING.md) 选择与修改有关的检查。公开 App 分析和模拟通道
   测试不需要私有后端；Windows 控件测试还需要 MSVC 和 Windows SDK。文档改动检查
   内容和链接即可。说明实际执行的命令、结果及缺少的权限、工具链或设备。
4. PR 说明解决的问题、行为变化和剩余限制。版本同步与发布由维护者协调，提交 PR
   不要求签名资料或发布权限。

本仓库不使用 GitHub Actions，检查在本地运行。测试生成合成数据；不要提交签名资料、
账号数据、后端源码、构建输出、验收截图、测试日志或本机任务记录。现有 Android JNI
库是维护者管理的运行输入，不要因普通界面或文档修改而替换它们。依赖和锁文件只在
确实需要调整依赖时修改。

代码职责见 [CODE_STRUCTURE.md](docs/CODE_STRUCTURE.md)，第三方来源见
[REFERENCES.md](REFERENCES.md)，维护者发布步骤见 [RELEASING.md](docs/RELEASING.md)。

讨论时请围绕具体问题和改动说明理由，尊重不同意见，不进行人身攻击，也不公开他人隐私。

## English

Bug reports, documentation, translations, UI changes, tests and code fixes are
welcome in Chinese or English. The project adopts the [MIT License](LICENSE.md).
When submitting original contributions, confirm that you can license them under
MIT. Identify third-party sources and retain their existing licenses; see
[REFERENCES.md](REFERENCES.md) for current source attribution and license scope.

Search existing issues first. A bug report should include the app version,
platform, reproduction steps, expected result and actual result. A feature
request should explain the problem and use case. Report vulnerabilities
privately as described in [SECURITY.md](SECURITY.md). Do not post accounts,
passwords, cookies, tokens or personal application data.

The public repository contains Flutter and platform source and precompiled
Android JNI libraries. Rust backend source is in a separate private repository
requiring separate access. You can contribute to the public parts without that
access; maintainers with the required access and tools verify full native rebuilds.

1. Branch from current `main` using `MrYu/<topic>` and keep each PR focused on one
   change. Discuss substantial behavior or interface changes in an issue first
   to avoid duplicate work.
2. Follow the existing code structure. Keep UI text in Simplified Chinese and
   English. Preserve third-party notices and update existing patch notes when
   changing vendored code. Do not copy private backend source into this repository.
3. Select relevant checks from [BUILDING.md](docs/BUILDING.md). App analysis and
   tests with simulated channels do not need the private backend; Windows widget
   tests also need MSVC and the Windows SDK. Documentation changes only need
   content and link checks. State the commands run, results and any unavailable
   permissions, tools or devices.
4. Explain the problem, behavior change and remaining limitations in the PR.
   Maintainers coordinate version updates and releases; contributors do not need
   signing material or release access.

Checks run locally; this repository does not use GitHub Actions. Tests generate
synthetic data. Do not commit signing material, account data, backend source,
build outputs, acceptance screenshots, test logs or local task records. Existing
Android JNI libraries are runtime inputs managed by maintainers; do not replace
them for ordinary UI or documentation changes. Change dependencies and lockfiles
only when a dependency change is needed.

See [CODE_STRUCTURE.md](docs/CODE_STRUCTURE.md) for code ownership,
[REFERENCES.md](REFERENCES.md) for third-party sources and
[RELEASING.md](docs/RELEASING.md) for the maintainer release procedure.

Keep discussions focused on the issue and explain the reasons for a proposed
change. Respect different views, avoid personal attacks and protect others' privacy.
