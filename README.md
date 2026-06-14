# Smart Home AI Assistant

This repository contains a complete smart-home AI assistant project built for an IoT final assignment.

The system connects:

- A Python Flask backend that stores the smart-home state.
- An Ollama-powered assistant using `llama3.2` for natural language commands.
- A web dashboard for browser control and visualization.
- A Flutter visualizer app with a mobile-style profile menu.
- ESP32/Wokwi code for LED, fan relay, and DHT22 temperature simulation.

## Architecture

```text
User command
  -> Flask dashboard or Flutter app
  -> Flask API
  -> Ollama assistant / fallback intent detection
  -> Smart-home state
  -> ESP32 polls Flask public tunnel
  -> LED / relay / DHT22 behavior
```

## Project Layout

```text
ai_iot/
  agent.py              # Ollama assistant and tool calling
  server.py             # Flask backend and dashboard API
  predictor.py          # Temperature prediction logic
  templates/            # Flask HTML dashboard
  static/               # Dashboard CSS and JavaScript
  wokwi/                # ESP32 sketch and Wokwi diagram

smart_home_flutter/
  lib/main.dart         # Flutter smart-home visualizer
  web/                  # Flutter web shell
  windows/              # Flutter Windows project files
```

## Run The Flask Backend

```powershell
cd "ai_iot"
python -m pip install -r requirements.txt
python server.py
```

Open:

```text
http://localhost:5000
```

## Run Ollama

Install Ollama, then pull the model:

```powershell
ollama pull llama3.2
```

The assistant uses:

```text
http://localhost:11434/api/chat
```

## Run The Flutter Visualizer

```powershell
cd "smart_home_flutter"
flutter pub get
flutter run -d chrome --dart-define=API_BASE_URL=http://127.0.0.1:5000
```

The Flutter UI includes:

- AI command input.
- light controls.
- fan speed slider.
- temperature display.
- history and prediction charts.
- profile side menu using the same dark/cyan visual identity as the web dashboard.

## Wokwi / ESP32 Link

Wokwi cannot access `localhost`, so expose Flask with a public tunnel such as Cloudflare Tunnel or ngrok.

Update this line in `ai_iot/wokwi/sketch.ino`:

```cpp
const char* serverUrl = "https://your-public-tunnel-url";
```

Then run the Wokwi simulation. The ESP32 polls:

- `/status` for the light LED.
- `/fan-status` for the fan relay state.
- `/temperature` to send DHT22 readings back to Flask.

## Main API Endpoints

- `GET /api/state` returns full state, temperature history, and predictions.
- `POST /lamp` sets light state using `{"action": "ON"}` or `{"action": "OFF"}`.
- `POST /fan` sets fan speed using `{"speed": 50}`.
- `POST /temperature` receives ESP32 temperature readings.
- `POST /api/assistant` sends natural language commands to the assistant.
