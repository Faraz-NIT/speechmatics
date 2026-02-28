# Payments Service Runbook

## Alert: High p99 Latency

**Threshold**: p99 > 500ms for 5 minutes

### Steps
1. Check recent deployments: `kubectl rollout history deployment/payments`
2. Restart the payments worker: `kubectl rollout restart deployment/payments-worker`
3. Check database connection pool: `kubectl logs -l app=payments | grep "pool"`
4. If not resolved in 5 min, escalate to payments-team on Slack

## Alert: Payment Failures > 1%

### Steps
1. Check Stripe API status: https://status.stripe.com
2. Review error logs: `kubectl logs -l app=payments --since=10m | grep ERROR`
3. Roll back last deployment if error rate > 5%
