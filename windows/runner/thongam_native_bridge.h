#ifndef RUNNER_THONGAM_NATIVE_BRIDGE_H_
#define RUNNER_THONGAM_NATIVE_BRIDGE_H_

#include <flutter/encodable_value.h>
#include <flutter/event_channel.h>
#include <flutter/flutter_engine.h>
#include <flutter/method_channel.h>
#include <windows.h>

#include <atomic>
#include <cstdint>
#include <memory>
#include <mutex>
#include <string>
#include <thread>
#include <vector>

class ThongAmNativeBridge {
 public:
  ThongAmNativeBridge(HWND hwnd, flutter::FlutterEngine* engine);
  ~ThongAmNativeBridge();

 private:
  void RegisterChannels(flutter::FlutterEngine* engine);
  bool SetExcludeFromCapture(bool exclude);
  bool SetAlwaysOnTop(bool enabled);
  bool HasVirtualCable();
  void StartWasapiLoopback();
  void StopCapture();
  void EmitWavChunk(const std::vector<uint8_t>& wav_bytes);

  HWND hwnd_;
  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> method_channel_;
  std::unique_ptr<flutter::EventChannel<flutter::EncodableValue>> event_channel_;
  std::atomic<bool> capturing_{false};
  std::thread capture_thread_;
  std::mutex sink_mutex_;
  std::unique_ptr<flutter::EventSink<flutter::EncodableValue>> event_sink_;
};

#endif  // RUNNER_THONGAM_NATIVE_BRIDGE_H_
