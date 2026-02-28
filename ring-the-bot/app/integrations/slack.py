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
