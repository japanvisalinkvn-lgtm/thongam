#include "thongam_native_bridge.h"

#include <audioclient.h>
#include <combaseapi.h>
#include <flutter/encodable_value.h>
#include <flutter/event_channel.h>
#include <flutter/event_stream_handler_functions.h>
#include <flutter/method_channel.h>
#include <flutter/standard_method_codec.h>
#include <functiondiscoverykeys_devpkey.h>
#include <mmdeviceapi.h>
#include <propsys.h>
#include <sapi.h>

#include <algorithm>
#include <cmath>
#include <cstdint>
#include <vector>

#ifndef WDA_EXCLUDEFROMCAPTURE
#define WDA_EXCLUDEFROMCAPTURE 0x00000011
#endif

namespace {

std::wstring Utf8ToWide(const std::string& utf8) {
  if (utf8.empty()) return L"";
  int len = MultiByteToWideChar(CP_UTF8, 0, utf8.c_str(), -1, nullptr, 0);
  if (len <= 1) return L"";
  std::wstring out(static_cast<size_t>(len - 1), L'\0');
  MultiByteToWideChar(CP_UTF8, 0, utf8.c_str(), -1, out.data(), len);
  return out;
}

bool SpeakWindowsSapiAsync(const std::string& text) {
  if (text.empty()) return false;
  std::wstring wide = Utf8ToWide(text);
  if (wide.empty()) return false;
  std::thread([wide]() {
    CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);
    ISpVoice* voice = nullptr;
    if (SUCCEEDED(CoCreateInstance(__uuidof(SpVoice), nullptr, CLSCTX_ALL, __uuidof(ISpVoice),
                                   reinterpret_cast<void**>(&voice))) &&
        voice) {
      voice->Speak(wide.c_str(), SPF_DEFAULT, nullptr);
      voice->Release();
    }
    CoUninitialize();
  }).detach();
  return true;
}

std::string WideToUtf8(const std::wstring& wide) {
  if (wide.empty()) return "";
  int len = WideCharToMultiByte(CP_UTF8, 0, wide.c_str(), -1, nullptr, 0, nullptr, nullptr);
  if (len <= 1) return "";
  std::string out(static_cast<size_t>(len - 1), '\0');
  WideCharToMultiByte(CP_UTF8, 0, wide.c_str(), -1, out.data(), len, nullptr, nullptr);
  return out;
}

bool ContainsCaseInsensitive(const std::string& haystack, const std::string& needle) {
  std::string h = haystack;
  std::string n = needle;
  std::transform(h.begin(), h.end(), h.begin(), [](unsigned char c) { return static_cast<char>(tolower(c)); });
  std::transform(n.begin(), n.end(), n.begin(), [](unsigned char c) { return static_cast<char>(tolower(c)); });
  return h.find(n) != std::string::npos;
}

std::vector<flutter::EncodableMap> EnumerateEndpoints(EDataFlow flow, const char* kind_label) {
  std::vector<flutter::EncodableMap> out;
  IMMDeviceEnumerator* enumerator = nullptr;
  HRESULT hr = CoCreateInstance(__uuidof(MMDeviceEnumerator), nullptr, CLSCTX_ALL,
                                __uuidof(IMMDeviceEnumerator), reinterpret_cast<void**>(&enumerator));
  if (FAILED(hr) || !enumerator) return out;

  IMMDeviceCollection* collection = nullptr;
  if (SUCCEEDED(enumerator->EnumAudioEndpoints(flow, DEVICE_STATE_ACTIVE, &collection)) && collection) {
    UINT count = 0;
    collection->GetCount(&count);
    for (UINT i = 0; i < count; ++i) {
      IMMDevice* device = nullptr;
      if (FAILED(collection->Item(i, &device)) || !device) continue;

      LPWSTR id_w = nullptr;
      std::string id;
      if (SUCCEEDED(device->GetId(&id_w)) && id_w) {
        id = WideToUtf8(id_w);
        CoTaskMemFree(id_w);
      }

      std::string name;
      IPropertyStore* props = nullptr;
      if (SUCCEEDED(device->OpenPropertyStore(STGM_READ, &props)) && props) {
        PROPVARIANT var;
        PropVariantInit(&var);
        if (SUCCEEDED(props->GetValue(PKEY_Device_FriendlyName, &var)) && var.vt == VT_LPWSTR && var.pwszVal) {
          name = WideToUtf8(var.pwszVal);
        }
        PropVariantClear(&var);
        props->Release();
      }

      bool is_cable = ContainsCaseInsensitive(name, "cable input") ||
                      ContainsCaseInsensitive(name, "cable output") ||
                      ContainsCaseInsensitive(name, "vb-audio");

      flutter::EncodableMap item;
      item[flutter::EncodableValue("id")] = flutter::EncodableValue(id);
      item[flutter::EncodableValue("name")] = flutter::EncodableValue(name);
      item[flutter::EncodableValue("kind")] = flutter::EncodableValue(kind_label);
      item[flutter::EncodableValue("isVirtualCable")] = flutter::EncodableValue(is_cable);
      out.push_back(item);
      device->Release();
    }
    collection->Release();
  }
  enumerator->Release();
  return out;
}

std::vector<uint8_t> BuildWav16kMono(const std::vector<int16_t>& samples) {
  const uint32_t data_bytes = static_cast<uint32_t>(samples.size() * sizeof(int16_t));
  const uint32_t chunk_size = 36 + data_bytes;
  const uint32_t sample_rate = 16000;
  const uint32_t byte_rate = sample_rate * 2;
  const uint16_t block_align = 2;
  const uint16_t bits = 16;
  const uint16_t channels = 1;
  const uint16_t pcm_fmt = 1;
  const uint32_t fmt_size = 16;

  std::vector<uint8_t> wav;
  wav.reserve(44 + data_bytes);
  auto append_bytes = [&](const void* ptr, size_t n) {
    const auto* p = static_cast<const uint8_t*>(ptr);
    wav.insert(wav.end(), p, p + n);
  };
  append_bytes("RIFF", 4);
  append_bytes(&chunk_size, 4);
  append_bytes("WAVE", 4);
  append_bytes("fmt ", 4);
  append_bytes(&fmt_size, 4);
  append_bytes(&pcm_fmt, 2);
  append_bytes(&channels, 2);
  append_bytes(&sample_rate, 4);
  append_bytes(&byte_rate, 4);
  append_bytes(&block_align, 2);
  append_bytes(&bits, 2);
  append_bytes("data", 4);
  append_bytes(&data_bytes, 4);
  if (!samples.empty()) {
    append_bytes(samples.data(), data_bytes);
  }
  return wav;
}

}  // namespace

ThongAmNativeBridge::ThongAmNativeBridge(HWND hwnd, flutter::FlutterEngine* engine)
    : hwnd_(hwnd) {
  RegisterChannels(engine);
  SetExcludeFromCapture(true);
}

ThongAmNativeBridge::~ThongAmNativeBridge() {
  StopCapture();
}

void ThongAmNativeBridge::RegisterChannels(flutter::FlutterEngine* engine) {
  auto method_channel = std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
      engine->messenger(), "com.thongam.app/audio",
      &flutter::StandardMethodCodec::GetInstance());

  method_channel->SetMethodCallHandler(
      [this](const flutter::MethodCall<flutter::EncodableValue>& call,
             std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result) {
        const auto& method = call.method_name();
        if (method == "getPlatformCapabilities") {
          flutter::EncodableMap map;
          map[flutter::EncodableValue("platformName")] = flutter::EncodableValue("Windows");
          map[flutter::EncodableValue("supportsSystemLoopback")] = flutter::EncodableValue(true);
          map[flutter::EncodableValue("supportsAppPlaybackCapture")] = flutter::EncodableValue(false);
          map[flutter::EncodableValue("supportsVirtualMicOutput")] = flutter::EncodableValue(true);
          map[flutter::EncodableValue("supportsCaptureExclusion")] = flutter::EncodableValue(true);
          map[flutter::EncodableValue("hasVirtualCableInstalled")] = flutter::EncodableValue(HasVirtualCable());
          map[flutter::EncodableValue("speakerphoneCallAdvisory")] = flutter::EncodableValue(
              "Windows hỗ trợ bắt âm thanh hệ thống trực tiếp từ Zoom, Meet, Teams, Discord, WhatsApp Desktop, YouTube, X Spaces. Cài VB-Cable để đưa giọng dịch thẳng vào cuộc gọi.");
          result->Success(flutter::EncodableValue(map));
          return;
        }
        if (method == "setExcludeFromCapture") {
          bool exclude = true;
          if (const auto* args = std::get_if<flutter::EncodableMap>(call.arguments())) {
            auto it = args->find(flutter::EncodableValue("exclude"));
            if (it != args->end()) {
              if (const auto* b = std::get_if<bool>(&it->second)) exclude = *b;
            }
          }
          result->Success(flutter::EncodableValue(SetExcludeFromCapture(exclude)));
          return;
        }
        if (method == "setAlwaysOnTop") {
          bool enabled = false;
          if (const auto* args = std::get_if<flutter::EncodableMap>(call.arguments())) {
            auto it = args->find(flutter::EncodableValue("enabled"));
            if (it != args->end()) {
              if (const auto* b = std::get_if<bool>(&it->second)) enabled = *b;
            }
          }
          result->Success(flutter::EncodableValue(SetAlwaysOnTop(enabled)));
          return;
        }
        if (method == "listAudioDevices") {
          flutter::EncodableList list;
          for (const auto& d : EnumerateEndpoints(eRender, "render")) {
            list.push_back(flutter::EncodableValue(d));
          }
          for (const auto& d : EnumerateEndpoints(eCapture, "capture")) {
            list.push_back(flutter::EncodableValue(d));
          }
          result->Success(flutter::EncodableValue(list));
          return;
        }
        if (method == "startCapture") {
          StartWasapiLoopback();
          result->Success(flutter::EncodableValue(true));
          return;
        }
        if (method == "stopCapture") {
          StopCapture();
          result->Success(flutter::EncodableValue(true));
          return;
        }
        if (method == "speakNativeTts") {
          std::string text;
          if (const auto* args = std::get_if<flutter::EncodableMap>(call.arguments())) {
            auto it = args->find(flutter::EncodableValue("text"));
            if (it != args->end()) {
              if (const auto* s = std::get_if<std::string>(&it->second)) text = *s;
            }
          }
          result->Success(flutter::EncodableValue(SpeakWindowsSapiAsync(text)));
          return;
        }
        result->NotImplemented();
      });

  auto event_channel = std::make_unique<flutter::EventChannel<flutter::EncodableValue>>(
      engine->messenger(), "com.thongam.app/audio_chunks",
      &flutter::StandardMethodCodec::GetInstance());

  auto handler = std::make_unique<flutter::StreamHandlerFunctions<flutter::EncodableValue>>(
      [this](const flutter::EncodableValue*,
             std::unique_ptr<flutter::EventSink<flutter::EncodableValue>>&& events)
          -> std::unique_ptr<flutter::StreamHandlerError<flutter::EncodableValue>> {
        std::lock_guard<std::mutex> lock(sink_mutex_);
        event_sink_ = std::move(events);
        return nullptr;
      },
      [this](const flutter::EncodableValue*)
          -> std::unique_ptr<flutter::StreamHandlerError<flutter::EncodableValue>> {
        std::lock_guard<std::mutex> lock(sink_mutex_);
        event_sink_.reset();
        return nullptr;
      });
  event_channel->SetStreamHandler(std::move(handler));
}

bool ThongAmNativeBridge::SetExcludeFromCapture(bool exclude) {
  if (!hwnd_) return false;
  return SetWindowDisplayAffinity(hwnd_, exclude ? WDA_EXCLUDEFROMCAPTURE : WDA_NONE) != 0;
}

bool ThongAmNativeBridge::SetAlwaysOnTop(bool enabled) {
  if (!hwnd_) return false;
  return SetWindowPos(hwnd_, enabled ? HWND_TOPMOST : HWND_NOTOPMOST, 0, 0, 0, 0,
                      SWP_NOMOVE | SWP_NOSIZE | SWP_NOACTIVATE) != 0;
}

bool ThongAmNativeBridge::HasVirtualCable() {
  for (const auto& d : EnumerateEndpoints(eRender, "render")) {
    auto it = d.find(flutter::EncodableValue("isVirtualCable"));
    if (it != d.end() && std::get_if<bool>(&it->second) && *std::get_if<bool>(&it->second)) {
      return true;
    }
  }
  return false;
}

void ThongAmNativeBridge::StartWasapiLoopback() {
  StopCapture();
  capturing_.store(true);
  capture_thread_ = std::thread([this]() {
    CoInitializeEx(nullptr, COINIT_MULTITHREADED);
    IMMDeviceEnumerator* enumerator = nullptr;
    IMMDevice* device = nullptr;
    IAudioClient* audio_client = nullptr;
    IAudioCaptureClient* capture_client = nullptr;
    WAVEFORMATEX* mix_format = nullptr;

    do {
      if (FAILED(CoCreateInstance(__uuidof(MMDeviceEnumerator), nullptr, CLSCTX_ALL,
                                  __uuidof(IMMDeviceEnumerator), reinterpret_cast<void**>(&enumerator)))) break;
      if (FAILED(enumerator->GetDefaultAudioEndpoint(eRender, eConsole, &device))) break;
      if (FAILED(device->Activate(__uuidof(IAudioClient), CLSCTX_ALL, nullptr,
                                  reinterpret_cast<void**>(&audio_client)))) break;
      if (FAILED(audio_client->GetMixFormat(&mix_format)) || !mix_format) break;
      if (FAILED(audio_client->Initialize(AUDCLNT_SHAREMODE_SHARED, AUDCLNT_STREAMFLAGS_LOOPBACK,
                                          10000000, 0, mix_format, nullptr))) break;
      if (FAILED(audio_client->GetService(__uuidof(IAudioCaptureClient),
                                          reinterpret_cast<void**>(&capture_client)))) break;
      if (FAILED(audio_client->Start())) break;

      const uint32_t src_rate = mix_format->nSamplesPerSec;
      const uint16_t src_ch = mix_format->nChannels;
      const bool is_float = (mix_format->wFormatTag == WAVE_FORMAT_IEEE_FLOAT) ||
                            (mix_format->wFormatTag == WAVE_FORMAT_EXTENSIBLE && mix_format->wBitsPerSample == 32);
      const double step = static_cast<double>(src_rate) / 16000.0;

      std::vector<int16_t> utterance;
      int voiced_chunks = 0;
      int silent_chunks = 0;

      while (capturing_.load()) {
        Sleep(40);
        UINT32 packet_len = 0;
        while (SUCCEEDED(capture_client->GetNextPacketSize(&packet_len)) && packet_len > 0) {
          BYTE* data = nullptr;
          UINT32 num_frames = 0;
          DWORD flags = 0;
          if (FAILED(capture_client->GetBuffer(&data, &num_frames, &flags, nullptr, nullptr))) break;

          double sum_sq = 0.0;
          size_t added = 0;
          for (double idx = 0.0; static_cast<UINT32>(idx) < num_frames; idx += step) {
            UINT32 frame = static_cast<UINT32>(idx);
            float mono = 0.0f;
            if (!(flags & AUDCLNT_BUFFERFLAGS_SILENT) && data != nullptr) {
              if (is_float) {
                const float* fptr = reinterpret_cast<const float*>(data) + frame * src_ch;
                for (uint16_t c = 0; c < src_ch; ++c) mono += fptr[c];
                mono /= static_cast<float>(src_ch);
              } else {
                const int16_t* sptr = reinterpret_cast<const int16_t*>(data) + frame * src_ch;
                for (uint16_t c = 0; c < src_ch; ++c) mono += static_cast<float>(sptr[c]) / 32768.0f;
                mono /= static_cast<float>(src_ch);
              }
            }
            int32_t pcm = static_cast<int32_t>(std::clamp(mono, -1.0f, 1.0f) * 32767.0f);
            utterance.push_back(static_cast<int16_t>(pcm));
            sum_sq += static_cast<double>(pcm) * static_cast<double>(pcm);
            added++;
          }
          capture_client->ReleaseBuffer(num_frames);

          if (added > 0) {
            double rms = std::sqrt(sum_sq / static_cast<double>(added));
            if (rms > 250.0) {
              voiced_chunks++;
              silent_chunks = 0;
            } else if (voiced_chunks > 0) {
              silent_chunks++;
            } else {
              utterance.clear();
            }
          }

          if ((voiced_chunks >= 4 && silent_chunks >= 12) || utterance.size() >= 16000 * 8) {
            if (utterance.size() >= 4000) {
              EmitWavChunk(BuildWav16kMono(utterance));
            }
            utterance.clear();
            voiced_chunks = 0;
            silent_chunks = 0;
          }
        }
      }
      audio_client->Stop();
    } while (false);

    if (mix_format) CoTaskMemFree(mix_format);
    if (capture_client) capture_client->Release();
    if (audio_client) audio_client->Release();
    if (device) device->Release();
    if (enumerator) enumerator->Release();
    CoUninitialize();
  });
}

void ThongAmNativeBridge::StopCapture() {
  capturing_.store(false);
  if (capture_thread_.joinable()) {
    capture_thread_.join();
  }
}

void ThongAmNativeBridge::EmitWavChunk(const std::vector<uint8_t>& wav_bytes) {
  std::lock_guard<std::mutex> lock(sink_mutex_);
  if (event_sink_) {
    event_sink_->Success(flutter::EncodableValue(wav_bytes));
  }
}
