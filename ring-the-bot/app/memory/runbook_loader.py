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
