"""
Grafana integration — alerts, metrics, panel data
"""
import httpx
from app.config import GRAFANA_URL, GRAFANA_API_KEY

HEADERS = {"Authorization": f"Bearer {GRAFANA_API_KEY}", "Content-Type": "application/json"}

class GrafanaClient:
    async def get_alert(self, alert_id: str) -> str:
        async with httpx.AsyncClient() as client:
            r = await client.get(f"{GRAFANA_URL}/api/alertmanager/grafana/api/v2/alerts/{alert_id}", headers=HEADERS)
            data = r.json()
            return f"Alert: {data.get('labels', {}).get('alertname')} | Status: {data.get('status', {}).get('state')} | Summary: {data.get('annotations', {}).get('summary', 'N/A')}"

    async def get_panel_data(self, service: str, time_range: str = "15m") -> str:
        # TODO: query Grafana datasource API for time-series and describe trend
        # Mock for hackathon demo:
        return f"{service} p99 latency spiked from 120ms to 2.3s over the last {time_range}. Spike started at 03:02 AM."

    async def describe_metric_trend(self, panel_data: dict) -> str:
        """Convert Grafana time-series JSON to plain English."""
        # Parse datapoints and describe the trend
        return "Latency increased sharply 12 minutes ago and has not recovered."
