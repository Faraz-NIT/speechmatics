# Database Runbook

## Alert: Connection Pool Exhausted

### Steps
1. Identify top connection consumers: check pg_stat_activity
2. Kill idle connections: `SELECT pg_terminate_backend(pid) FROM pg_stat_activity WHERE state = 'idle' AND query_start < NOW() - INTERVAL '5 minutes'`
3. Increase pool size in config if recurring

## Alert: Replication Lag > 30s

### Steps
1. Check replica status: `SELECT * FROM pg_stat_replication`
2. Check network between primary and replica
3. If lag > 5 min, promote replica and alert DBA team
