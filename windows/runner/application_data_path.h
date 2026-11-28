#ifndef RUNNER_APPLICATION_DATA_PATH_H_
#define RUNNER_APPLICATION_DATA_PATH_H_

#include <windows.h>

#include <filesystem>
#include <string>
#include <vector>

// Portable installs keep data beside the executable, independent of a shortcut's
// Start in directory. Return empty on failure instead of opening another store.
inline std::wstring ApplicationDataPath() {
  std::vector<wchar_t> executable(256);
  for (;;) {
    const DWORD length = GetModuleFileNameW(
        nullptr, executable.data(), static_cast<DWORD>(executable.size()));
    if (length == 0) return {};
    if (length < executable.size()) {
      const auto parent = std::filesystem::path(
          std::wstring(executable.data(), length)).parent_path();
      if (parent.empty()) return {};
      return (parent / L"data" / L"application").wstring();
    }
    if (executable.size() >= 32768) return {};
    executable.resize(executable.size() * 2);
  }
}

#endif  // RUNNER_APPLICATION_DATA_PATH_H_
