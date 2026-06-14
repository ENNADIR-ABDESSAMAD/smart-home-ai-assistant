from __future__ import annotations

import json
import os
from dataclasses import dataclass

import requests

OLLAMA_URL = os.getenv("OLLAMA_URL", "http://localhost:11434/api/chat")
FLASK_URL = os.getenv("FLASK_URL", "http://localhost:5000")
MODEL = os.getenv("OLLAMA_MODEL", "llama3.2")

TOOLS = [
    {
        "type": "function",
        "function": {
            "name": "control_light",
            "description": "Allumer ou eteindre la lumiere de la maison.",
            "parameters": {
                "type": "object",
                "properties": {"action": {"type": "string", "enum": ["ON", "OFF"]}},
                "required": ["action"],
            },
        },
    },
    {
        "type": "function",
        "function": {
            "name": "control_fan",
            "description": "Regler la ventilation de la maison entre 0 et 100 pourcent.",
            "parameters": {
                "type": "object",
                "properties": {"speed": {"type": "integer", "minimum": 0, "maximum": 100}},
                "required": ["speed"],
            },
        },
    },
    {
        "type": "function",
        "function": {
            "name": "get_home_status",
            "description": "Lire l'etat actuel: lumiere, ventilation et temperature.",
            "parameters": {"type": "object", "properties": {}},
        },
    },
]

SYSTEM_PROMPT = """Tu es un assistant IA pour une maison intelligente.
Tu controles deux appareils:
- lumiere: appelle control_light avec ON ou OFF
- ventilation: appelle control_fan avec une vitesse entre 0 et 100
Tu peux aussi lire l'etat avec get_home_status.
Reponds toujours en francais, de maniere courte et claire."""


@dataclass
class SmartHomeAgent:
    flask_url: str = FLASK_URL
    ollama_url: str = OLLAMA_URL
    model: str = MODEL

    def control_light(self, action: str) -> str:
        action = action.upper()
        response = requests.post(f"{self.flask_url}/lamp", json={"action": action}, timeout=5)
        response.raise_for_status()
        return "Lumiere allumee." if action == "ON" else "Lumiere eteinte."

    def control_fan(self, speed: int) -> str:
        speed = max(0, min(100, int(speed)))
        response = requests.post(f"{self.flask_url}/fan", json={"speed": speed}, timeout=5)
        response.raise_for_status()
        if speed == 0:
            return "Ventilation arretee."
        return f"Ventilation reglee a {speed}%."

    def get_home_status(self) -> str:
        response = requests.get(f"{self.flask_url}/api/state", timeout=5)
        response.raise_for_status()
        data = response.json()
        return (
            f"Lumiere: {data['light']}, ventilation: {data['fan_speed']}%, "
            f"temperature: {data['temperature']} C."
        )

    def _run_tool(self, name: str, arguments: dict) -> str:
        if name == "control_light":
            return self.control_light(arguments["action"])
        if name == "control_fan":
            return self.control_fan(arguments["speed"])
        if name == "get_home_status":
            return self.get_home_status()
        return f"Outil inconnu: {name}"

    def _fallback(self, text: str) -> str | None:
        message = text.lower()

        if any(word in message for word in ["allume", "allumer", "lumiere on", "lampe on"]):
            return self.control_light("ON")
        if any(word in message for word in ["eteins", "eteindre", "éteins", "éteindre", "lumiere off", "lampe off"]):
            return self.control_light("OFF")

        if "ventil" in message or "fan" in message:
            if any(word in message for word in ["arrete", "arrête", "eteins", "éteins", "off"]):
                return self.control_fan(0)
            if any(word in message for word in ["augmente", "plus", "fort", "rapide"]):
                current = requests.get(f"{self.flask_url}/api/state", timeout=5).json()["fan_speed"]
                return self.control_fan(current + 25)
            if any(word in message for word in ["diminue", "moins", "baisse", "lent"]):
                current = requests.get(f"{self.flask_url}/api/state", timeout=5).json()["fan_speed"]
                return self.control_fan(current - 25)
            return self.control_fan(50)

        if any(word in message for word in ["etat", "état", "temperature", "température"]):
            return self.get_home_status()

        return None

    def chat(self, user_message: str) -> str:
        messages = [
            {"role": "system", "content": SYSTEM_PROMPT},
            {"role": "user", "content": user_message},
        ]

        try:
            while True:
                response = requests.post(
                    self.ollama_url,
                    json={
                        "model": self.model,
                        "messages": messages,
                        "tools": TOOLS,
                        "stream": False,
                        "options": {"temperature": 0},
                    },
                    timeout=30,
                )
                response.raise_for_status()
                message = response.json()["message"]
                messages.append(message)

                tool_calls = message.get("tool_calls") or []
                if not tool_calls:
                    fallback = self._fallback(user_message)
                    return fallback or message.get("content", "Je n'ai pas compris la commande.")

                for call in tool_calls:
                    function = call["function"]
                    arguments = function.get("arguments") or {}
                    if isinstance(arguments, str):
                        arguments = json.loads(arguments)
                    result = self._run_tool(function["name"], arguments)
                    messages.append({"role": "tool", "content": result})
        except requests.RequestException:
            try:
                fallback = self._fallback(user_message)
            except requests.RequestException:
                return "Le serveur Flask n'est pas disponible. Lancez d'abord python server.py."
            return fallback or "Ollama n'est pas disponible et aucune action claire n'a ete detectee."


if __name__ == "__main__":
    assistant = SmartHomeAgent()
    print("Assistant maison intelligente pret. Tapez quit pour quitter.")
    while True:
        user_input = input("Vous: ").strip()
        if user_input.lower() in {"quit", "q", "exit"}:
            break
        print(f"Assistant: {assistant.chat(user_input)}")
