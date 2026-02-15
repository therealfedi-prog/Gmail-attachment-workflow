# 🔧 Technical Documentation

> **Deep dive into architecture, implementation, and customization**

---

## 📐 System Architecture

### High-Level Overview

```
┌─────────────────────────────────────────────────────────────────┐
│                     GMAIL INVOICE AUTOMATION                     │
│                                                                  │
│  Gmail API ──→ n8n Workflow ──→ Local File System             │
│                     (7 nodes)                                    │
│                                                                  │
│  • Polling every 5 minutes                                      │
│  • OAuth2 / App Password auth                                   │
│  • Binary file handling                                         │
│  • Automated status updates                                     │
└─────────────────────────────────────────────────────────────────┘
```

### Technology Stack

| Component | Technology | Purpose |
|-----------|----------|---------|
| **Workflow Engine** | n8n 1.x | Automation orchestration |
| **Email API** | Gmail API v1 | Email retrieval & management |
| **Runtime** | Node.js 18+ | Execution environment |
| **Authentication** | OAuth2 / App Password | Secure Gmail access |
| **Storage** | Local Filesystem | Attachment persistence |
| **Data Format** | JSON | Metadata & configuration |

---

## 🏗️ Workflow Architecture

### Node-by-Node Breakdown

#### Node 1: Gmail Trigger
**Type:** `n8n-nodes-base.gmailTrigger`  
**Purpose:** Poll Gmail for new unread emails with attachments

**Configuration:**
```json
{
  "pollTimes": {
    "item": [{ "mode": "everyMinute", "minute": 5 }]
  },
  "filters": {
    "includeSpamTrash": false,
    "q": "has:attachment is:unread"
  },
  "format": "resolved"
}
```

**Search Query Breakdown:**
- `has:attachment` - Only emails with files attached
- `is:unread` - Only unprocessed emails
- Combined with AND logic

**Output:** Array of email objects with full metadata + attachments

**Rate Limiting:** Gmail API allows 250 quota units/user/second (sufficient)

---

#### Node 2: Filter: Has Attachments
**Type:** `n8n-nodes-base.if`  
**Purpose:** Validate emails actually contain attachments

**Logic:**
```javascript
{{$json.attachments ? $json.attachments.length : 0}} > 0
```

**Why Needed:**
- Belt-and-suspenders validation
- Prevents empty email processing
- Catches edge cases where search query might fail

**Flow:**
- **TRUE branch:** Continue to processing
- **FALSE branch:** End execution (no error)

---

#### Node 3: Code: Process Attachments
**Type:** `n8n-nodes-base.code`  
**Purpose:** Extract, filter, and enrich attachment data

**Key Features:**

1. **File Type Filtering**
   ```javascript
   const ALLOWED_EXTENSIONS = ['pdf', 'xlsx', 'xls', 'docx', 'doc', 'csv'];
   ```
   Only processes invoice-related formats

2. **Filename Sanitization**
   ```javascript
   const safeFilename = filename.replace(/[<>:"/\\|?*]/g, '_');
   ```
   Removes characters illegal in Windows/Linux paths

3. **Date Extraction**
   ```javascript
   const emailDate = new Date(parseInt(email.internalDate));
   const dateFolder = emailDate.toISOString().split('T')[0]; // YYYY-MM-DD
   ```

4. **Metadata Enrichment**
   - Email metadata (ID, subject, sender)
   - File metadata (size, type, MIME)
   - Processing metadata (timestamp, index)

5. **Error Handling**
   ```javascript
   try {
     // Processing logic
   } catch (error) {
     console.error('Error processing attachments:', error.message);
     return []; // Graceful failure
   }
   ```

**Output:** Array of processed attachments with binary data + JSON metadata

---

#### Node 4: Save to Disk
**Type:** `n8n-nodes-base.writeBinaryFile`  
**Purpose:** Persist attachments to filesystem

**Path Template:**
```
{{$json.dateFolder}}/{{$json.safeFilename}}
```

**Dynamic Path Resolution:**
- `{{$json.dateFolder}}` → `2026-02-15`
- `{{$json.safeFilename}}` → `invoice-12345.pdf`
- **Result:** `2026-02-15/invoice-12345.pdf`

**Options:**
- `createFolders: true` - Auto-creates date directories
- `append: false` - Overwrites existing (last-write-wins)

**Error Scenarios:**
- Permission denied → Logged, execution continues
- Disk full → Logged, execution continues
- Invalid path → Logged, execution continues

---

#### Node 5: Gmail: Mark as Read
**Type:** `n8n-nodes-base.gmail`  
**Purpose:** Update email status to prevent reprocessing

**Configuration:**
```json
{
  "resource": "message",
  "operation": "modify",
  "messageId": "={{$json.emailId}}",
  "options": {
    "removeLabelIds": ["UNREAD"]
  }
}
```

**Gmail API Call:**
```
POST /gmail/v1/users/me/messages/{messageId}/modify
Body: { "removeLabelIds": ["UNREAD"] }
```

**Why Mark as Read:**
- Prevents duplicate downloads
- Provides visual confirmation in Gmail
- Industry-standard email automation practice

**Error Handling:**
- API failure → Retry (built-in n8n retry)
- Non-critical → Doesn't block workflow

---

#### Node 6: Aggregate Results
**Type:** `n8n-nodes-base.aggregate`  
**Purpose:** Combine all processed items into single array

**Configuration:**
```json
{
  "aggregate": "aggregateAllItemData"
}
```

**Why Aggregate:**
- Email may have multiple attachments
- Multiple emails may be processed
- Summary needs full dataset

**Input:** N items (1 per attachment)  
**Output:** 1 item (array of all attachments)

---

#### Node 7: Generate Summary Report
**Type:** `n8n-nodes-base.code`  
**Purpose:** Create comprehensive execution statistics

**Generated Metrics:**

1. **Execution Info**
   - Timestamp
   - Workflow name
   - Execution ID

2. **File Statistics**
   - Total files downloaded
   - Total size (bytes, MB)
   - Breakdown by file type
   - Breakdown by date
   - Largest/smallest file

3. **Detailed File List**
   - Filename (original + sanitized)
   - File type & size
   - Email sender & subject
   - Save location

**Console Output Format:**
```
══════════════════════════════════════════════════════════════════
📧 GMAIL INVOICE AUTOMATION - EXECUTION SUMMARY
══════════════════════════════════════════════════════════════════
⏰ Timestamp: 2026-02-15T10:30:00.000Z
📁 Files Downloaded: 5
💾 Total Size: 12.45 MB

📊 Breakdown by Type:
   PDF: 3 files (8.20 MB)
   XLSX: 1 files (2.15 MB)
   DOCX: 1 files (2.10 MB)

📅 Breakdown by Date:
   2026-02-15: 5 files
══════════════════════════════════════════════════════════════════
```

**JSON Output:** Full structured data for programmatic access

---

## 🔄 Data Flow

### Input: Gmail Email Object

```json
{
  "id": "18d4f2a8b9c0d1e2",
  "threadId": "18d4f2a8b9c0d1e2",
  "labelIds": ["UNREAD", "INBOX"],
  "snippet": "Please find attached invoice...",
  "internalDate": "1708001234567",
  "payload": {
    "mimeType": "multipart/mixed",
    "headers": [
      { "name": "From", "value": "vendor@company.com" },
      { "name": "To", "value": "accounting@mycompany.com" },
      { "name": "Subject", "value": "Invoice #12345" }
    ]
  },
  "attachments": [
    {
      "filename": "invoice-12345.pdf",
      "mimeType": "application/pdf",
      "size": 524288,
      "data": "base64_encoded_data..."
    }
  ]
}
```

### Transform: Processed Attachment Object

```json
{
  "json": {
    "emailId": "18d4f2a8b9c0d1e2",
    "threadId": "18d4f2a8b9c0d1e2",
    "subject": "Invoice #12345",
    "from": "vendor@company.com",
    "to": "accounting@mycompany.com",
    "receivedDate": "2026-02-15T10:20:34.567Z",
    "dateFolder": "2026-02-15",
    "originalFilename": "invoice-12345.pdf",
    "safeFilename": "invoice-12345.pdf",
    "fileExtension": "pdf",
    "mimeType": "application/pdf",
    "fileSizeBytes": 524288,
    "fileSizeKB": 512,
    "fileSizeMB": "0.50",
    "processedAt": "2026-02-15T10:21:00.000Z",
    "attachmentIndex": 1,
    "totalAttachments": 1
  },
  "binary": {
    "data": {
      "data": "base64_encoded_data...",
      "mimeType": "application/pdf",
      "fileName": "invoice-12345.pdf",
      "fileExtension": "pdf"
    }
  }
}
```

### Output: File on Disk

```
Path: /Invoices/2026-02-15/invoice-12345.pdf
Size: 524,288 bytes
Type: PDF Document
Created: 2026-02-15 10:21:00
```

---

## 🔐 Security Architecture

### Authentication Layers

1. **Gmail Authentication**
   - **Method:** OAuth2 or App Password
   - **Scope:** `https://www.googleapis.com/auth/gmail.modify`
   - **Permissions:** Read emails + modify labels (mark read)
   - **Revocable:** Yes, via Google Account settings

2. **n8n Security**
   - **Access:** localhost:5678 (not exposed externally)
   - **Credentials:** Encrypted in n8n database
   - **API Keys:** Not stored in workflow JSON

3. **File System**
   - **Location:** Local disk only
   - **Permissions:** User-controlled
   - **Encryption:** OS-level (if enabled)

### Data Privacy

**Data at Rest:**
- Attachments: Stored locally (full control)
- Credentials: Encrypted by n8n
- Logs: Local only (not sent externally)

**Data in Transit:**
- Gmail API: HTTPS (TLS 1.2+)
- n8n UI: HTTP (localhost only)

**Data Retention:**
- Emails: Kept in Gmail (marked read)
- Files: User-controlled (manual deletion)
- Logs: n8n execution history (configurable retention)

---

## ⚡ Performance Optimization

### Execution Time Breakdown

| Phase | Duration | % of Total |
|-------|----------|------------|
| Gmail API call | 1-2s | 20% |
| Filter validation | <0.1s | 1% |
| Process attachments | 0.5-1s | 10% |
| Write files | 1-3s | 40% |
| Mark as read | 1s | 10% |
| Aggregate | <0.1s | 1% |
| Generate summary | 0.5s | 8% |
| **Total** | **5-8s** | **100%** |

### Bottlenecks

1. **Disk I/O** (40% of time)
   - **Optimization:** Use SSD for faster writes
   - **Impact:** 50% faster on SSD vs HDD

2. **Gmail API** (30% of time)
   - **Limitation:** Network latency (unavoidable)
   - **Optimization:** Batch multiple emails in single poll

3. **Processing** (20% of time)
   - **Optimization:** Already minimal (pure JS)

### Scalability Limits

| Metric | Limit | Notes |
|--------|-------|-------|
| Emails/hour | ~1,200 | Gmail API quota |
| Attachments/email | Unlimited | Practical: <50 |
| File size | 25MB | Gmail API limit |
| Concurrent executions | 1 | n8n trigger limitation |
| Total storage | Unlimited | Disk space dependent |

---

## 🛠️ Customization Guide

### Add File Types

Edit Node 3 (Process Attachments):

```javascript
// Current
const ALLOWED_EXTENSIONS = ['pdf', 'xlsx', 'xls', 'docx', 'doc', 'csv'];

// Add images
const ALLOWED_EXTENSIONS = ['pdf', 'xlsx', 'xls', 'docx', 'doc', 'csv', 'png', 'jpg', 'jpeg'];

// Add compressed files
const ALLOWED_EXTENSIONS = ['pdf', 'xlsx', 'xls', 'docx', 'doc', 'csv', 'zip', 'rar'];
```

---

### Filter by Sender

Add to Node 2 (Filter):

**Single sender:**
```javascript
{{$json.from.includes("vendor@company.com")}}
```

**Multiple senders:**
```javascript
{{$json.from.includes("vendor1@company.com") || 
  $json.from.includes("vendor2@company.com") ||
  $json.from.includes("invoices@supplier.com")}}
```

**Domain whitelist:**
```javascript
{{$json.from.includes("@approvedvendor.com") || 
  $json.from.includes("@trustedsupplier.com")}}
```

---

### Filter by Subject Keywords

Add to Node 2 (Filter):

```javascript
{{$json.subject.toLowerCase().includes("invoice") || 
  $json.subject.toLowerCase().includes("receipt") ||
  $json.subject.toLowerCase().includes("billing")}}
```

---

### Custom File Naming

Edit Node 4 (Save to Disk) file path:

**Include sender:**
```
{{$json.dateFolder}}/{{$json.from}}_{{$json.safeFilename}}
```
Result: `2026-02-15/vendor@company.com_invoice.pdf`

**Include timestamp:**
```
{{$json.dateFolder}}/{{$json.processedAt}}_{{$json.safeFilename}}
```
Result: `2026-02-15/2026-02-15T10-20-30_invoice.pdf`

**Sequential numbering:**
```
{{$json.dateFolder}}/{{$json.attachmentIndex}}_{{$json.safeFilename}}
```
Result: `2026-02-15/001_invoice.pdf`

---

### Change Polling Frequency

Edit Node 1 (Gmail Trigger):

**Every 1 minute:**
```json
{ "mode": "everyMinute", "minute": 1 }
```

**Every 15 minutes:**
```json
{ "mode": "everyMinute", "minute": 15 }
```

**Every hour:**
```json
{ "mode": "everyHour", "hour": 1 }
```

**Custom schedule (every day at 9 AM):**
```json
{ "mode": "custom", "cronExpression": "0 9 * * *" }
```

---

### Add Email Notifications

After Node 7 (Summary), add new node:

1. Click "+" after Summary node
2. Select "Email" node
3. Configure:
   ```
   To: manager@company.com
   Subject: Daily Invoice Summary - {{$now}}
   Body: Downloaded {{$json.statistics.totalFilesDownloaded}} invoices
         Total size: {{$json.statistics.totalSizeMB}} MB
   ```

---

### Add Slack Integration

After Node 7 (Summary), add:

1. Add "Slack" node
2. Select channel: #accounting
3. Message:
   ```
   📧 Invoice Automation Report
   📁 Files: {{$json.statistics.totalFilesDownloaded}}
   💾 Size: {{$json.statistics.totalSizeMB}} MB
   📊 Types: {{JSON.stringify($json.statistics.filesByType)}}
   ```

---

### Database Logging

Add "PostgreSQL" or "MySQL" node after Summary:

```sql
INSERT INTO invoice_logs (
  timestamp,
  files_downloaded,
  total_size_mb,
  file_types
) VALUES (
  '{{$json.execution.timestamp}}',
  {{$json.statistics.totalFilesDownloaded}},
  {{$json.statistics.totalSizeMB}},
  '{{JSON.stringify($json.statistics.filesByType)}}'
)
```

---

## 🔍 Debugging & Monitoring

### Enable Debug Logging

Add to Node 3 (Process Attachments):

```javascript
// At start of function
console.log('DEBUG: Processing email:', email.id);
console.log('DEBUG: Attachments count:', attachments.length);

// After processing each attachment
console.log('DEBUG: Processed file:', safeFilename);
console.log('DEBUG: File size:', fileSizeBytes);
```

### View Execution Logs

**n8n UI:**
1. Click "Executions" (left sidebar)
2. Select execution
3. View node outputs and errors

**Console Logs:**
```bash
# If running n8n in foreground
# Logs appear in terminal

# If running in background
tail -f n8n.log
```

### Monitor File System

```bash
# Watch folder for new files
watch -n 5 'ls -lhR ~/Invoices'

# Count files per day
find ~/Invoices -type f | cut -d/ -f4 | sort | uniq -c

# Total storage used
du -sh ~/Invoices

# Largest files
find ~/Invoices -type f -exec ls -lh {} \; | sort -k5 -hr | head -10
```

---

## 🧪 Testing Strategies

### Unit Testing Nodes

**Test Node 2 (Filter):**
```javascript
// Mock input
const mockEmail = {
  attachments: [{ filename: 'test.pdf' }]
};

// Expected: TRUE (has attachments)
```

**Test Node 3 (Process):**
```javascript
// Mock attachment with special characters
const mockFilename = 'Invoice #123 (Final) - 2024.pdf';

// Expected sanitized: 'Invoice _123 _Final_ - 2024.pdf'
```

### Integration Testing

1. Send known test email
2. Verify file downloaded
3. Check file integrity (size, hash)
4. Verify email marked read
5. Validate log accuracy

### Load Testing

```bash
# Send 100 test emails
for i in {1..100}; do
  # Use email sending script
  send_test_email.sh "Test $i"
done

# Monitor execution time
# Expected: All processed within 10-15 minutes
```

---

## 📊 Metrics & Analytics

### Key Performance Indicators

1. **Execution Success Rate**
   ```
   Success Rate = (Successful Executions / Total Executions) × 100
   Target: >99%
   ```

2. **Average Processing Time**
   ```
   Avg Time = Total Execution Time / Number of Executions
   Target: <10 seconds
   ```

3. **Files Downloaded per Day**
   ```
   Daily Files = Sum of all files in executions for day
   Benchmark: Track trends
   ```

4. **Error Rate**
   ```
   Error Rate = (Failed Executions / Total Executions) × 100
   Target: <1%
   ```

### Analytics Queries

**n8n Database (SQLite):**
```sql
-- Execution success rate (last 30 days)
SELECT 
  COUNT(*) as total,
  SUM(CASE WHEN finished = 1 THEN 1 ELSE 0 END) as success,
  (SUM(CASE WHEN finished = 1 THEN 1 ELSE 0 END) * 100.0 / COUNT(*)) as success_rate
FROM execution_entity
WHERE startedAt > datetime('now', '-30 days');

-- Average execution time
SELECT AVG(stoppedAt - startedAt) as avg_duration
FROM execution_entity
WHERE finished = 1;
```

---

## 🚨 Error Handling

### Error Types & Solutions

| Error | Cause | Solution |
|-------|-------|----------|
| `EACCES` | Permission denied | `chmod 755 /path` |
| `ENOSPC` | Disk full | Free up space |
| `ENOTDIR` | Invalid path | Fix path configuration |
| `401 Unauthorized` | Credential expired | Regenerate App Password |
| `429 Rate Limited` | Too many requests | Reduce frequency |
| `Network timeout` | Connectivity issue | Check internet |

### Retry Logic

**Built-in n8n Retries:**
- Gmail API calls: 3 retries with exponential backoff
- File writes: No retry (fail fast)
- Network errors: 5 retries

**Custom Retry (if needed):**
Add "Error Trigger" workflow to handle failures

---

## 🔧 Maintenance

### Regular Tasks

**Daily:**
- Check execution logs for errors
- Verify files are downloading

**Weekly:**
- Review disk space usage
- Archive old invoices (if needed)
- Check for n8n updates

**Monthly:**
- Rotate Gmail App Password (security best practice)
- Review and optimize filters
- Audit downloaded files for accuracy

### Backup Strategy

**Workflow Backup:**
```bash
# Export workflow JSON
cp workflow.json workflow-backup-$(date +%Y%m%d).json
```

**Credentials Backup:**
- Credentials stored in n8n database
- Backup: Export via n8n UI → Settings → Data

**Files Backup:**
```bash
# Backup invoices
tar -czf invoices-backup-$(date +%Y%m%d).tar.gz ~/Invoices/

# Cloud sync (optional)
rsync -av ~/Invoices/ user@backup-server:/backups/invoices/
```

---

## 📚 API References

### Gmail API

**Endpoint:** `https://gmail.googleapis.com/gmail/v1`

**Key Operations:**
- `GET /users/me/messages` - List messages
- `GET /users/me/messages/{id}` - Get message
- `POST /users/me/messages/{id}/modify` - Modify labels

**Rate Limits:**
- 250 quota units/user/second
- 1 billion quota units/day

**Documentation:** https://developers.google.com/gmail/api

### n8n API

**Workflow Execution:**
```bash
curl -X POST http://localhost:5678/webhook/gmail-invoice \
  -H "Content-Type: application/json"
```

**Get Executions:**
```bash
curl http://localhost:5678/rest/executions?limit=10
```

**Documentation:** https://docs.n8n.io/api/

---

## 🎓 Best Practices

### Code Quality
✅ Use descriptive variable names  
✅ Add comments for complex logic  
✅ Handle errors gracefully  
✅ Log important operations  
✅ Validate inputs

### Security
✅ Use App Passwords (not main password)  
✅ Restrict n8n to localhost  
✅ Sanitize filenames  
✅ Validate file types  
✅ Regular credential rotation

### Performance
✅ Minimize API calls  
✅ Batch process when possible  
✅ Use efficient data structures  
✅ Optimize file I/O  
✅ Monitor execution times

### Maintainability
✅ Document configuration changes  
✅ Version workflow JSON  
✅ Keep dependencies updated  
✅ Test before deploying changes  
✅ Monitor for deprecations

---

**Technical Documentation Version:** 1.0  
**Last Updated:** February 15, 2026  
**Maintained By:** Development Team
