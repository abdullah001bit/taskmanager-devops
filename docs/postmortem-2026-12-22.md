# Postmortem: prod database stopped

This was a planned drill on 2026-12-22 with demo data. All times are UTC and measured, not estimated.

**Summary:** the prod database was scaled to zero pods by hand. The API failed for 4 minutes and
18 seconds, until a sync from Git brought the database back. No data was lost.

## Timeline

| Time     | Event |
| -------- | ----- |
| 12:51:54 | `kubectl scale statefulset/taskmanager-db --replicas=0` in prod |
| 12:51:56 | First failed request, with status 500 |
| 12:52:17 | All backend pods are out of the load balancer, requests return 503 |
| 12:53:54 | `TaskManagerBackendDown` fires, 2 minutes after the start |
| 12:55:32 | `argocd app sync taskmanager-prod` applies the state from Git |
| 12:56:14 | First successful request |

## Cause

Someone with cluster access changed prod directly. dev would have repaired itself, because Argo CD
syncs it on its own. prod waits for a manual sync, which is what makes a rollback possible, so the
change stayed until someone acted.

## What worked

- The readiness probe failed and took the backend pods out of service. The liveness probe does not
  check the database, so the pods did not restart for no reason and recovered on their own.
- The alert fired. The backend logs showed `readiness check failed: OperationalError`, which
  pointed at the database.
- The data was on a persistent volume, so stopping the pod did not touch it.

## What did not

- The alert appears in Alertmanager, but no receiver is set up, so nobody would have been told.
- For the first 21 seconds the API answered 500 instead of a clear 503.

## Follow-up for a real environment

1. Send critical alerts to a channel that people watch.
2. Remove write access to prod for people, and let only Argo CD change it.
3. Run the database with a replica, or use a managed service.

## Backup and restore

After the outage, a second drill checked the backup scripts on the same database.

| Time     | Step | Tasks | Checksum of the task list |
| -------- | ---- | ----- | ------------------------- |
| 12:56:28 | Before, then `scripts/backup-db.sh prod prod.dump` | 7 | `0399396e84af` |
| 12:56:35 | All tasks deleted through the API | 0 | `37517e5f3dc6` |
| 12:56:38 | After `scripts/restore-db.sh prod prod.dump` | 7 | `0399396e84af` |

Backups are started by hand. A real environment needs a schedule and storage outside the cluster.
