from __future__ import annotations

from datetime import datetime, timedelta
from threading import Lock

from flask import Flask, jsonify, render_template, request

from predictor import predict_temperatures

app = Flask(__name__)
state_lock = Lock()
FAN_TEMP_THRESHOLD = 30.0


@app.after_request
def add_cors_headers(response):
    response.headers["Access-Control-Allow-Origin"] = "*"
    response.headers["Access-Control-Allow-Headers"] = "Content-Type"
    response.headers["Access-Control-Allow-Methods"] = "GET, POST, OPTIONS"
    return response


def _initial_history() -> list[dict]:
    now = datetime.now()
    values = [22.0, 22.2, 22.4, 22.8, 23.1, 23.0]
    return [
        {
            "timestamp": (now - timedelta(minutes=5 * (len(values) - index))).isoformat(timespec="minutes"),
            "value": value,
        }
        for index, value in enumerate(values)
    ]


smart_home = {
    "light": "OFF",
    "fan_speed": 0,
    "temperature_history": _initial_history(),
}


def _effective_fan_speed() -> int:
    history = smart_home["temperature_history"]
    latest_temperature = history[-1]["value"] if history else None
    if latest_temperature is not None and latest_temperature > FAN_TEMP_THRESHOLD:
        return 100
    return smart_home["fan_speed"]


def _snapshot() -> dict:
    history = smart_home["temperature_history"]
    return {
        "light": smart_home["light"],
        "fan_speed": _effective_fan_speed(),
        "manual_fan_speed": smart_home["fan_speed"],
        "auto_fan_active": (history[-1]["value"] > FAN_TEMP_THRESHOLD) if history else False,
        "fan_temperature_threshold": FAN_TEMP_THRESHOLD,
        "temperature": history[-1]["value"] if history else None,
        "temperature_history": history[-60:],
        "predictions": predict_temperatures(history, hours=24),
    }


def _set_light(action: str) -> dict:
    action = action.upper()
    if action not in {"ON", "OFF"}:
        raise ValueError("L'action doit etre ON ou OFF.")
    smart_home["light"] = action
    return _snapshot()


def _set_fan_speed(speed: int) -> dict:
    smart_home["fan_speed"] = max(0, min(100, int(speed)))
    return _snapshot()


@app.get("/")
def dashboard():
    return render_template("index.html")


@app.get("/status")
def lamp_status():
    # Route compatible avec le TP initial: l'ESP32 lit uniquement l'etat LED.
    with state_lock:
        return smart_home["light"]


@app.get("/fan-status")
def fan_status():
    with state_lock:
        return str(_effective_fan_speed())


@app.get("/api/state")
def api_state():
    with state_lock:
        return jsonify(_snapshot())


@app.post("/lamp")
def lamp():
    payload = request.get_json(silent=True) or {}
    with state_lock:
        try:
            data = _set_light(payload.get("action", ""))
        except ValueError as exc:
            return jsonify({"error": str(exc)}), 400
    return jsonify(data)


@app.post("/fan")
def fan():
    payload = request.get_json(silent=True) or {}
    with state_lock:
        if "speed" in payload:
            data = _set_fan_speed(payload["speed"])
        else:
            action = str(payload.get("action", "")).upper()
            current = smart_home["fan_speed"]
            if action in {"UP", "PLUS", "AUGMENTE"}:
                data = _set_fan_speed(current + 25)
            elif action in {"DOWN", "MOINS", "DIMINUE"}:
                data = _set_fan_speed(current - 25)
            elif action == "OFF":
                data = _set_fan_speed(0)
            elif action == "ON":
                data = _set_fan_speed(max(current, 50))
            else:
                return jsonify({"error": "Action ventilateur inconnue."}), 400
    return jsonify(data)


@app.post("/temperature")
def temperature():
    payload = request.get_json(silent=True) or {}
    try:
        value = round(float(payload["value"]), 2)
    except (KeyError, TypeError, ValueError):
        return jsonify({"error": "Envoyez une temperature numerique: {'value': 23.5}"}), 400

    with state_lock:
        smart_home["temperature_history"].append(
            {"timestamp": datetime.now().isoformat(timespec="minutes"), "value": value}
        )
        smart_home["temperature_history"] = smart_home["temperature_history"][-200:]
        data = _snapshot()
    return jsonify(data)


@app.post("/api/assistant")
def assistant():
    payload = request.get_json(silent=True) or {}
    message = str(payload.get("message", "")).strip()
    if not message:
        return jsonify({"reply": "Ecrivez une commande.", "state": _snapshot()}), 400

    from agent import SmartHomeAgent

    agent = SmartHomeAgent()
    reply = agent.chat(message)
    with state_lock:
        data = _snapshot()
    return jsonify({"reply": reply, "state": data})


if __name__ == "__main__":
    app.run(host="0.0.0.0", port=5000, debug=True, threaded=True)
