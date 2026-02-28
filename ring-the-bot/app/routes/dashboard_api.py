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
