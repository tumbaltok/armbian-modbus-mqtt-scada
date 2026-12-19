from __future__ import annotations

import asyncio
import json
import logging
import random
from contextlib import asynccontextmanager
from typing import Any

import paho.mqtt.client as mqtt
from fastapi import FastAPI, Query, WebSocket, WebSocketDisconnect
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel

from .config import settings
from .db import db

logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s [%(levelname)s] %(name)s: %(message)s",
)
logger = logging.getLogger("scada-bridge")


class ConnectionManager:
    """Manages active WebSocket clients for real-time SCADA UI updates."""

    def __init__(self) -> None:
        self.active: set[WebSocket] = set()

    async def connect(self, ws: WebSocket) -> None:
        await ws.accept()
        self.active.add(ws)
        logger.info("WebSocket client connected (%d total)", len(self.active))

    def disconnect(self, ws: WebSocket) -> None:
        self.active.discard(ws)
        logger.info("WebSocket client disconnected (%d total)", len(self.active))

    async def broadcast(self, message: dict[str, Any]) -> None:
        if not self.active:
            return
        payload = json.dumps(message)
        stale: list[WebSocket] = []
        for ws in list(self.active):
            try:
                await ws.send_text(payload)
            except Exception:
                stale.append(ws)
        for ws in stale:
            self.active.discard(ws)


ws_manager = ConnectionManager()
mqtt_state = {"connected": False}
message_queue: asyncio.Queue[tuple[str, dict[str, Any]]] = asyncio.Queue()


def _extract_gateway_id(topic: str) -> str:
    parts = topic.split("/")
    return parts[1] if len(parts) >= 2 else "unknown"


def start_mqtt_client(loop: asyncio.AbstractEventLoop) -> mqtt.Client:
    client = mqtt.Client(mqtt.CallbackAPIVersion.VERSION2, client_id="scada-backend-bridge")
    if settings.mqtt_username:
        client.username_pw_set(settings.mqtt_username, settings.mqtt_password)

    telemetry_topic = f"{settings.mqtt_topic_prefix}/+/telemetry"
    status_topic = f"{settings.mqtt_topic_prefix}/+/status"

    def on_connect(cli: mqtt.Client, _userdata: Any, _flags: Any, reason_code: Any, _props: Any) -> None:
        mqtt_state["connected"] = not reason_code.is_failure
        logger.info("MQTT connected=%s (rc=%s)", mqtt_state["connected"], reason_code)
        cli.subscribe([(telemetry_topic, 1), (status_topic, 1)])

    def on_disconnect(_cli: mqtt.Client, _userdata: Any, _flags: Any, reason_code: Any, _props: Any) -> None:
        mqtt_state["connected"] = False
        logger.warning("MQTT disconnected (rc=%s)", reason_code)

    def on_message(_cli: mqtt.Client, _userdata: Any, msg: mqtt.MQTTMessage) -> None:
        try:
            payload = json.loads(msg.payload.decode("utf-8"))
        except Exception as exc:
            logger.warning("Invalid JSON on %s: %s", msg.topic, exc)
            return

        if "gateway_id" not in payload:
            payload["gateway_id"] = _extract_gateway_id(msg.topic)

        kind = "status" if msg.topic.endswith("/status") else "telemetry"
        loop.call_soon_threadsafe(message_queue.put_nowait, (kind, payload))

    client.on_connect = on_connect
    client.on_disconnect = on_disconnect
    client.on_message = on_message
    client.reconnect_delay_set(min_delay=1, max_delay=30)
    client.connect_async(settings.mqtt_host, settings.mqtt_port, keepalive=30)
    client.loop_start()
    return client


async def mqtt_worker() -> None:
    while True:
        kind, payload = await message_queue.get()
        try:
            if kind == "telemetry":
                saved = await db.insert_telemetry(payload)
                await ws_manager.broadcast({"type": "telemetry", "data": saved})
            else:
                saved = await db.insert_gateway_status(payload)
                await ws_manager.broadcast({"type": "status", "data": saved})
        except Exception as exc:
            logger.exception("Failed processing %s message: %s", kind, exc)
        finally:
            message_queue.task_done()


@asynccontextmanager
async def lifespan(_app: FastAPI):
    await db.connect()
    loop = asyncio.get_running_loop()
    worker_task = asyncio.create_task(mqtt_worker())
    mqtt_client = start_mqtt_client(loop)
    try:
        yield
    finally:
        mqtt_client.loop_stop()
        mqtt_client.disconnect()
        worker_task.cancel()
        await db.close()


app = FastAPI(
    title="SCADA IoT Server Bridge API",
    description="REST API & WebSocket bridge for STB HG680P Modbus/4-20mA MQTT telemetry",
    version="1.0.0",
    lifespan=lifespan,
)

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)


class SimulatePayload(BaseModel):
    gateway_id: str = "stb-hg680p-01"
    current_ma: float | None = None
    eng_unit: str = "bar"
    pulse_increment: int = 3


@app.get("/api/v1/health")
async def health() -> dict[str, Any]:
    db_ok = db.pool is not None
    return {
        "status": "ok" if (db_ok and mqtt_state["connected"]) else "degraded",
        "database": "connected" if db_ok else "disconnected",
        "mqtt": "connected" if mqtt_state["connected"] else "disconnected",
        "ws_clients": len(ws_manager.active),
    }


@app.get("/api/v1/latest")
async def get_latest() -> dict[str, Any]:
    items = await db.fetch_latest()
    return {"count": len(items), "items": items}


@app.get("/api/v1/telemetry")
async def get_telemetry(
    gateway_id: str | None = None,
    minutes: int = Query(60, ge=1, le=10080),
    limit: int = Query(300, ge=1, le=5000),
) -> dict[str, Any]:
    items = await db.fetch_telemetry(gateway_id=gateway_id, minutes=minutes, limit=limit)
    return {"count": len(items), "items": items}


@app.get("/api/v1/gateways")
async def get_gateways() -> dict[str, Any]:
    items = await db.fetch_gateways()
    return {"count": len(items), "items": items}


@app.get("/api/v1/alarms")
async def get_alarms(limit: int = Query(50, ge=1, le=500)) -> dict[str, Any]:
    items = await db.fetch_alarms(limit=limit)
    return {"count": len(items), "items": items}


@app.post("/api/v1/simulate")
async def simulate_reading(body: SimulatePayload) -> dict[str, Any]:
    """Inject a synthetic 4-20mA + Pulse reading for server/UI testing."""
    ma = body.current_ma if body.current_ma is not None else round(random.uniform(4.0, 20.0), 3)
    ratio = (ma - 4.0) / 16.0
    eng = round(ratio * 100.0, 3)
    raw = round(4000 + ratio * 16000)

    status = "NORMAL"
    if ma < 3.8:
        status = "WIRE_BREAK"
    elif ma > 20.5:
        status = "OVER_RANGE"
    elif ma >= 18.0:
        status = "HIGH_ALARM"

    latest = await db.fetch_latest()
    prev_pulse = latest[0]["pulse_count"] if latest else 0

    saved = await db.insert_telemetry(
        {
            "gateway_id": body.gateway_id,
            "slave_id": 1,
            "channel": 1,
            "raw_value": raw,
            "current_ma": ma,
            "current_ma_ch2": round(max(4.0, min(20.0, ma * 0.85)), 3),
            "eng_value": eng,
            "eng_unit": body.eng_unit,
            "pulse_count": prev_pulse + body.pulse_increment,
            "pulse_hz": round(body.pulse_increment / 2.0, 2),
            "status": status,
            "source": "simulator",
        }
    )
    await db.insert_gateway_status(
        {
            "gateway_id": body.gateway_id,
            "status": "ONLINE",
            "detail": "Simulated gateway telemetry",
            "source": "simulator",
        }
    )
    await ws_manager.broadcast({"type": "telemetry", "data": saved})
    return {"ok": True, "data": saved}


@app.websocket("/ws")
async def websocket_endpoint(ws: WebSocket) -> None:
    await ws_manager.connect(ws)
    try:
        latest = await db.fetch_latest()
        await ws.send_text(json.dumps({"type": "snapshot", "data": latest}))
        while True:
            # Keep connection alive; ignore client pings
            await ws.receive_text()
    except WebSocketDisconnect:
        ws_manager.disconnect(ws)
    except Exception:
        ws_manager.disconnect(ws)
