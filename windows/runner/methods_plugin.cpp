#include "methods_plugin.h"

#include <climits>
#include <cmath>
#include <cstdint>
#include <memory>
#include <optional>
#include <string>
#include <thread>
#include <windows.h>
#include <netlistmgr.h>
#include "../rust.h"


void InvokeThread(std::string params, std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result) {
    char* result_chars = invoke_ffi(params.c_str());
    result->Success(flutter::EncodableValue(std::string(result_chars)));
    free_str_ffi(result_chars);
}

namespace {

    struct WindowSize {
        double width;
        double height;

        bool operator==(const WindowSize& other) const {
            return width == other.width && height == other.height;
        }
    };

    // Reads the outer window rectangle in logical pixels using Flutter's own
    // HWND DPI helper so dimensions stay consistent with Dart's devicePixelRatio.
    std::optional<WindowSize> ReadWindowLogicalSize(HWND hwnd) {
        if (hwnd == nullptr || !IsWindow(hwnd)) {
            return std::nullopt;
        }
        RECT rect{};
        if (!GetWindowRect(hwnd, &rect)) {
            return std::nullopt;
        }
        const UINT dpi = FlutterDesktopGetDpiForHWND(hwnd);
        const double scale = dpi > 0 ? static_cast<double>(dpi) / 96.0 : 1.0;
        const double width = static_cast<double>(rect.right - rect.left) / scale;
        const double height = static_cast<double>(rect.bottom - rect.top) / scale;
        if (width <= 0.0 || height <= 0.0) {
            return std::nullopt;
        }
        return WindowSize{width, height};
    }

    flutter::EncodableValue EncodeWindowSize(const WindowSize& size) {
        return flutter::EncodableValue(flutter::EncodableMap{
            {flutter::EncodableValue("width"), flutter::EncodableValue(size.width)},
            {flutter::EncodableValue("height"), flutter::EncodableValue(size.height)},
        });
    }

    bool TryGetPositiveDouble(const flutter::EncodableMap& map, const char* key,
                              double* out) {
        const auto it = map.find(flutter::EncodableValue(key));
        if (it == map.end()) {
            return false;
        }
        if (const auto* d = std::get_if<double>(&it->second)) {
            if (!std::isfinite(*d) || *d <= 0.0) {
                return false;
            }
            *out = *d;
            return true;
        }
        if (const auto* i32 = std::get_if<int32_t>(&it->second)) {
            if (*i32 <= 0) {
                return false;
            }
            *out = static_cast<double>(*i32);
            return true;
        }
        if (const auto* i64 = std::get_if<int64_t>(&it->second)) {
            if (*i64 <= 0) {
                return false;
            }
            *out = static_cast<double>(*i64);
            return true;
        }
        return false;
    }

    bool WriteWindowLogicalSize(HWND hwnd, double width, double height) {
        if (hwnd == nullptr || !IsWindow(hwnd) || !std::isfinite(width) ||
            !std::isfinite(height) || width <= 0.0 || height <= 0.0) {
            return false;
        }
        const UINT dpi = FlutterDesktopGetDpiForHWND(hwnd);
        const double scale = dpi > 0 ? static_cast<double>(dpi) / 96.0 : 1.0;
        const long physical_width = std::lround(width * scale);
        const long physical_height = std::lround(height * scale);
        if (physical_width <= 0 || physical_height <= 0 ||
            physical_width > INT_MAX || physical_height > INT_MAX) {
            return false;
        }
        return SetWindowPos(hwnd, nullptr, 0, 0, static_cast<int>(physical_width),
                            static_cast<int>(physical_height),
                            SWP_NOMOVE | SWP_NOZORDER | SWP_NOACTIVATE) != FALSE;
    }

    flutter::EncodableValue DeviceStatus() {
        SYSTEM_POWER_STATUS power{};
        const bool has_power = GetSystemPowerStatus(&power) != FALSE;
        flutter::EncodableValue level;
        if (has_power && power.BatteryLifePercent <= 100 &&
            power.BatteryFlag != 255 && (power.BatteryFlag & 128) == 0) {
            level = flutter::EncodableValue(static_cast<int>(power.BatteryLifePercent));
        }
        // Query Windows connectivity without probing an external server. COM
        // may already be initialized by Flutter on this platform thread.
        std::string network = "unknown";
        const HRESULT initialized = CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);
        if (SUCCEEDED(initialized) || initialized == RPC_E_CHANGED_MODE) {
            INetworkListManager* manager = nullptr;
            if (SUCCEEDED(CoCreateInstance(CLSID_NetworkListManager, nullptr,
                    CLSCTX_ALL, IID_INetworkListManager,
                    reinterpret_cast<void**>(&manager)))) {
                VARIANT_BOOL connected = VARIANT_FALSE;
                if (SUCCEEDED(manager->get_IsConnectedToInternet(&connected))) {
                    network = connected == VARIANT_TRUE ? "connected" : "none";
                }
                manager->Release();
            }
            if (SUCCEEDED(initialized)) CoUninitialize();
        }
        return flutter::EncodableValue(flutter::EncodableMap{
            {flutter::EncodableValue("battery_level"), level},
            {flutter::EncodableValue("charging"), flutter::EncodableValue(
                has_power && power.BatteryFlag != 255 && (power.BatteryFlag & 8) != 0)},
            {flutter::EncodableValue("network"), flutter::EncodableValue(network)},
        });
    }

    class MethodsPlugin : public flutter::Plugin {
    public:
        static void RegisterWithRegistrar(
                flutter::PluginRegistrarWindows *registrar, HWND window_handle);

        MethodsPlugin(
                flutter::PluginRegistrarWindows *registrar,
                HWND window_handle,
                std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> channel);

        virtual ~MethodsPlugin();

    private:
        // Called when a method is called on this plugin's channel from Dart.
        void HandleMethodCall(
                const flutter::MethodCall<flutter::EncodableValue> &method_call,
                std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result);

        std::optional<LRESULT> HandleWindowProc(
                HWND hwnd, UINT message, WPARAM wparam, LPARAM lparam);

        flutter::PluginRegistrarWindows* registrar_;
        HWND window_handle_;
        std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> channel_;
        int window_proc_id_ = -1;
        std::optional<WindowSize> last_reported_size_;
    };

// static
    void MethodsPlugin::RegisterWithRegistrar(
            flutter::PluginRegistrarWindows *registrar, HWND window_handle) {
        auto channel =
                std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
                        registrar->messenger(), "methods",
                                &flutter::StandardMethodCodec::GetInstance());
        channel->SetWarnsOnOverflow(false);

        auto plugin = std::make_unique<MethodsPlugin>(
                registrar, window_handle, std::move(channel));

        plugin->channel_->SetMethodCallHandler(
                [plugin_pointer = plugin.get()](const auto &call, auto result) {
                    plugin_pointer->HandleMethodCall(call, std::move(result));
                });

        registrar->AddPlugin(std::move(plugin));
    }

    MethodsPlugin::MethodsPlugin(
            flutter::PluginRegistrarWindows *registrar,
            HWND window_handle,
            std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> channel)
            : registrar_(registrar),
              window_handle_(window_handle),
              channel_(std::move(channel)),
              last_reported_size_(ReadWindowLogicalSize(window_handle)) {
        window_proc_id_ = registrar_->RegisterTopLevelWindowProcDelegate(
                [this](HWND hwnd, UINT message, WPARAM wparam, LPARAM lparam) {
                    return HandleWindowProc(hwnd, message, wparam, lparam);
                });
    }

    MethodsPlugin::~MethodsPlugin() {
        if (window_proc_id_ != -1) {
            registrar_->UnregisterTopLevelWindowProcDelegate(window_proc_id_);
        }
        if (channel_) {
            channel_->SetMethodCallHandler(nullptr);
        }
    }

    std::optional<LRESULT> MethodsPlugin::HandleWindowProc(
            HWND hwnd, UINT message, WPARAM wparam, LPARAM lparam) {
        if (hwnd != window_handle_) {
            return std::nullopt;
        }
        if (message == WM_SIZE &&
            (wparam == SIZE_RESTORED || wparam == SIZE_MAXIMIZED)) {
            if (const auto size = ReadWindowLogicalSize(hwnd)) {
                if (!last_reported_size_ || !(*last_reported_size_ == *size)) {
                    last_reported_size_ = size;
                    channel_->InvokeMethod(
                            "window_resized",
                            std::make_unique<flutter::EncodableValue>(
                                    EncodeWindowSize(*size)));
                }
            }
        } else if (message == WM_DESTROY) {
            window_handle_ = nullptr;
        }
        return std::nullopt;
    }

    void MethodsPlugin::HandleMethodCall(
            const flutter::MethodCall<flutter::EncodableValue> &method_call,
            std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result) {

        if (method_call.method_name() == "device_status") {
            result->Success(DeviceStatus());
            return;
        }
        if (method_call.method_name() == "get_window_size") {
            if (const auto size = ReadWindowLogicalSize(window_handle_)) {
                result->Success(EncodeWindowSize(*size));
            } else {
                result->Success(flutter::EncodableValue());
            }
            return;
        }
        if (method_call.method_name() == "set_window_size") {
            const auto* args = std::get_if<flutter::EncodableMap>(method_call.arguments());
            double width = 0.0;
            double height = 0.0;
            if (args == nullptr ||
                !TryGetPositiveDouble(*args, "width", &width) ||
                !TryGetPositiveDouble(*args, "height", &height)) {
                result->Error("invalid_args",
                              "Expected positive finite width and height.");
                return;
            }
            if (!WriteWindowLogicalSize(window_handle_, width, height)) {
                result->Error("window_size_failed", "Unable to resize window.");
                return;
            }
            result->Success(flutter::EncodableValue(true));
            return;
        }
        if (method_call.method_name().compare("invoke") == 0) {
            const auto *arguments = std::get_if<std::string>(method_call.arguments());
            std::thread t(InvokeThread, std::string(*arguments),std::move(result));
            t.detach();
            return;
        } else {
            result->NotImplemented();
        }

    }

}  // namespace


void MethodsPluginRegisterWithRegistrar(
        FlutterDesktopPluginRegistrarRef registrar, HWND window_handle) {
    MethodsPlugin::RegisterWithRegistrar(
            flutter::PluginRegistrarManager::GetInstance()
                    ->GetRegistrar<flutter::PluginRegistrarWindows>(registrar),
            window_handle);
}
