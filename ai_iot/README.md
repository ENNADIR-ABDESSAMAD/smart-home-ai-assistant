# Assistant IA pour Maison Intelligente

Projet final: assistant de maison intelligente avec Flask, Ollama, dashboard web et ESP32 sur Wokwi.

## Fonctionnalites

- Commandes en langage naturel pour allumer/eteindre la lumiere.
- Commandes en langage naturel pour regler la ventilation.
- Dashboard HTML/CSS/JS avec etat en temps reel.
- Simulation Wokwi integree: <https://wokwi.com/projects/445530383550426113>.
- Temperature envoyee par un capteur DHT22 simule.
- Historique des temperatures.
- Prediction des temperatures des prochaines 24h par regression lineaire.
- Controle d'un relais ventilateur et d'une LED lumiere via ESP32.

## Structure

```text
ai_iot/
  agent.py              # Assistant Ollama + tool calling + fallback mots-cles
  server.py             # Serveur Flask, API IoT, dashboard
  predictor.py          # Modele simple de prediction temperature
  requirements.txt      # Dependances Python
  templates/index.html  # Dashboard
  static/style.css      # Styles dashboard
  static/app.js         # Logique dashboard et graphiques
  wokwi/diagram.json    # Circuit Wokwi adapte au projet fourni
  wokwi/sketch.ino      # Code ESP32 adapte au projet fourni
  wokwi/libraries.txt   # Bibliotheque DHT
```

## Installation

```powershell
cd "c:\Users\user\OneDrive\Documents\projet 15JUIN\ai_iot"
python -m venv .venv
.\.venv\Scripts\Activate.ps1
pip install -r requirements.txt
```

Installez Ollama et telechargez le modele:

```powershell
ollama pull llama3.2
```

## Lancer le systeme

Terminal 1, demarrer Flask:

```powershell
python server.py
```

Ouvrez le dashboard:

```text
http://localhost:5000
```

Terminal 2, exposer Flask avec ngrok pour Wokwi:

```powershell
ngrok http --scheme http 5000
```

Copiez l'URL `Forwarding` de ngrok, puis remplacez `http://XXXX.ngrok-free.app` dans `wokwi/sketch.ino`.

Terminal 3, tester l'agent en ligne de commande:

```powershell
python agent.py
```

## Wokwi

Projet de reference: <https://wokwi.com/projects/445530383550426113>

Le code local garde les pins du projet fourni et ajoute la communication avec Flask:

| Element | ESP32 |
| --- | --- |
| DHT22 SDA | D15 |
| DHT22 VCC | 3V3 |
| DHT22 GND | GND |
| Relay IN | D2 |
| Relay VCC | 5V |
| Relay GND | GND |
| LED lumiere anode | D16 via resistance 220 ohm |
| LED lumiere cathode | GND |

Dans Wokwi:

1. Ouvrez <https://wokwi.com/projects/445530383550426113>.
2. Remplacez le sketch par `wokwi/sketch.ino`.
3. Remplacez/completez le diagram avec `wokwi/diagram.json` si necessaire.
4. Ajoutez `wokwi/libraries.txt`.
5. Remplacez `serverUrl` par l'URL ngrok.
6. Lancez la simulation.

## Commandes de test

Dans le dashboard ou dans `agent.py`:

```text
allume la lumiere
eteins la lumiere
augmente la ventilation
diminue la ventilation
arrete la ventilation
quel est l'etat de la maison ?
quelle est la temperature ?
```

## API principale

- `GET /api/state`: etat complet, historique et predictions.
- `POST /lamp`: `{"action": "ON"}` ou `{"action": "OFF"}`.
- `POST /fan`: `{"speed": 75}`.
- `POST /temperature`: `{"value": 23.5}`.
- `POST /api/assistant`: `{"message": "allume la lumiere"}`.
- `GET /status`: etat texte de la LED pour ESP32.
- `GET /fan-status`: vitesse texte du ventilateur pour ESP32.
