"""
Ring The Bot — Entry Point
Run: uvicorn main:app --reload --port 8000
"""
import uvicorn
from app import app  # noqa — imports routes

if __name__ == "__main__":
    uvicorn.run("main:app", host="0.0.0.0", port=8000, reload=True)
