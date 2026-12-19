from __future__ import annotations

from datetime import datetime, timezone
from typing import Any

import asyncpg

from .config import settings


class Database:
    """Async TimescaleDB/PostgreSQL connection pool wrapper."""

    def __init__(self) -> None:
        self.pool: asyncpg.Pool | None = None

    async def connect(self) -> None:
        self.pool = await asyncpg.create_pool(
            host=settings.db_host,
            port=settings.db_port,
            user=settings.db_user,
            password=settings.db_password,
            database=settings.db_name,
            min_size=2,
            max_size=10,
        )

    async def close(self) -> None:
        if self.pool is not None:
            await self.pool.close()
            self.pool = None

    @staticmethod
    def parse_ts(raw_ts: Any) -> datetime:
        if raw_ts is None:
            return datetime.now(timezone.utc)
        if isinstance(raw_ts, (int, float)):
            # Convert milliseconds to seconds when epoch > 1e12
            val = raw_ts / 1000.0 if raw_ts > 1e12 else float(raw_ts)
            return datetime.fromtimestamp(val, tz=timezone.utc)
        return datetime.now(timezone.utc)

    async def insert_telemetry(self, data: dict[str, Any]) -> dict[str, Any]:
        assert self.pool is not None
        ts = self.parse_ts(data.get("ts"))
        row = {
            "time": ts,
            "gateway_id": str(data.get("gateway_id", "unknown")),
            "slave_id": int(data.get("slave_id", 1)),
            "channel": int(data.get("channel", 1)),
            "raw_value": float(data["raw_value"]) if data.get("raw_value") is not None else None,
            "current_ma": float(data.get("current_ma", 0.0)),
            "current_ma_ch2": float(data["current_ma_ch2"]) if data.get("current_ma_ch2") is not None else None,
            "eng_value": float(data.get("eng_value", 0.0)),
            "eng_unit": str(data.get("eng_unit", "bar")),
            "pulse_count": int(data.get("pulse_count", 0)),
            "pulse_hz": float(data.get("pulse_hz", 0.0)),
            "status": str(data.get("status", "NORMAL")),
            "source": str(data.get("source", "modbus-rtu")),
        }
        await self.pool.execute(
            """
            INSERT INTO sensor_telemetry (
                time, gateway_id, slave_id, channel, raw_value,
                current_ma, current_ma_ch2, eng_value, eng_unit,
                pulse_count, pulse_hz, status, source
            ) VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13)
            """,
            row["time"],
            row["gateway_id"],
            row["slave_id"],
            row["channel"],
            row["raw_value"],
            row["current_ma"],
            row["current_ma_ch2"],
            row["eng_value"],
            row["eng_unit"],
            row["pulse_count"],
            row["pulse_hz"],
            row["status"],
            row["source"],
        )
        return {**row, "time": ts.isoformat()}

    async def insert_gateway_status(self, data: dict[str, Any]) -> dict[str, Any]:
        assert self.pool is not None
        ts = self.parse_ts(data.get("ts"))
        gateway_id = str(data.get("gateway_id", "unknown"))
        status = str(data.get("status", "UNKNOWN"))
        detail = str(data.get("detail", ""))
        source = str(data.get("source", "heartbeat"))
        await self.pool.execute(
            """
            INSERT INTO gateway_status (time, gateway_id, status, detail, source)
            VALUES ($1, $2, $3, $4, $5)
            """,
            ts,
            gateway_id,
            status,
            detail,
            source,
        )
        return {
            "time": ts.isoformat(),
            "gateway_id": gateway_id,
            "status": status,
            "detail": detail,
            "source": source,
        }

    async def fetch_latest(self) -> list[dict[str, Any]]:
        assert self.pool is not None
        records = await self.pool.fetch(
            """
            SELECT DISTINCT ON (gateway_id)
                time, gateway_id, slave_id, channel, raw_value,
                current_ma, current_ma_ch2, eng_value, eng_unit,
                pulse_count, pulse_hz, status, source
            FROM sensor_telemetry
            ORDER BY gateway_id, time DESC
            """
        )
        return [
            {**dict(r), "time": r["time"].isoformat()}
            for r in records
        ]

    async def fetch_telemetry(
        self, gateway_id: str | None = None, minutes: int = 60, limit: int = 300
    ) -> list[dict[str, Any]]:
        assert self.pool is not None
        if gateway_id:
            records = await self.pool.fetch(
                """
                SELECT time, gateway_id, slave_id, channel, raw_value,
                       current_ma, current_ma_ch2, eng_value, eng_unit,
                       pulse_count, pulse_hz, status, source
                FROM sensor_telemetry
                WHERE gateway_id = $1
                  AND time >= NOW() - ($2 * INTERVAL '1 minute')
                ORDER BY time DESC
                LIMIT $3
                """,
                gateway_id,
                minutes,
                limit,
            )
        else:
            records = await self.pool.fetch(
                """
                SELECT time, gateway_id, slave_id, channel, raw_value,
                       current_ma, current_ma_ch2, eng_value, eng_unit,
                       pulse_count, pulse_hz, status, source
                FROM sensor_telemetry
                WHERE time >= NOW() - ($1 * INTERVAL '1 minute')
                ORDER BY time DESC
                LIMIT $2
                """,
                minutes,
                limit,
            )
        return [
            {**dict(r), "time": r["time"].isoformat()}
            for r in reversed(records)
        ]

    async def fetch_gateways(self) -> list[dict[str, Any]]:
        assert self.pool is not None
        records = await self.pool.fetch(
            """
            SELECT DISTINCT ON (gateway_id)
                time, gateway_id, status, detail, source
            FROM gateway_status
            ORDER BY gateway_id, time DESC
            """
        )
        return [{**dict(r), "time": r["time"].isoformat()} for r in records]

    async def fetch_alarms(self, limit: int = 50) -> list[dict[str, Any]]:
        assert self.pool is not None
        records = await self.pool.fetch(
            """
            SELECT time, gateway_id, current_ma, eng_value, eng_unit, status, source
            FROM sensor_telemetry
            WHERE status <> 'NORMAL'
            ORDER BY time DESC
            LIMIT $1
            """,
            limit,
        )
        return [{**dict(r), "time": r["time"].isoformat()} for r in records]


db = Database()
