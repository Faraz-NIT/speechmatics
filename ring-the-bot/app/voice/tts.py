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
