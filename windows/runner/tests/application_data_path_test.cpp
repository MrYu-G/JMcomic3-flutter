#include "../application_data_path.h"

#include <cassert>

int main() {
  const auto original_directory = std::filesystem::current_path();
  const auto first = ApplicationDataPath();
  assert(!first.empty());
  assert(std::filesystem::path(first).filename() == L"application");
  std::filesystem::current_path(std::filesystem::temp_directory_path());
  assert(ApplicationDataPath() == first);
  std::filesystem::current_path(original_directory.root_path());
  assert(ApplicationDataPath() == first);
  std::filesystem::current_path(original_directory);
  // No store or directories are created by resolving the path.
}
