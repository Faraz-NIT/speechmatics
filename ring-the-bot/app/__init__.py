from fastapi import FastAPI

app = FastAPI(title="Ring The Bot", version="1.0.0")

from app.routes import webhook, call, dashboard_api  # noqa
