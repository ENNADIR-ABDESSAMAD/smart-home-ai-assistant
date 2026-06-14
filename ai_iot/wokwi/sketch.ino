#include <WiFi.h>
#include <HTTPClient.h>
#include "DHT.h"

const char* ssid = "Wokwi-GUEST";
const char* password = "";

// Tunnel public vers Flask, sans slash final.
const char* serverUrl = "https://occupied-friends-bizarre-skins.trycloudflare.com";

#define DHTPIN 15
#define DHTTYPE DHT22

const int RELAY_PIN = 2;
const int LIGHT_LED_PIN = 16;
const int TEMP_THRESHOLD = 30;

DHT dht(DHTPIN, DHTTYPE);

String getText(String path) {
  HTTPClient http;
  http.begin(String(serverUrl) + path);
  int code = http.GET();
  String body = "";
  if (code == 200) {
    body = http.getString();
  } else {
    Serial.println("GET " + path + " -> " + String(code));
  }
  http.end();
  return body;
}

void postTemperature(float value) {
  HTTPClient http;
  http.begin(String(serverUrl) + "/temperature");
  http.addHeader("Content-Type", "application/json");
  String payload = "{\"value\":" + String(value, 2) + "}";
  int code = http.POST(payload);
  Serial.println("POST temperature -> " + String(code));
  http.end();
}

void setup() {
  Serial.begin(115200);
  dht.begin();
  pinMode(RELAY_PIN, OUTPUT);
  pinMode(LIGHT_LED_PIN, OUTPUT);
  digitalWrite(RELAY_PIN, LOW);
  digitalWrite(LIGHT_LED_PIN, LOW);

  Serial.println("Connexion WiFi...");
  WiFi.begin(ssid, password, 6);
  while (WiFi.status() != WL_CONNECTED) {
    delay(500);
    Serial.print(".");
  }
  Serial.println("\nConnecte au WiFi Wokwi-GUEST.");
}

void loop() {
  if (WiFi.status() != WL_CONNECTED) {
    return;
  }

  String light = getText("/status");
  light.trim();
  digitalWrite(LIGHT_LED_PIN, light == "ON" ? HIGH : LOW);

  String fan = getText("/fan-status");
  fan.trim();
  int speed = constrain(fan.toInt(), 0, 100);
  bool dashboardFanOn = speed > 0;

  float temperature = dht.readTemperature();
  bool temperatureFanOn = false;
  if (isnan(temperature)) {
    Serial.println("Failed to read DHT22!");
  } else {
    temperatureFanOn = temperature > TEMP_THRESHOLD;
    postTemperature(temperature);
  }

  bool fanOn = dashboardFanOn || temperatureFanOn;
  digitalWrite(RELAY_PIN, fanOn ? HIGH : LOW);

  Serial.println(
    "Light: " + light +
    " | Fan: " + String(fanOn ? "ON" : "OFF") +
    " | Dashboard: " + String(speed) + "%" +
    " | Temp: " + String(temperature, 1) + " C"
  );
  delay(2000);
}
