-- Opsional: Aktifkan kompresi & auto-hapus data lebih dari 90 hari
ALTER TABLE sensor_telemetry SET (
    timescaledb.compress,
    timescaledb.compress_segmentby = 'gateway_id'
);

SELECT add_compression_policy('sensor_telemetry', INTERVAL '7 days', if_not_exists => TRUE);
SELECT add_retention_policy('sensor_telemetry', INTERVAL '90 days', if_not_exists => TRUE);
