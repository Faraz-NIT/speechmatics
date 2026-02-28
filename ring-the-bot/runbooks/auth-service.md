# Auth Service Runbook

## Alert: Token Validation Failures

### Steps
1. Check JWT secret rotation: verify JWKS endpoint is reachable
2. Restart auth service pods: `kubectl rollout restart deployment/auth-service`
3. Clear Redis token cache if needed

## Alert: Login Error Rate > 2%

### Steps
1. Check downstream identity provider status
2. Review logs for specific error codes
3. Enable maintenance mode if error rate > 10%
