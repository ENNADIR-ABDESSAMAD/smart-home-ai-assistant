const lightState = document.querySelector("#light-state");
const fanState = document.querySelector("#fan-state");
const fanSlider = document.querySelector("#fan-slider");
const fanMode = document.querySelector("#fan-mode");
const temperatureState = document.querySelector("#temperature-state");
const assistantReply = document.querySelector("#assistant-reply");
const commandInput = document.querySelector("#command");
const historyCount = document.querySelector("#history-count");

async function requestJson(url, options = {}) {
  const response = await fetch(url, {
    headers: { "Content-Type": "application/json" },
    ...options,
  });
  if (!response.ok) {
    const body = await response.json().catch(() => ({}));
    throw new Error(body.error || "Erreur serveur");
  }
  return response.json();
}

function drawLineChart(canvasId, points, color) {
  const canvas = document.querySelector(canvasId);
  const context = canvas.getContext("2d");
  const width = canvas.width;
  const height = canvas.height;
  const padding = 42;

  context.clearRect(0, 0, width, height);
  context.fillStyle = "#0b1120";
  context.fillRect(0, 0, width, height);

  if (!points.length) {
    return;
  }

  const values = points.map((point) => Number(point.value));
  const min = Math.min(...values) - 1;
  const max = Math.max(...values) + 1;
  const range = max - min || 1;

  context.strokeStyle = "rgba(148, 163, 184, 0.2)";
  context.lineWidth = 1;
  for (let i = 0; i < 5; i += 1) {
    const y = padding + (i * (height - padding * 2)) / 4;
    context.beginPath();
    context.moveTo(padding, y);
    context.lineTo(width - padding, y);
    context.stroke();
  }

  context.strokeStyle = color;
  context.lineWidth = 3;
  context.beginPath();
  points.forEach((point, index) => {
    const x = padding + (index * (width - padding * 2)) / Math.max(1, points.length - 1);
    const y = height - padding - ((Number(point.value) - min) / range) * (height - padding * 2);
    if (index === 0) {
      context.moveTo(x, y);
    } else {
      context.lineTo(x, y);
    }
  });
  context.stroke();

  context.fillStyle = "#cbd5e1";
  context.font = "18px Segoe UI";
  context.fillText(`${max.toFixed(1)} C`, 8, padding);
  context.fillText(`${min.toFixed(1)} C`, 8, height - padding);
}

function renderState(data) {
  lightState.textContent = data.light;
  fanState.textContent = data.fan_speed;
  fanSlider.value = data.fan_speed;
  fanMode.textContent = data.auto_fan_active
    ? `Auto Wokwi: temperature > ${data.fan_temperature_threshold} C`
    : "Controle manuel du dashboard.";
  temperatureState.textContent = data.temperature ?? "--";
  historyCount.textContent = `${data.temperature_history.length} mesures`;
  drawLineChart("#history-chart", data.temperature_history, "#38bdf8");
  drawLineChart("#prediction-chart", data.predictions, "#f59e0b");
}

async function refreshState() {
  const data = await requestJson("/api/state");
  renderState(data);
}

document.querySelectorAll("[data-light]").forEach((button) => {
  button.addEventListener("click", async () => {
    const data = await requestJson("/lamp", {
      method: "POST",
      body: JSON.stringify({ action: button.dataset.light }),
    });
    renderState(data);
  });
});

fanSlider.addEventListener("change", async () => {
  const data = await requestJson("/fan", {
    method: "POST",
    body: JSON.stringify({ speed: Number(fanSlider.value) }),
  });
  renderState(data);
});

async function sendCommand() {
  const message = commandInput.value.trim();
  if (!message) {
    return;
  }

  assistantReply.textContent = "Analyse de la commande...";
  try {
    const data = await requestJson("/api/assistant", {
      method: "POST",
      body: JSON.stringify({ message }),
    });
    assistantReply.textContent = data.reply;
    renderState(data.state);
    commandInput.value = "";
  } catch (error) {
    assistantReply.textContent = error.message;
  }
}

document.querySelector("#send-command").addEventListener("click", sendCommand);
commandInput.addEventListener("keydown", (event) => {
  if (event.key === "Enter") {
    sendCommand();
  }
});

refreshState();
setInterval(refreshState, 3000);
