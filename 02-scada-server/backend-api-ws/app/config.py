from pydantic_settings import BaseSettings


class Settings(BaseSettings):
    db_host: str = "timescaledb"
    db_port: int = 5432
    db_name: str = "scada_iot"
    db_user: str = "scada_admin"
    db_password: str = "ScadaStrongPassword123!"

    mqtt_host: str = "emqx"
    mqtt_port: int = 1883
    mqtt_topic_prefix: str = "scada"
    mqtt_username: str = ""
    mqtt_password: str = ""

    class Config:
        env_file = ".env"
        extra = "ignore"


settings = Settings()
