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
