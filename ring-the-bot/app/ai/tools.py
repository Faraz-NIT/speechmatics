"""
GPT-4o function definitions — 6 tools for the on-call agent
"""

TOOLS = [
    {
        "type": "function",
        "function": {
            "name": "get_grafana_alert_context",
            "description": "Get details about the current Grafana alert — metric value, severity, and panel info",
            "parameters": {
                "type": "object",
                "properties": {
                    "alert_id": {"type": "string", "description": "The Grafana alert ID"}
                },
                "required": ["alert_id"]
            }
        }
    },
    {
        "type": "function",
        "function": {
            "name": "get_grafana_metrics",
            "description": "Get time-series metric data for a service and describe the trend in plain English",
            "parameters": {
                "type": "object",
                "properties": {
                    "service":    {"type": "string"},
                    "time_range": {"type": "string", "description": "e.g. '15m', '1h'"}
                },
                "required": ["service", "time_range"]
            }
        }
    },
    {
        "type": "function",
        "function": {
            "name": "get_runbook",
            "description": "Retrieve the runbook for this alert type via Backboard RAG",
            "parameters": {
                "type": "object",
                "properties": {
                    "alert_name": {"type": "string"}
                },
                "required": ["alert_name"]
            }
        }
    },
    {
        "type": "function",
        "function": {
            "name": "get_incident_history",
            "description": "Retrieve past incident history for this service from Backboard memory",
            "parameters": {
                "type": "object",
                "properties": {
                    "service": {"type": "string"},
                    "query":   {"type": "string", "description": "Optional search query"}
                },
                "required": ["service"]
            }
        }
    },
    {
        "type": "function",
        "function": {
            "name": "acknowledge_incident",
            "description": "Acknowledge the active PagerDuty incident",
            "parameters": {
                "type": "object",
                "properties": {
                    "incident_id": {"type": "string"}
                },
                "required": ["incident_id"]
            }
        }
    },
    {
        "type": "function",
        "function": {
            "name": "post_slack_update",
            "description": "Post an incident update to the team Slack channel",
            "parameters": {
                "type": "object",
                "properties": {
                    "message": {"type": "string", "description": "The update to post"}
                },
                "required": ["message"]
            }
        }
    },
]
