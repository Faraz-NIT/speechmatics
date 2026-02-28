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
