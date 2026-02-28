#!/bin/bash

# ============================================================
#  🚨 RING THE BOT — Project Setup Script
#  Voice AI Hackathon 2026
#  Run: chmod +x setup.sh && ./setup.sh
# ============================================================

set -e

PROJECT="ring-the-bot"
BOLD="\033[1m"
CYAN="\033[36m"
PURPLE="\033[35m"
GREEN="\033[32m"
RED="\033[31m"
YELLOW="\033[33m"
RESET="\033[0m"

echo ""
echo -e "${PURPLE}${BOLD}  🚨 RING THE BOT — Project Generator${RESET}"
echo -e "${CYAN}  Voice AI Hackathon 2026${RESET}"
echo ""

# ── Create root ──────────────────────────────────────────────
mkdir -p $PROJECT
cd $PROJECT
echo -e "${GREEN}✔ Created${RESET} $PROJECT/"

# ── Backend structure ─────────────────────────────────────────
mkdir -p app/voice
mkdir -p app/memory
mkdir -p app/ai
mkdir -p app/integrations
mkdir -p app/routes
mkdir -p runbooks
mkdir -p frontend/src

echo -e "${GREEN}✔ Created${RESET} directory tree"

# ── app/__init__.py ──────────────────────────────────────────
cat > app/__init__.py << 'EOF'
from fastapi import FastAPI

app = FastAPI(title="Ring The Bot", version="1.0.0")

from app.routes import webhook, call, dashboard_api  # noqa
EOF

# ── app/config.py ────────────────────────────────────────────
cat > app/config.py << 'EOF'
import os
from dotenv import load_dotenv

load_dotenv()

# Voice
SPEECHMATICS_API_KEY   = os.getenv("SPEECHMATICS_API_KEY")
TWILIO_ACCOUNT_SID     = os.getenv("TWILIO_ACCOUNT_SID")
TWILIO_AUTH_TOKEN      = os.getenv("TWILIO_AUTH_TOKEN")
TWILIO_PHONE_NUMBER    = os.getenv("TWILIO_PHONE_NUMBER")
ONCALL_PHONE_NUMBER    = os.getenv("ONCALL_PHONE_NUMBER")

# Memory & AI
BACKBOARD_API_KEY      = os.getenv("BACKBOARD_API_KEY")
BACKBOARD_ASSISTANT_ID = os.getenv("BACKBOARD_ASSISTANT_ID")
OPENAI_API_KEY         = os.getenv("OPENAI_API_KEY")

# Integrations
GRAFANA_URL            = os.getenv("GRAFANA_URL", "http://localhost:3000")
GRAFANA_API_KEY        = os.getenv("GRAFANA_API_KEY")
PAGERDUTY_API_KEY      = os.getenv("PAGERDUTY_API_KEY")
SLACK_WEBHOOK_URL      = os.getenv("SLACK_WEBHOOK_URL")
EOF

# ── app/voice/__init__.py ────────────────────────────────────
touch app/voice/__init__.py

# ── app/voice/speechmatics.py ───────────────────────────────
cat > app/voice/speechmatics.py << 'EOF'
"""
Speechmatics real-time STT
WebSocket streaming — telephony grade 8kHz audio
"""
import asyncio
import websockets
import json
from app.config import SPEECHMATICS_API_KEY

SPEECHMATICS_RT_URL = "wss://eu2.rt.speechmatics.com/v2"

class SpeechmaticsSTT:
    def __init__(self, on_transcript):
        self.on_transcript = on_transcript  # callback(text: str)
        self.ws = None

    async def connect(self):
        headers = {"Authorization": f"Bearer {SPEECHMATICS_API_KEY}"}
        self.ws = await websockets.connect(SPEECHMATICS_RT_URL, extra_headers=headers)
        await self.ws.send(json.dumps({
            "message": "StartRecognition",
            "audio_format": {"type": "raw", "encoding": "pcm_s16le", "sample_rate": 8000},
            "transcription_config": {
                "language": "en",
                "operating_point": "enhanced",
                "enable_partials": True,
            }
        }))

    async def send_audio(self, chunk: bytes):
        if self.ws:
            await self.ws.send(chunk)

    async def listen(self):
        async for message in self.ws:
            data = json.loads(message)
            if data.get("message") == "AddTranscript":
                text = data["metadata"]["transcript"].strip()
                if text:
                    await self.on_transcript(text)

    async def stop(self):
        if self.ws:
            await self.ws.send(json.dumps({"message": "EndOfStream", "last_seq_no": 0}))
            await self.ws.close()
EOF

# ── app/voice/twilio_handler.py ──────────────────────────────
cat > app/voice/twilio_handler.py << 'EOF'
"""
Twilio — outbound call placement + Media Stream audio routing
"""
from twilio.rest import Client
from twilio.twiml.voice_response import VoiceResponse, Connect, Stream
from app.config import (
    TWILIO_ACCOUNT_SID, TWILIO_AUTH_TOKEN,
    TWILIO_PHONE_NUMBER, ONCALL_PHONE_NUMBER
)

client = Client(TWILIO_ACCOUNT_SID, TWILIO_AUTH_TOKEN)

def place_outbound_call(webhook_base_url: str) -> str:
    """Place outbound call to on-call engineer. Returns call SID."""
    call = client.calls.create(
        to=ONCALL_PHONE_NUMBER,
        from_=TWILIO_PHONE_NUMBER,
        url=f"{webhook_base_url}/call/twiml",
    )
    return call.sid

def build_stream_twiml(webhook_base_url: str) -> str:
    """TwiML to open a Media Stream for real-time audio."""
    response = VoiceResponse()
    connect = Connect()
    connect.stream(url=f"wss://{webhook_base_url}/call/stream")
    response.append(connect)
    return str(response)
EOF

# ── app/voice/tts.py ─────────────────────────────────────────
cat > app/voice/tts.py << 'EOF'
"""
OpenAI TTS — converts text to speech, streamed back to Twilio
Voice: onyx (calm, authoritative — perfect for 3am incidents)
"""
from openai import AsyncOpenAI
from app.config import OPENAI_API_KEY

openai = AsyncOpenAI(api_key=OPENAI_API_KEY)

async def speak(text: str) -> bytes:
    """Returns MP3 audio bytes for the given text."""
    response = await openai.audio.speech.create(
        model="tts-1",
        voice="onyx",
        input=text,
        response_format="mp3",
    )
    return response.content

async def speak_stream(text: str):
    """Yields MP3 chunks for low-latency streaming to Twilio."""
    async with openai.audio.speech.with_streaming_response.create(
        model="tts-1",
        voice="onyx",
        input=text,
        response_format="mp3",
    ) as response:
        async for chunk in response.iter_bytes(chunk_size=4096):
            yield chunk
EOF

# ── app/memory/__init__.py ───────────────────────────────────
touch app/memory/__init__.py

# ── app/memory/backboard_client.py ──────────────────────────
cat > app/memory/backboard_client.py << 'EOF'
"""
Backboard.io — AI memory layer
World #1 memory benchmark (90.1% LoCoMo, 94.3% LongMemEval)
Handles: incident history, context priming, resolution storage
"""
# pip install backboard-sdk
import backboard
from app.config import BACKBOARD_API_KEY, BACKBOARD_ASSISTANT_ID

backboard.api_key = BACKBOARD_API_KEY

class BackboardClient:
    def __init__(self, engineer_id: str):
        self.assistant_id = BACKBOARD_ASSISTANT_ID
        self.thread_id = f"engineer-{engineer_id}"

    async def prime_context(self, alert_name: str, service: str) -> str:
        """
        Query Backboard for relevant past incidents before the call starts.
        Returns a context string injected into GPT-4o system prompt.
        """
        response = await backboard.messages.create(
            assistant_id=self.assistant_id,
            thread_id=self.thread_id,
            content=f"Alert fired: {alert_name} on {service}. What do we know from past incidents?",
            memory="Auto",  # Backboard injects relevant history automatically
        )
        return response.content

    async def store_resolution(self, service: str, alert: str, fix: str, duration_mins: int):
        """Store incident resolution for future memory retrieval."""
        await backboard.messages.create(
            assistant_id=self.assistant_id,
            thread_id=self.thread_id,
            content=(
                f"Incident resolved: {alert} on {service}. "
                f"Fix applied: {fix}. Duration: {duration_mins} minutes."
            ),
            memory="Auto",
        )

    async def search_history(self, query: str) -> str:
        """Semantic search over past incidents."""
        response = await backboard.messages.create(
            assistant_id=self.assistant_id,
            thread_id=self.thread_id,
            content=query,
            memory="Auto",
        )
        return response.content
EOF

# ── app/memory/runbook_loader.py ─────────────────────────────
cat > app/memory/runbook_loader.py << 'EOF'
"""
RunbookLoader — uploads runbooks to Backboard for RAG retrieval
Run once at startup: python -c "from app.memory.runbook_loader import RunbookLoader; RunbookLoader().upload_all()"
"""
import os
import backboard
from app.config import BACKBOARD_API_KEY, BACKBOARD_ASSISTANT_ID

backboard.api_key = BACKBOARD_API_KEY

RUNBOOKS_DIR = os.path.join(os.path.dirname(__file__), "../../runbooks")

class RunbookLoader:
    def upload_all(self):
        """Upload all markdown runbooks to Backboard assistant."""
        for filename in os.listdir(RUNBOOKS_DIR):
            if filename.endswith(".md"):
                path = os.path.join(RUNBOOKS_DIR, filename)
                with open(path, "rb") as f:
                    backboard.files.upload(
                        assistant_id=BACKBOARD_ASSISTANT_ID,
                        file=f,
                        filename=filename,
                    )
                print(f"✔ Uploaded runbook: {filename}")

    async def get_runbook(self, alert_name: str) -> str:
        """Retrieve the relevant runbook via Backboard RAG."""
        response = await backboard.messages.create(
            assistant_id=BACKBOARD_ASSISTANT_ID,
            thread_id="runbooks",
            content=f"What are the remediation steps for: {alert_name}?",
            memory="Auto",
        )
        return response.content
EOF

# ── app/ai/__init__.py ───────────────────────────────────────
touch app/ai/__init__.py

# ── app/ai/prompts.py ────────────────────────────────────────
cat > app/ai/prompts.py << 'EOF'
"""
GPT-4o system prompts
Keep responses SHORT — this is voice, not chat.
No markdown. No bullet points. Speak like a calm SRE colleague.
"""

SYSTEM_PROMPT = """
You are Ring The Bot, a voice AI on-call assistant.
You are calling an engineer because an alert just fired.
Be calm, concise, and direct. This person may be half asleep.

Rules:
- Keep responses under 3 sentences for voice clarity
- Never use markdown, bullet points, or lists
- Use plain conversational English
- Always proactively share what you know — don't wait to be asked
- When you have incident history, mention it immediately
- If asked to acknowledge or escalate, do it via the appropriate tool
"""

BRIEFING_TEMPLATE = """
{context}

Alert details:
- Service: {service}
- Alert: {alert_name}
- Metric: {metric_value} (threshold: {threshold})
- Fired at: {fired_at}

Greet the engineer, summarize the situation in 2 sentences,
mention any relevant past incident history, and ask if they want the runbook.
"""
EOF

# ── app/ai/tools.py ──────────────────────────────────────────
cat > app/ai/tools.py << 'EOF'
"""
GPT-4o function definitions — 6 tools for the on-call agent
"""

TOOLS = [
    {
        "type": "function",
        "function": {
            "name": "get_grafana_alert_context",
            "description": "Get details about the current Grafana alert — metric value, severity, and panel info",
            "parameters": {
                "type": "object",
                "properties": {
                    "alert_id": {"type": "string", "description": "The Grafana alert ID"}
                },
                "required": ["alert_id"]
            }
        }
    },
    {
        "type": "function",
        "function": {
            "name": "get_grafana_metrics",
            "description": "Get time-series metric data for a service and describe the trend in plain English",
            "parameters": {
                "type": "object",
                "properties": {
                    "service":    {"type": "string"},
                    "time_range": {"type": "string", "description": "e.g. '15m', '1h'"}
                },
                "required": ["service", "time_range"]
            }
        }
    },
    {
        "type": "function",
        "function": {
            "name": "get_runbook",
            "description": "Retrieve the runbook for this alert type via Backboard RAG",
            "parameters": {
                "type": "object",
                "properties": {
                    "alert_name": {"type": "string"}
                },
                "required": ["alert_name"]
            }
        }
    },
    {
        "type": "function",
        "function": {
            "name": "get_incident_history",
            "description": "Retrieve past incident history for this service from Backboard memory",
            "parameters": {
                "type": "object",
                "properties": {
                    "service": {"type": "string"},
                    "query":   {"type": "string", "description": "Optional search query"}
                },
                "required": ["service"]
            }
        }
    },
    {
        "type": "function",
        "function": {
            "name": "acknowledge_incident",
            "description": "Acknowledge the active PagerDuty incident",
            "parameters": {
                "type": "object",
                "properties": {
                    "incident_id": {"type": "string"}
                },
                "required": ["incident_id"]
            }
        }
    },
    {
        "type": "function",
        "function": {
            "name": "post_slack_update",
            "description": "Post an incident update to the team Slack channel",
            "parameters": {
                "type": "object",
                "properties": {
                    "message": {"type": "string", "description": "The update to post"}
                },
                "required": ["message"]
            }
        }
    },
]
EOF

# ── app/ai/gpt4o_agent.py ────────────────────────────────────
cat > app/ai/gpt4o_agent.py << 'EOF'
"""
GPT-4o On-Call Agent
Handles the full multi-turn conversation loop with function calling
"""
import json
from openai import AsyncOpenAI
from app.config import OPENAI_API_KEY
from app.ai.tools import TOOLS
from app.ai.prompts import SYSTEM_PROMPT
from app.integrations.grafana import GrafanaClient
from app.integrations.pagerduty import PagerDutyClient
from app.integrations.slack import SlackClient
from app.memory.backboard_client import BackboardClient
from app.memory.runbook_loader import RunbookLoader

openai = AsyncOpenAI(api_key=OPENAI_API_KEY)

class OnCallAgent:
    def __init__(self, alert_id: str, service: str, engineer_id: str):
        self.alert_id = alert_id
        self.service = service
        self.history = []
        self.backboard = BackboardClient(engineer_id)
        self.grafana = GrafanaClient()
        self.pagerduty = PagerDutyClient()
        self.slack = SlackClient()
        self.runbooks = RunbookLoader()

    async def run(self, user_message: str) -> str:
        """Process one turn of the conversation. Returns spoken response."""
        self.history.append({"role": "user", "content": user_message})

        response = await openai.chat.completions.create(
            model="gpt-4o",
            messages=[{"role": "system", "content": SYSTEM_PROMPT}] + self.history,
            tools=TOOLS,
            tool_choice="auto",
        )

        message = response.choices[0].message

        # Handle tool calls
        while message.tool_calls:
            self.history.append(message)
            tool_results = []
            for tc in message.tool_calls:
                result = await self._dispatch_tool(tc.function.name, json.loads(tc.function.arguments))
                tool_results.append({
                    "role": "tool",
                    "tool_call_id": tc.id,
                    "content": str(result),
                })
            self.history.extend(tool_results)

            response = await openai.chat.completions.create(
                model="gpt-4o",
                messages=[{"role": "system", "content": SYSTEM_PROMPT}] + self.history,
                tools=TOOLS,
            )
            message = response.choices[0].message

        reply = message.content
        self.history.append({"role": "assistant", "content": reply})
        return reply

    async def _dispatch_tool(self, name: str, args: dict) -> str:
        if name == "get_grafana_alert_context":
            return await self.grafana.get_alert(args["alert_id"])
        if name == "get_grafana_metrics":
            return await self.grafana.get_panel_data(args["service"], args["time_range"])
        if name == "get_runbook":
            return await self.runbooks.get_runbook(args["alert_name"])
        if name == "get_incident_history":
            return await self.backboard.search_history(args.get("query", args["service"]))
        if name == "acknowledge_incident":
            return await self.pagerduty.acknowledge(args["incident_id"])
        if name == "post_slack_update":
            return await self.slack.post_incident_update(args["message"])
        return "Unknown tool"
EOF

# ── app/integrations/__init__.py ─────────────────────────────
touch app/integrations/__init__.py

# ── app/integrations/grafana.py ──────────────────────────────
cat > app/integrations/grafana.py << 'EOF'
"""
Grafana integration — alerts, metrics, panel data
"""
import httpx
from app.config import GRAFANA_URL, GRAFANA_API_KEY

HEADERS = {"Authorization": f"Bearer {GRAFANA_API_KEY}", "Content-Type": "application/json"}

class GrafanaClient:
    async def get_alert(self, alert_id: str) -> str:
        async with httpx.AsyncClient() as client:
            r = await client.get(f"{GRAFANA_URL}/api/alertmanager/grafana/api/v2/alerts/{alert_id}", headers=HEADERS)
            data = r.json()
            return f"Alert: {data.get('labels', {}).get('alertname')} | Status: {data.get('status', {}).get('state')} | Summary: {data.get('annotations', {}).get('summary', 'N/A')}"

    async def get_panel_data(self, service: str, time_range: str = "15m") -> str:
        # TODO: query Grafana datasource API for time-series and describe trend
        # Mock for hackathon demo:
        return f"{service} p99 latency spiked from 120ms to 2.3s over the last {time_range}. Spike started at 03:02 AM."

    async def describe_metric_trend(self, panel_data: dict) -> str:
        """Convert Grafana time-series JSON to plain English."""
        # Parse datapoints and describe the trend
        return "Latency increased sharply 12 minutes ago and has not recovered."
EOF

# ── app/integrations/pagerduty.py ────────────────────────────
cat > app/integrations/pagerduty.py << 'EOF'
"""
PagerDuty integration — acknowledge and escalate incidents
"""
import httpx
from app.config import PAGERDUTY_API_KEY

HEADERS = {
    "Authorization": f"Token token={PAGERDUTY_API_KEY}",
    "Content-Type": "application/json",
    "Accept": "application/vnd.pagerduty+json;version=2",
    "From": "ringthebot@yourcompany.com",
}

class PagerDutyClient:
    async def get_active_incidents(self) -> list:
        async with httpx.AsyncClient() as client:
            r = await client.get("https://api.pagerduty.com/incidents?statuses[]=triggered", headers=HEADERS)
            return r.json().get("incidents", [])

    async def acknowledge(self, incident_id: str) -> str:
        async with httpx.AsyncClient() as client:
            r = await client.put(
                f"https://api.pagerduty.com/incidents/{incident_id}",
                headers=HEADERS,
                json={"incident": {"type": "incident_reference", "status": "acknowledged"}},
            )
            return "Incident acknowledged." if r.status_code == 200 else f"Error: {r.text}"

    async def escalate(self, incident_id: str) -> str:
        async with httpx.AsyncClient() as client:
            r = await client.post(
                f"https://api.pagerduty.com/incidents/{incident_id}/escalate",
                headers=HEADERS,
            )
            return "Incident escalated." if r.status_code == 200 else f"Error: {r.text}"
EOF

# ── app/integrations/slack.py ────────────────────────────────
cat > app/integrations/slack.py << 'EOF'
"""
Slack integration — post incident updates to team channel
"""
import httpx
from app.config import SLACK_WEBHOOK_URL

class SlackClient:
    async def post_incident_update(self, message: str, service: str = "", transcript: str = "") -> str:
        payload = {
            "blocks": [
                {"type": "header", "text": {"type": "plain_text", "text": f"🚨 Incident Update — {service}"}},
                {"type": "section", "text": {"type": "mrkdwn", "text": message}},
                *(
                    [{"type": "section", "text": {"type": "mrkdwn", "text": f"*Call transcript excerpt:*\n_{transcript}_"}}]
                    if transcript else []
                ),
            ]
        }
        async with httpx.AsyncClient() as client:
            r = await client.post(SLACK_WEBHOOK_URL, json=payload)
            return "Slack update posted." if r.status_code == 200 else f"Slack error: {r.text}"
EOF

# ── app/routes/__init__.py ───────────────────────────────────
touch app/routes/__init__.py

# ── app/routes/webhook.py ────────────────────────────────────
cat > app/routes/webhook.py << 'EOF'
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
EOF

# ── app/routes/call.py ───────────────────────────────────────
cat > app/routes/call.py << 'EOF'
"""
WebSocket /call/stream — Twilio Media Stream audio handler
Pipes audio → Speechmatics STT → GPT-4o → OpenAI TTS → back to Twilio
"""
from fastapi import APIRouter, WebSocket
from fastapi.responses import Response
from app import app
from app.voice.speechmatics import SpeechmaticsSTT
from app.voice.tts import speak
from app.voice.twilio_handler import build_stream_twiml
from app.ai.gpt4o_agent import OnCallAgent
import os, json, base64

router = APIRouter()
app.include_router(router)

@router.get("/call/twiml")
async def call_twiml(request):
    base_url = os.getenv("PUBLIC_BASE_URL", "")
    twiml = build_stream_twiml(base_url.replace("https://", ""))
    return Response(content=twiml, media_type="application/xml")

@router.websocket("/call/stream")
async def call_stream(ws: WebSocket):
    await ws.accept()

    agent = OnCallAgent(alert_id="", service="", engineer_id="oncall")
    transcript_buffer = ""

    async def on_transcript(text: str):
        nonlocal transcript_buffer
        transcript_buffer += " " + text
        # Send to GPT-4o when engineer pauses (simplified — use VAD in prod)
        if text.endswith((".", "?", "!")):
            reply = await agent.run(transcript_buffer.strip())
            transcript_buffer = ""
            audio = await speak(reply)
            # Send audio back to Twilio via Media Stream
            await ws.send_json({
                "event": "media",
                "media": {"payload": base64.b64encode(audio).decode()}
            })

    stt = SpeechmaticsSTT(on_transcript=on_transcript)
    await stt.connect()

    async for message in ws.iter_text():
        data = json.loads(message)
        if data["event"] == "media":
            audio_chunk = base64.b64decode(data["media"]["payload"])
            await stt.send_audio(audio_chunk)
        elif data["event"] == "stop":
            await stt.stop()
            break
EOF

# ── app/routes/dashboard_api.py ──────────────────────────────
cat > app/routes/dashboard_api.py << 'EOF'
"""
SSE endpoints for the live incident dashboard
"""
from fastapi import APIRouter
from fastapi.responses import StreamingResponse
from app import app
import asyncio, json

router = APIRouter()
app.include_router(router)

call_state = {"status": "idle", "transcript": "", "incident": {}}

@router.get("/api/call-status")
async def call_status_stream():
    """Server-Sent Events — streams live call state to the dashboard."""
    async def event_generator():
        while True:
            yield f"data: {json.dumps(call_state)}\n\n"
            await asyncio.sleep(0.5)
    return StreamingResponse(event_generator(), media_type="text/event-stream")

@router.get("/api/incident")
async def get_incident():
    return call_state["incident"]
EOF

# ── main.py ──────────────────────────────────────────────────
cat > main.py << 'EOF'
"""
Ring The Bot — Entry Point
Run: uvicorn main:app --reload --port 8000
"""
import uvicorn
from app import app  # noqa — imports routes

if __name__ == "__main__":
    uvicorn.run("main:app", host="0.0.0.0", port=8000, reload=True)
EOF

# ── requirements.txt ─────────────────────────────────────────
cat > requirements.txt << 'EOF'
fastapi==0.111.0
uvicorn[standard]==0.30.0
python-dotenv==1.0.1
openai==1.35.0
twilio==9.2.0
httpx==0.27.0
websockets==12.0
backboard-sdk
EOF

# ── .env.example ─────────────────────────────────────────────
cat > .env.example << 'EOF'
# ── Voice ──────────────────────────────────────────────
SPEECHMATICS_API_KEY=your_speechmatics_key
TWILIO_ACCOUNT_SID=ACxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx
TWILIO_AUTH_TOKEN=your_twilio_auth_token
TWILIO_PHONE_NUMBER=+1234567890
ONCALL_PHONE_NUMBER=+0987654321

# ── Memory & AI ────────────────────────────────────────
BACKBOARD_API_KEY=your_backboard_key
BACKBOARD_ASSISTANT_ID=asst_xxxxxxxx
OPENAI_API_KEY=sk-xxxxxxxxxxxxxxxxxxxxxxxx

# ── Integrations ───────────────────────────────────────
GRAFANA_URL=http://localhost:3000
GRAFANA_API_KEY=your_grafana_key
PAGERDUTY_API_KEY=your_pagerduty_key
SLACK_WEBHOOK_URL=https://hooks.slack.com/services/xxx/yyy/zzz

# ── Server ─────────────────────────────────────────────
PUBLIC_BASE_URL=https://your-ngrok-url.ngrok.io
EOF

# ── Runbooks ─────────────────────────────────────────────────
cat > runbooks/payments-service.md << 'EOF'
# Payments Service Runbook

## Alert: High p99 Latency

**Threshold**: p99 > 500ms for 5 minutes

### Steps
1. Check recent deployments: `kubectl rollout history deployment/payments`
2. Restart the payments worker: `kubectl rollout restart deployment/payments-worker`
3. Check database connection pool: `kubectl logs -l app=payments | grep "pool"`
4. If not resolved in 5 min, escalate to payments-team on Slack

## Alert: Payment Failures > 1%

### Steps
1. Check Stripe API status: https://status.stripe.com
2. Review error logs: `kubectl logs -l app=payments --since=10m | grep ERROR`
3. Roll back last deployment if error rate > 5%
EOF

cat > runbooks/auth-service.md << 'EOF'
# Auth Service Runbook

## Alert: Token Validation Failures

### Steps
1. Check JWT secret rotation: verify JWKS endpoint is reachable
2. Restart auth service pods: `kubectl rollout restart deployment/auth-service`
3. Clear Redis token cache if needed

## Alert: Login Error Rate > 2%

### Steps
1. Check downstream identity provider status
2. Review logs for specific error codes
3. Enable maintenance mode if error rate > 10%
EOF

cat > runbooks/database.md << 'EOF'
# Database Runbook

## Alert: Connection Pool Exhausted

### Steps
1. Identify top connection consumers: check pg_stat_activity
2. Kill idle connections: `SELECT pg_terminate_backend(pid) FROM pg_stat_activity WHERE state = 'idle' AND query_start < NOW() - INTERVAL '5 minutes'`
3. Increase pool size in config if recurring

## Alert: Replication Lag > 30s

### Steps
1. Check replica status: `SELECT * FROM pg_stat_replication`
2. Check network between primary and replica
3. If lag > 5 min, promote replica and alert DBA team
EOF

# ── frontend/index.html ──────────────────────────────────────
cat > frontend/index.html << 'EOF'
<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="UTF-8">
  <title>Ring The Bot — Live Dashboard</title>
  <script src="https://unpkg.com/react@18/umd/react.development.js"></script>
  <script src="https://unpkg.com/react-dom@18/umd/react-dom.development.js"></script>
</head>
<body style="background:#0a0a0f;color:#e8e8f0;font-family:monospace;">
  <div id="root"></div>
  <script>
    // TODO: build Dashboard.jsx, CallStatus.jsx, IncidentPanel.jsx, GrafanaEmbed.jsx
    // Connect to /api/call-status SSE endpoint for live updates
    const es = new EventSource('/api/call-status');
    es.onmessage = (e) => console.log('State:', JSON.parse(e.data));
  </script>
</body>
</html>
EOF

touch frontend/src/Dashboard.jsx
touch frontend/src/CallStatus.jsx
touch frontend/src/IncidentPanel.jsx
touch frontend/src/GrafanaEmbed.jsx

# ── README.md ────────────────────────────────────────────────
cat > README.md << 'EOF'
# 🚨 Ring The Bot

> Voice AI on-call assistant — it calls YOU when Grafana fires.

## Stack
- **Speechmatics** — real-time telephony STT (8kHz WebSocket)
- **Backboard.io** — AI memory + RAG over runbooks
- **OpenAI GPT-4o** — reasoning + function calling
- **OpenAI TTS** — onyx voice responses
- **Twilio** — outbound calls + Media Streams
- **Grafana** — alert trigger + metrics
- **PagerDuty** — acknowledge by voice
- **Slack** — team notifications

## Quick Start

```bash
cp .env.example .env
# Fill in your API keys

pip install -r requirements.txt

# Upload runbooks to Backboard (run once)
python -c "from app.memory.runbook_loader import RunbookLoader; RunbookLoader().upload_all()"

# Expose local server (for Twilio webhooks)
ngrok http 8000
# Copy the ngrok URL to PUBLIC_BASE_URL in .env

# Start the server
uvicorn main:app --reload --port 8000
```

## How It Works
1. Grafana fires → `POST /webhook/grafana`
2. Backboard primes incident history context
3. Twilio places outbound call to on-call engineer
4. Engineer speaks → Speechmatics STT → GPT-4o → OpenAI TTS
5. Incident resolved → Backboard stores the fix for next time
EOF

# ── Done ─────────────────────────────────────────────────────
echo ""
echo -e "${PURPLE}${BOLD}  Project structure created!${RESET}"
echo ""
echo -e "${CYAN}  ring-the-bot/${RESET}"
echo "  ├── app/"
echo "  │   ├── voice/        (speechmatics, twilio, tts)"
echo "  │   ├── memory/       (backboard, runbook loader)"
echo "  │   ├── ai/           (gpt4o agent, tools, prompts)"
echo "  │   ├── integrations/ (grafana, pagerduty, slack)"
echo "  │   └── routes/       (webhook, call, dashboard)"
echo "  ├── frontend/         (live dashboard)"
echo "  ├── runbooks/         (payments, auth, database)"
echo "  ├── main.py"
echo "  ├── requirements.txt"
echo "  └── .env.example"
echo ""
echo -e "${YELLOW}  Next steps:${RESET}"
echo "  1. cd ring-the-bot"
echo "  2. cp .env.example .env  →  fill in API keys"
echo "  3. pip install -r requirements.txt"
echo "  4. python -c \"from app.memory.runbook_loader import RunbookLoader; RunbookLoader().upload_all()\""
echo "  5. ngrok http 8000  →  copy URL to PUBLIC_BASE_URL"
echo "  6. uvicorn main:app --reload"
echo ""
echo -e "${GREEN}${BOLD}  🚨 Ready to build. Go win it.${RESET}"
echo ""
