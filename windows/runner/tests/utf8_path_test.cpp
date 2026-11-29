#include "../utils.h"

#include <cassert>
#include <string>

// This standalone runner test does not start Flutter or allocate a console.
extern "C" void FlutterDesktopResyncOutputStreams() {}

int main() {
  // The FFI reads a null-terminated UTF-8 string, regardless of Windows ACP.
  const auto encoded = Utf8FromUtf16(L"D:\\漫画\\用户\\data\\application");
  assert(std::string(encoded.c_str()) ==
         u8"D:\\漫画\\用户\\data\\application");
  const wchar_t invalid[] = {0xd800, 0};
  assert(Utf8FromUtf16(invalid).empty());
  assert(Utf8FromUtf16(nullptr).empty());
}
