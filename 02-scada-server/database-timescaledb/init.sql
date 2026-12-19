-- ==============================================================================
-- Inisialisasi Skema TimescaleDB untuk SCADA IoT (4-20mA & Pulse)
-- ==============================================================================

CREATE EXTENSION IF NOT EXISTS timescaledb;

CREATE TABLE IF NOT EXISTS sensor_telemetry (
    time            TIMESTAMPTZ      NOT NULL,
    gateway_id      TEXT             NOT NULL,
    slave_id        INTEGER          NOT NULL DEFAULT 1,
    channel         INTEGER          NOT NULL DEFAULT 1,
    raw_value       DOUBLE PRECISION,
    current_ma      DOUBLE PRECISION NOT NULL,
    current_ma_ch2  DOUBLE PRECISION,
    eng_value       DOUBLE PRECISION NOT NULL,
    eng_unit        TEXT             DEFAULT 'bar',
    pulse_count     BIGINT           DEFAULT 0,
    pulse_hz        DOUBLE PRECISION DEFAULT 0,
    status          TEXT             NOT NULL DEFAULT 'NORMAL',
    source          TEXT             DEFAULT 'modbus-rtu'
);

SELECT create_hypertable('sensor_telemetry', 'time', if_not_exists => TRUE);

CREATE INDEX IF NOT EXISTS idx_telemetry_gateway_time
    ON sensor_telemetry (gateway_id, time DESC);

CREATE INDEX IF NOT EXISTS idx_telemetry_status_time
    ON sensor_telemetry (status, time DESC);

CREATE TABLE IF NOT EXISTS gateway_status (
    time            TIMESTAMPTZ      NOT NULL,
    gateway_id      TEXT             NOT NULL,
    status          TEXT             NOT NULL,
    detail          TEXT,
    source          TEXT             DEFAULT 'heartbeat'
);

SELECT create_hypertable('gateway_status', 'time', if_not_exists => TRUE);

CREATE INDEX IF NOT EXISTS idx_gateway_status_time
    ON gateway_status (gateway_id, time DESC);
