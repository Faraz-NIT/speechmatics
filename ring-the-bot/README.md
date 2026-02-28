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
