import os
from dotenv import load_dotenv

load_dotenv()

# Voice
SPEECHMATICS_API_KEY   = os.getenv("SPEECHMATICS_API_KEY")
TWILIO_ACCOUNT_SID     = os.getenv("TWILIO_ACCOUNT_SID")
TWILIO_AUTH_TOKEN      = os.getenv("TWILIO_AUTH_TOKEN")
TWILIO_PHONE_NUMBER    = os.getenv("TWILIO_PHONE_NUMBER")
ONCALL_PHONE_NUMBER    = os.getenv("ONCALL_PHONE_NUMBER")

# Memory & AI
BACKBOARD_API_KEY      = os.getenv("BACKBOARD_API_KEY")
BACKBOARD_ASSISTANT_ID = os.getenv("BACKBOARD_ASSISTANT_ID")
OPENAI_API_KEY         = os.getenv("OPENAI_API_KEY")

# Integrations
GRAFANA_URL            = os.getenv("GRAFANA_URL", "http://localhost:3000")
GRAFANA_API_KEY        = os.getenv("GRAFANA_API_KEY")
PAGERDUTY_API_KEY      = os.getenv("PAGERDUTY_API_KEY")
SLACK_WEBHOOK_URL      = os.getenv("SLACK_WEBHOOK_URL")
