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
