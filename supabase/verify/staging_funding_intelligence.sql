-- Read-only staging verification after applying 20261229000200_government_funding_intelligence.sql.
SELECT jsonb_pretty(public.gl_funding_intelligence_status()) AS government_intelligence;
SELECT jobname,schedule,active FROM cron.job
WHERE jobname IN ('grantlattice-staging-philanthropy-alerts','grantlattice-staging-multilocation-alerts');
SELECT j.jobname,r.status,r.start_time,r.end_time
FROM cron.job_run_details r JOIN cron.job j ON j.jobid=r.jobid
WHERE j.jobname IN ('grantlattice-staging-philanthropy-alerts','grantlattice-staging-multilocation-alerts')
ORDER BY r.start_time DESC LIMIT 10;
