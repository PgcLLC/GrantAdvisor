# Asynchronous workers — planned foundation boundary

Phase 0 contains no live ingestion, OCR, model, billing or email worker. The production worker will consume transactional outbox events and durable jobs described in the PRD. Recheck tenant, resource and consultant scope at execution, use idempotency keys, validate input versions and schemas, bound retries and cost, and send terminal failures to a DLQ. Do not attach live provider credentials until region, access, licensing and provider retention have been approved.
