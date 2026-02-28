"""
POST /webhook/grafana — entry point for the entire Ring The Bot flow
Grafana fires here → we prime Backboard → we call the engineer
"""
from fastapi import APIRouter, Request
from app import app
from app.memory.backboard_client import BackboardClient
from app.voice.twilio_handler import place_outbound_call
import os

router = APIRouter()
app.include_router(router)

@router.post("/webhook/grafana")
async def grafana_webhook(request: Request):
    body = await request.json()

    alert_name = body.get("ruleName", "Unknown Alert")
    service    = body.get("labels", {}).get("service", "unknown-service")
    alert_id   = body.get("alertId", "")

    # 1. Prime Backboard memory before the call
    bb = BackboardClient(engineer_id="oncall")
    context = await bb.prime_context(alert_name, service)

    # 2. Store alert context for the call handler to retrieve
    # (use Redis or in-memory store in a real implementation)
    active_alerts[alert_id] = {
        "alert_name": alert_name,
        "service": service,
        "context": context,
    }

    # 3. Place the outbound call
    base_url = os.getenv("PUBLIC_BASE_URL", "https://your-ngrok-url.ngrok.io")
    call_sid = place_outbound_call(base_url)

    return {"status": "call_placed", "call_sid": call_sid}

active_alerts = {}  # replace with Redis for production
