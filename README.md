# GemmaGarden

Point your iPhone at a plant. Get its name, a health check and care steps, with no internet and no account.

The photo never leaves the phone. Google's Gemma 4 E4B model runs on the device through [llama.cpp](https://github.com/ggml-org/llama.cpp), and every scan is saved in a local garden log.

> **Status: experiment.** It was written in April 2026. The app builds from a clean clone, but the current version has not been tested on a phone with the real model yet. Issues and pull requests are welcome.

## Build it

You need Xcode 26 or later (last built with 27.3), CMake (`brew install cmake`) and an iPhone with iOS 17 or later. The Simulator is not supported, because llama.cpp is built for real devices only.

1. Clone the repo and build llama.cpp. This takes a few minutes and pins the version the app was written against.

   ```bash
   git clone https://github.com/LordXyTh/GemmaGarden.git
   cd GemmaGarden
   ./build-llama-ios.sh
   ```

2. Open `GemmaGarden.xcodeproj`. Under Signing & Capabilities, pick your team and set your own bundle identifier.
3. Run it on your iPhone.

At this point the app is in **demo mode**: the camera and the whole flow work, but the results are sample data. A yellow banner on the result says so.

## Add the real model

1. Download two files from [unsloth/gemma-4-E4B-it-GGUF](https://huggingface.co/unsloth/gemma-4-E4B-it-GGUF):
   - `gemma-4-E4B-it-Q4_K_M.gguf` (about 5 GB)
   - `mmproj-F16.gguf` (about 1 GB)
2. Connect the iPhone to your Mac. In Finder, select the phone, open the Files tab, and drag both files onto GemmaGarden.
3. Quit the app and open it again.

The model needs a lot of memory. Expect it to fail on phones with less than 8 GB of RAM.

## How it works

| Part | What it does |
|---|---|
| `Views/`, `ViewModels/` | SwiftUI screens: garden log, scanner, result |
| `Services/CameraManager.swift` | Camera session, photo capture and resize |
| `Services/PlantInferenceService.swift` | Prompt, model choice (real or demo) and JSON parsing |
| `Services/LlamaInference.mm` | Objective-C++ bridge to llama.cpp and its vision support |
| `Models/PlantScan.swift` | Saved scans, in SwiftData |

## Known limits

- The context is 1,024 tokens to save memory. A long answer can be cut off, and the app then shows a parsing error.
- The health badge (healthy, needs attention, critical) comes from keywords in the model's summary, not from a separate check.
- The tests are still the empty Xcode templates.
- The model can be wrong. Do not use it to decide if a plant is safe to eat or safe for pets.

## License

The code is under the [MIT License](LICENSE). llama.cpp (MIT) and the Gemma 4 model are not part of this repo and have their own licenses.
