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
