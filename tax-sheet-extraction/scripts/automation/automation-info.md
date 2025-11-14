# Automation and Scheduled Tasks

## Current Status

**No Scheduled Tasks Found in Backend Code**

All processing is triggered via:
- API endpoints (user-initiated)
- Background jobs (FastAPI BackgroundTasks)

---

## Background Jobs

### Job Management

**System**: In-memory job store

**File**: `backend/app/utils/job_manager.py` (assumed)

**Functions**:
- `create_job()` - Create new job
- `update_job_status()` - Update job status
- `get_job()` - Get job by ID

**Job States**:
- `processing` - Job is running
- `complete` - Job completed successfully
- `error` - Job failed

---

### Batch Extraction Job

**Endpoint**: `POST /jobs/start_extraction`

**File**: `backend/app/routes/job_routes.py:212`

**Purpose**: Run multiple extraction types in sequence

**Flow**:
1. Create job
2. Start background task
3. Process AT (if requested)
4. Process WI (if requested)
5. Process TRT (if requested)
6. Process ROA (if requested)
7. Process TI (if requested)
8. Update job status

**Job Status Endpoint**: `GET /jobs/status/{job_id}`

---

## Potential Automation Points

### 1. Scheduled File Checks

**Purpose**: Periodically check for new files in Logiqs

**Implementation**: Would require:
- Cron job or scheduled task
- Logiqs API polling
- Notification system

**Status**: **Not Implemented**

---

### 2. Automatic Sheet Updates

**Purpose**: Automatically update sheets when new data arrives

**Implementation**: Would require:
- Webhook from Logiqs
- Event-driven processing
- Queue system

**Status**: **Not Implemented**

---

### 3. Scheduled TI Generation

**Purpose**: Automatically generate TI sheets for cases

**Implementation**: Would require:
- Scheduled job
- Case selection logic
- Batch processing

**Status**: **Not Implemented**

---

### 4. Logiqs Sync Automation

**Purpose**: Automatically sync TI sheets to Logiqs

**Implementation**: Would require:
- Scheduled job
- Sheet monitoring
- Change detection

**Status**: **Not Implemented**

---

## Future Automation Opportunities

### 1. File Processing Queue

**Benefits**:
- Handle large batches
- Retry failed operations
- Priority queuing

**Implementation**: 
- Use Celery or similar
- Redis for queue
- Worker processes

---

### 2. Webhook Integration

**Benefits**:
- Real-time processing
- Event-driven updates
- Reduced polling

**Implementation**:
- Logiqs webhooks (if available)
- FastAPI webhook endpoint
- Event processing

---

### 3. Scheduled Reports

**Benefits**:
- Automated reporting
- Regular updates
- Email delivery

**Implementation**:
- Scheduled tasks
- PDF generation
- Email service

---

## Monitoring

### Job Status Monitoring

**Current**: Poll `/jobs/status/{job_id}` endpoint

**Future**: Could add:
- WebSocket updates
- Email notifications
- Dashboard

---

## Error Recovery

### Retry Logic

**Current**: Retry in `run_resiliently()` function

**Features**:
- Exponential backoff
- Maximum retry attempts
- Error logging

**Future**: Could add:
- Dead letter queue
- Manual retry endpoint
- Alert system

---

## Related Files

- `backend/app/routes/job_routes.py` - Job endpoints
- `backend/app/utils/job_manager.py` - Job management (assumed)
- `backend/app/utils/parser_utils.py` - Resilient operations

---

## Recommendations

1. **Add Scheduled Tasks**: For periodic file checks
2. **Add Webhook Support**: For real-time updates
3. **Add Queue System**: For batch processing
4. **Add Monitoring**: For job status and errors
5. **Add Notifications**: For job completion/failure

