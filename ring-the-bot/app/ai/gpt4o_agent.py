"""
GPT-4o On-Call Agent
Handles the full multi-turn conversation loop with function calling
"""
import json
from openai import AsyncOpenAI
from app.config import OPENAI_API_KEY
from app.ai.tools import TOOLS
from app.ai.prompts import SYSTEM_PROMPT
from app.integrations.grafana import GrafanaClient
from app.integrations.pagerduty import PagerDutyClient
from app.integrations.slack import SlackClient
from app.memory.backboard_client import BackboardClient
from app.memory.runbook_loader import RunbookLoader

openai = AsyncOpenAI(api_key=OPENAI_API_KEY)

class OnCallAgent:
    def __init__(self, alert_id: str, service: str, engineer_id: str):
        self.alert_id = alert_id
        self.service = service
        self.history = []
        self.backboard = BackboardClient(engineer_id)
        self.grafana = GrafanaClient()
        self.pagerduty = PagerDutyClient()
        self.slack = SlackClient()
        self.runbooks = RunbookLoader()

    async def run(self, user_message: str) -> str:
        """Process one turn of the conversation. Returns spoken response."""
        self.history.append({"role": "user", "content": user_message})

        response = await openai.chat.completions.create(
            model="gpt-4o",
            messages=[{"role": "system", "content": SYSTEM_PROMPT}] + self.history,
            tools=TOOLS,
            tool_choice="auto",
        )

        message = response.choices[0].message

        # Handle tool calls
        while message.tool_calls:
            self.history.append(message)
            tool_results = []
            for tc in message.tool_calls:
                result = await self._dispatch_tool(tc.function.name, json.loads(tc.function.arguments))
                tool_results.append({
                    "role": "tool",
                    "tool_call_id": tc.id,
                    "content": str(result),
                })
            self.history.extend(tool_results)

            response = await openai.chat.completions.create(
                model="gpt-4o",
                messages=[{"role": "system", "content": SYSTEM_PROMPT}] + self.history,
                tools=TOOLS,
            )
            message = response.choices[0].message

        reply = message.content
        self.history.append({"role": "assistant", "content": reply})
        return reply

    async def _dispatch_tool(self, name: str, args: dict) -> str:
        if name == "get_grafana_alert_context":
            return await self.grafana.get_alert(args["alert_id"])
        if name == "get_grafana_metrics":
            return await self.grafana.get_panel_data(args["service"], args["time_range"])
        if name == "get_runbook":
            return await self.runbooks.get_runbook(args["alert_name"])
        if name == "get_incident_history":
            return await self.backboard.search_history(args.get("query", args["service"]))
        if name == "acknowledge_incident":
            return await self.pagerduty.acknowledge(args["incident_id"])
        if name == "post_slack_update":
            return await self.slack.post_incident_update(args["message"])
        return "Unknown tool"
