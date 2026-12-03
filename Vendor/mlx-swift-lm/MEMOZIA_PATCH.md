# Memozia 的 MLXSwiftLM 本地补丁

本目录来自 [ml-explore/mlx-swift-lm 3.33.0](https://github.com/ml-explore/mlx-swift-lm/tree/ca661dc6885f8603e911746838b60d312439a368)，固定提交为 `ca661dc6885f8603e911746838b60d312439a368`。保留上游的 `Libraries`、`Tests`、README、致谢和 MIT 许可证。

Xcode 的工作区宏授权检查会遍历依赖包中的目标。为让 Memozia 在保持宏未授权的情况下正常使用编辑器，`Package.swift` 移除了 `MLXHuggingFace` 产品与目标、`MLXHuggingFaceMacros` 宏目标、`MLXHuggingFaceMacrosTests` 测试目标及其专用 `swift-syntax` 依赖，同时移除了 `CompilerPluginSupport` 导入。上述三个目标的源码目录也从本地副本中省略。

其余生产目标的清单和源码保持一致；测试样例路径的匿名化见下文。Memozia 通过根目录 `project.yml` 的 `MLXSwiftLM` 本地 SPM 引用使用 `MLXVLM` 与 `MLXLMCommon`。MLXSwift 和应用其余远程依赖继续由工程的 `Package.resolved` 锁定。本目录随仓库版本管理，包含的许可证也由应用现有的 `LICENSES/Swift-Package-Notices.txt` 分发。

随附文档去除了上游原有的行尾空白及文件末尾多余空行，以通过仓库的差异检查。

升级时从明确的上游版本替换本地副本，更新本文件的来源提交，并重新应用上述清单修改。核对保留目标的依赖和源码，运行 `xcodegen generate`、解析工程依赖、执行 macOS 构建及内置 Qwen 相关测试，最后确认解析图中没有 `MLXHuggingFaceMacros`，Xcode 工作区的宏授权提示已清除。

## Test-fixture privacy

The local copy replaces one developer home-directory path in `Tests/MLXLMTests/ToolTests.swift` with `/workspace/project/docs/guide.md`. This changes only a protocol-rejection test payload; model and parser implementations remain upstream-identical. Preserve this anonymization when refreshing the vendored package.
