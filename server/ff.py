import logging
from typing import Optional

#!/usr/bin/env python3
"""
Server module for Speechmatics application.
"""



# Configure logging
logging.basicConfig(
    level=logging.INFO,
    format='%(asctime)s - %(name)s - %(levelname)s - %(message)s'
)
logger = logging.getLogger(__name__)


def main() -> None:
    """Main entry point."""
    logger.info("Starting Speechmatics server...")


if __name__ == "__main__":
    main()