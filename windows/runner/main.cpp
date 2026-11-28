#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>
#include <windows.h>

#include "flutter_window.h"
#include "application_data_path.h"
#include "utils.h"
#include "../rust.h"

int APIENTRY wWinMain(_In_ HINSTANCE instance, _In_opt_ HINSTANCE prev,
                      _In_ wchar_t *command_line, _In_ int show_command) {

    const auto application_data_path = ApplicationDataPath();
    if (application_data_path.empty()) {
      MessageBoxW(nullptr, L"Unable to locate the application data directory.",
                  L"JMcomic3", MB_OK | MB_ICONERROR);
      return EXIT_FAILURE;
    }
    const wchar_t* awBuffer = application_data_path.c_str();
    const auto storage_path_utf8 = Utf8FromUtf16(awBuffer);
    if (storage_path_utf8.empty()) {
      MessageBoxW(nullptr, L"Unable to encode the application data directory.",
                  L"JMcomic3", MB_OK | MB_ICONERROR);
      return EXIT_FAILURE;
    }
    init_ffi(storage_path_utf8.c_str());

  // Attach to console when present (e.g., 'flutter run') or create a
  // new console when running with a debugger.
  if (!::AttachConsole(ATTACH_PARENT_PROCESS) && ::IsDebuggerPresent()) {
    CreateAndAttachConsole();
  }

  // Initialize COM, so that it is available for use in the library and/or
  // plugins.
  ::CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);

  flutter::DartProject project(L"data");

  std::vector<std::string> command_line_arguments =
      GetCommandLineArguments();

  project.set_dart_entrypoint_arguments(std::move(command_line_arguments));

  FlutterWindow window(project);
  Win32Window::Point origin(10, 10);
  Win32Window::Size size(1280, 720);
  if (!window.CreateAndShow(L"JMcomic3", origin, size)) {
    return EXIT_FAILURE;
  }
  window.SetQuitOnClose(true);

  ::MSG msg;
  while (::GetMessage(&msg, nullptr, 0, 0)) {
    ::TranslateMessage(&msg);
    ::DispatchMessage(&msg);
  }

  ::CoUninitialize();
  return EXIT_SUCCESS;
}
