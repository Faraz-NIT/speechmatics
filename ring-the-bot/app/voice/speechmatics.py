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
