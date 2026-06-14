from __future__ import annotations

from datetime import datetime, timedelta
from typing import Iterable


def _hours_since_start(points: list[dict]) -> list[float]:
    start = datetime.fromisoformat(points[0]["timestamp"])
    return [
        (datetime.fromisoformat(point["timestamp"]) - start).total_seconds() / 3600
        for point in points
    ]


def predict_temperatures(history: Iterable[dict], hours: int = 24) -> list[dict]:
    """Predict future temperatures with a tiny linear regression.

    The project requirement mentions regression models such as SVR or KNN. This
    implementation keeps the TP easy to run by avoiding heavy ML dependencies.
    """
    points = list(history)[-48:]
    if not points:
        now = datetime.now()
        return [
            {"timestamp": (now + timedelta(hours=i)).isoformat(timespec="minutes"), "value": 22.0}
            for i in range(1, hours + 1)
        ]

    if len(points) == 1:
        last = points[-1]
        last_time = datetime.fromisoformat(last["timestamp"])
        return [
            {
                "timestamp": (last_time + timedelta(hours=i)).isoformat(timespec="minutes"),
                "value": round(float(last["value"]), 2),
            }
            for i in range(1, hours + 1)
        ]

    x_values = _hours_since_start(points)
    y_values = [float(point["value"]) for point in points]

    x_mean = sum(x_values) / len(x_values)
    y_mean = sum(y_values) / len(y_values)
    numerator = sum((x - x_mean) * (y - y_mean) for x, y in zip(x_values, y_values))
    denominator = sum((x - x_mean) ** 2 for x in x_values) or 1.0
    slope = numerator / denominator
    slope = max(-0.35, min(0.35, slope))
    intercept = y_mean - slope * x_mean

    last_time = datetime.fromisoformat(points[-1]["timestamp"])
    last_x = x_values[-1]

    predictions = []
    for hour in range(1, hours + 1):
        predicted = max(-10.0, min(50.0, intercept + slope * (last_x + hour)))
        predictions.append(
            {
                "timestamp": (last_time + timedelta(hours=hour)).isoformat(timespec="minutes"),
                "value": round(predicted, 2),
            }
        )

    return predictions
