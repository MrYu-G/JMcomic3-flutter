/// 下载导入支持的归档类型。
///
/// 这里保留明确的枚举，而不是把后缀判断散落在页面层，避免后续新增导入格式时
/// Android 文件选择器、桌面文件选择器和 Rust 后端调用关系不一致。
enum DownloadImportArchiveKind { jmZip, jmi }

/// 根据用户选择的路径判断导入类型。
///
/// JM ZIP 包既可能包含本应用清单，也可能只包含图片。
DownloadImportArchiveKind? detectDownloadImportArchiveKind(String path) {
  final lowerPath = path.trim().toLowerCase();
  if (lowerPath.endsWith(".zip")) {
    return DownloadImportArchiveKind.jmZip;
  }
  if (lowerPath.endsWith(".jmi")) {
    return DownloadImportArchiveKind.jmi;
  }
  return null;
}
