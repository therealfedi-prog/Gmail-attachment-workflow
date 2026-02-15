# 🧪 Testing & Validation Guide

> **Complete test suite to verify all functionality**

---

## 🎯 Testing Objectives

Validate that the Gmail Invoice Automation System:

1. ✅ Retrieves emails with attachments automatically
2. ✅ Downloads only valid file types (PDF, Excel, Word, CSV)
3. ✅ Organizes files correctly by date (YYYY-MM-DD)
4. ✅ Marks processed emails as read
5. ✅ Generates accurate download statistics
6. ✅ Handles edge cases gracefully
7. ✅ Maintains security and reliability

---

## 📋 Pre-Test Checklist

Before running tests:

- [ ] n8n is running on http://localhost:5678
- [ ] Workflow is imported successfully
- [ ] Gmail credentials are configured
- [ ] Download path is set correctly
- [ ] Workflow is ACTIVATED (green toggle)
- [ ] Test email account is accessible
- [ ] Download folder exists and is writable

---

## 🚀 Quick Validation Test

**Purpose:** Verify basic end-to-end functionality

**Time:** 5 minutes

**Steps:**
1. Send email to your Gmail with 1 PDF attachment
2. Subject: "Quick Test Invoice"
3. Keep email UNREAD
4. Wait 5 minutes OR click "Test workflow" → "Execute Workflow"
5. Check download folder for file
6. Verify email is marked READ

**Expected Result:** ✅ PDF downloaded to `YYYY-MM-DD/filename.pdf`, email marked read

**Status:** [ ] PASS [ ] FAIL

---

## 📝 Comprehensive Test Suite

### TEST 1: Single PDF Attachment

**Category:** Basic Functionality  
**Priority:** Critical  
**Duration:** 5 minutes

**Preconditions:**
- Workflow active
- Gmail inbox accessible

**Test Steps:**
1. Create test PDF file: `test-invoice-001.pdf`
2. Send email:
   - To: your-gmail@gmail.com
   - Subject: "Test Invoice #001"
   - Body: "Please process this invoice"
   - Attachment: test-invoice-001.pdf
3. Keep email UNREAD
4. Wait for workflow execution (≤5 min)

**Expected Results:**
✅ File downloaded: `/Invoices/2026-02-15/test-invoice-001.pdf`  
✅ Email marked READ in Gmail  
✅ Execution log shows 1 file processed  
✅ File size matches original  
✅ File is readable (not corrupted)

**Validation Commands:**
```bash
# Check file exists
ls -la ~/Invoices/$(date +%Y-%m-%d)/test-invoice-001.pdf

# Verify file size
stat -f%z ~/Invoices/$(date +%Y-%m-%d)/test-invoice-001.pdf

# Check file type
file ~/Invoices/$(date +%Y-%m-%d)/test-invoice-001.pdf
# Expected: PDF document
```

**Actual Results:**
```
File size: _______ bytes
File type: _____________
Email status: [ ] READ [ ] UNREAD
```

**Status:** [ ] PASS [ ] FAIL

**Notes:**
_____________________________________________________________________

---

### TEST 2: Multiple Attachments (Mixed Types)

**Category:** File Type Filtering  
**Priority:** Critical  
**Duration:** 5 minutes

**Purpose:** Verify file type filtering works correctly

**Test Steps:**
1. Create test files:
   - invoice.pdf
   - report.xlsx
   - contract.docx
   - data.csv
   - photo.jpg (should be filtered)
   - readme.txt (should be filtered)
2. Send single email with ALL 6 attachments
3. Subject: "Multiple File Types Test"

**Expected Results:**
✅ 4 files downloaded (PDF, XLSX, DOCX, CSV)  
✅ 2 files filtered out (JPG, TXT)  
✅ All 4 in same date folder  
✅ Execution log shows correct breakdown

**Validation:**
```bash
# Count files in today's folder
ls ~/Invoices/$(date +%Y-%m-%d)/ | wc -l
# Expected: 4

# Check for specific types
ls ~/Invoices/$(date +%Y-%m-%d)/*.pdf
ls ~/Invoices/$(date +%Y-%m-%d)/*.xlsx
ls ~/Invoices/$(date +%Y-%m-%d)/*.docx
ls ~/Invoices/$(date +%Y-%m-%d)/*.csv

# Verify JPG and TXT NOT present
ls ~/Invoices/$(date +%Y-%m-%d)/*.jpg 2>&1
# Expected: No such file
ls ~/Invoices/$(date +%Y-%m-%d)/*.txt 2>&1
# Expected: No such file
```

**Log Validation:**
Check Summary Report node output:
```json
{
  "statistics": {
    "totalFilesDownloaded": 4,
    "filesByType": {
      "pdf": { "count": 1 },
      "xlsx": { "count": 1 },
      "docx": { "count": 1 },
      "csv": { "count": 1 }
    }
  }
}
```

**Status:** [ ] PASS [ ] FAIL

---

### TEST 3: Multiple Emails (Batch Processing)

**Category:** Batch Processing  
**Priority:** High  
**Duration:** 10 minutes

**Purpose:** Verify workflow processes multiple emails in single execution

**Test Steps:**
1. Send 5 separate emails (each with 1 PDF):
   - Email 1: invoice-001.pdf, Subject: "Invoice 001"
   - Email 2: invoice-002.pdf, Subject: "Invoice 002"
   - Email 3: invoice-003.pdf, Subject: "Invoice 003"
   - Email 4: receipt-001.pdf, Subject: "Receipt 001"
   - Email 5: report.pdf, Subject: "Monthly Report"
2. Keep ALL emails UNREAD
3. Trigger single workflow execution

**Expected Results:**
✅ All 5 files downloaded  
✅ All 5 emails marked READ  
✅ All files in same date folder  
✅ Execution processes all in ~10 seconds  
✅ Log shows totalFilesDownloaded: 5

**Validation:**
```bash
# Count total files
ls ~/Invoices/$(date +%Y-%m-%d)/ | wc -l
# Expected: 5 (plus any from previous tests)

# Verify all specific files
for i in 001 002 003; do
  ls ~/Invoices/$(date +%Y-%m-%d)/invoice-$i.pdf
done
ls ~/Invoices/$(date +%Y-%m-%d)/receipt-001.pdf
ls ~/Invoices/$(date +%Y-%m-%d)/report.pdf
```

**Gmail Verification:**
- Check all 5 emails are marked READ
- No UNREAD badge on any test email

**Status:** [ ] PASS [ ] FAIL

---

### TEST 4: Email Without Attachments

**Category:** Edge Case Handling  
**Priority:** Medium  
**Duration:** 5 minutes

**Purpose:** Verify emails without attachments are ignored

**Test Steps:**
1. Send email WITHOUT attachments
   - Subject: "No attachments here"
   - Body: "This is just a text email"
2. Keep UNREAD
3. Trigger workflow

**Expected Results:**
✅ Email is NOT processed  
✅ No files downloaded  
✅ Email remains UNREAD  
✅ Execution log shows 0 items processed  
✅ No errors in execution log

**Validation:**
```bash
# Check execution log in n8n
# Filter node should show: FALSE (did not proceed)
# Process Attachments node should show: Not executed
```

**Gmail Status:**
- Email should still be UNREAD ✅

**Status:** [ ] PASS [ ] FAIL

---

### TEST 5: Already Read Emails

**Category:** Status Filtering  
**Priority:** High  
**Duration:** 5 minutes

**Purpose:** Verify read emails are skipped to prevent reprocessing

**Test Steps:**
1. Send email with PDF attachment
2. Manually mark as READ in Gmail
3. Trigger workflow execution

**Expected Results:**
✅ Email is ignored (not in query results)  
✅ No file downloaded  
✅ Execution log shows 0 items

**Validation:**
- Check Gmail Trigger node output: Should be empty array
- No execution of downstream nodes

**Status:** [ ] PASS [ ] FAIL

---

### TEST 6: Date-Based Organization

**Category:** File Organization  
**Priority:** Critical  
**Duration:** 10 minutes

**Purpose:** Verify files organized by correct date

**Test Steps:**
1. Send email TODAY with: today-file.pdf
2. Change system date to YESTERDAY (or use Gmail API to backdate email)
3. Send email YESTERDAY with: yesterday-file.pdf
4. Reset system date

**Expected Results:**
✅ today-file.pdf in `/Invoices/2026-02-15/`  
✅ yesterday-file.pdf in `/Invoices/2026-02-14/`  
✅ Separate folders for each date  
✅ Log shows filesByDate breakdown

**Validation:**
```bash
# Check folder structure
ls -la ~/Invoices/
# Expected:
# drwxr-xr-x 2026-02-15/
# drwxr-xr-x 2026-02-14/

# Verify files in correct folders
ls ~/Invoices/2026-02-15/today-file.pdf
ls ~/Invoices/2026-02-14/yesterday-file.pdf
```

**Status:** [ ] PASS [ ] FAIL

---

### TEST 7: Large File Handling

**Category:** Performance  
**Priority:** Medium  
**Duration:** 10 minutes

**Purpose:** Verify handling of large attachments (up to Gmail limit)

**Test Steps:**
1. Create large PDF (10-20 MB):
   ```bash
   # Generate test file
   dd if=/dev/zero of=large-invoice.pdf bs=1M count=15
   ```
2. Send email with large attachment
3. Monitor execution time

**Expected Results:**
✅ File downloaded successfully  
✅ File size matches original (15 MB)  
✅ No timeout errors  
✅ Execution completes in <30 seconds  
✅ File is readable/valid

**Validation:**
```bash
# Check file size
ls -lh ~/Invoices/$(date +%Y-%m-%d)/large-invoice.pdf
# Expected: ~15M

# Verify integrity
md5sum original-file.pdf
md5sum ~/Invoices/$(date +%Y-%m-%d)/large-invoice.pdf
# Hashes should match
```

**Execution Time:** _______ seconds

**Status:** [ ] PASS [ ] FAIL

---

### TEST 8: Special Characters in Filename

**Category:** Filename Sanitization  
**Priority:** High  
**Duration:** 5 minutes

**Purpose:** Verify special characters are handled safely

**Test Steps:**
1. Create file with problematic name:
   ```
   Invoice #123 (Final) - Company<>Name.pdf
   ```
2. Send email with this attachment

**Expected Results:**
✅ File downloads successfully  
✅ Problematic characters replaced with underscores  
✅ Filename on disk: `Invoice _123 _Final_ - Company__Name.pdf`  
✅ No filesystem errors

**Validation:**
```bash
# Check sanitized filename
ls ~/Invoices/$(date +%Y-%m-%d)/ | grep "Invoice"
# Should show sanitized version
```

**Actual Filename:** _________________________________

**Status:** [ ] PASS [ ] FAIL

---

### TEST 9: Duplicate Filenames

**Category:** Conflict Handling  
**Priority:** Medium  
**Duration:** 5 minutes

**Purpose:** Verify behavior with duplicate filenames

**Test Steps:**
1. Send email with: invoice.pdf
2. Send another email with: invoice.pdf (exact same name)
3. Both from same day

**Expected Results:**
✅ Both downloads attempted  
✅ Second file overwrites first (last-write-wins)  
✅ Only 1 file exists at end  
✅ No errors in execution log

**Validation:**
```bash
# Check only one file exists
ls ~/Invoices/$(date +%Y-%m-%d)/invoice.pdf
# Should exist

# Count occurrences
ls ~/Invoices/$(date +%Y-%m-%d)/ | grep -c "invoice.pdf"
# Expected: 1
```

**Status:** [ ] PASS [ ] FAIL

---

### TEST 10: Polling Frequency Verification

**Category:** Scheduling  
**Priority:** Low  
**Duration:** 15 minutes

**Purpose:** Verify 5-minute polling interval

**Test Steps:**
1. Note current time: __:__
2. Send test email with attachment
3. Monitor n8n Executions tab
4. Record execution timestamps

**Expected Results:**
✅ Workflow executes every 5 minutes  
✅ Email processed within 5 minutes of sending  
✅ Consistent interval between executions

**Execution Timestamps:**
1. __:__:__
2. __:__:__ (should be +5 min)
3. __:__:__ (should be +5 min)
4. __:__:__ (should be +5 min)

**Status:** [ ] PASS [ ] FAIL

---

### TEST 11: Error Recovery (Permission Denied)

**Category:** Error Handling  
**Priority:** High  
**Duration:** 5 minutes

**Purpose:** Verify graceful handling of filesystem errors

**Test Steps:**
1. Remove write permissions:
   ```bash
   chmod 000 ~/Invoices
   ```
2. Send test email with attachment
3. Trigger workflow
4. Check execution log for error
5. Restore permissions:
   ```bash
   chmod 755 ~/Invoices
   ```
6. Trigger again

**Expected Results:**
✅ First execution logs error (permission denied)  
✅ Workflow doesn't crash  
✅ Error message is clear  
✅ After permission fix, next email processes successfully

**Error Message Seen:**
```
_____________________________________________________________________
```

**Status:** [ ] PASS [ ] FAIL

---

### TEST 12: High Volume Processing

**Category:** Scalability  
**Priority:** Low  
**Duration:** 30 minutes

**Purpose:** Verify handling of high email volume

**Test Steps:**
1. Send 50 emails with attachments rapidly
2. All kept UNREAD
3. Monitor workflow processing over multiple executions

**Expected Results:**
✅ All 50 emails eventually processed  
✅ No rate limit errors from Gmail API  
✅ Batch processing across multiple 5-min intervals  
✅ All files downloaded correctly  
✅ All emails marked read

**Validation:**
```bash
# Count total files
find ~/Invoices/$(date +%Y-%m-%d)/ -type f | wc -l
# Expected: 50 (plus any from other tests)

# Check Gmail for remaining unread
# Expected: 0 unread test emails
```

**Processing Time:** _______ minutes (total)

**Status:** [ ] PASS [ ] FAIL

---

## 📊 Test Summary Report

### Results Overview

| Test # | Name | Category | Status | Notes |
|--------|------|----------|--------|-------|
| 1 | Single PDF | Basic | [ ] | _____ |
| 2 | Multiple Types | Filtering | [ ] | _____ |
| 3 | Batch Processing | Performance | [ ] | _____ |
| 4 | No Attachments | Edge Case | [ ] | _____ |
| 5 | Already Read | Filtering | [ ] | _____ |
| 6 | Date Organization | Organization | [ ] | _____ |
| 7 | Large Files | Performance | [ ] | _____ |
| 8 | Special Chars | Sanitization | [ ] | _____ |
| 9 | Duplicates | Conflict | [ ] | _____ |
| 10 | Polling | Scheduling | [ ] | _____ |
| 11 | Error Recovery | Reliability | [ ] | _____ |
| 12 | High Volume | Scalability | [ ] | _____ |

### Pass Rate

- **Total Tests:** 12
- **Passed:** _____
- **Failed:** _____
- **Pass Rate:** _____% 

**Target:** ≥95% (11/12 tests)

---

## ✅ Acceptance Criteria

For project to PASS evaluation:

### Critical Requirements (Must Pass):
- [ ] TEST 1: Single PDF download ✅
- [ ] TEST 2: File type filtering ✅
- [ ] TEST 3: Batch processing ✅
- [ ] TEST 5: Skip read emails ✅
- [ ] TEST 6: Date organization ✅

### High Priority (Should Pass):
- [ ] TEST 7: Large files ✅
- [ ] TEST 8: Special characters ✅
- [ ] TEST 11: Error handling ✅

### Medium Priority (Nice to Pass):
- [ ] TEST 4: No attachments ✅
- [ ] TEST 9: Duplicates ✅
- [ ] TEST 12: High volume ✅

### Low Priority (Optional):
- [ ] TEST 10: Polling frequency ✅

**Minimum to Pass:** All 5 Critical + 2/3 High Priority = 7/12 tests

---

## 🔧 Debugging Failed Tests

### If Test Fails:

1. **Check n8n Execution Log**
   - Executions → Select failed execution
   - Review each node's output
   - Look for error messages

2. **Verify Gmail Query**
   - Gmail Trigger node
   - Ensure query: `has:attachment is:unread`
   - Check if test email matches criteria

3. **Check File Permissions**
   ```bash
   ls -la ~/Invoices/
   # Ensure: drwxr-xr-x (755 permissions)
   
   # Fix if needed:
   chmod 755 ~/Invoices
   ```

4. **Verify Workflow Active**
   - Toggle should be GREEN
   - Says "Active" not "Inactive"

5. **Check Gmail Credentials**
   - Test OAuth connection
   - Or regenerate App Password

6. **Review Node Configuration**
   - Node 2: Filter condition correct?
   - Node 3: File extensions allowed?
   - Node 4: Path template valid?

---

## 📈 Performance Benchmarks

| Metric | Target | Actual | Status |
|--------|--------|--------|--------|
| Emails/hour | 100+ | _____ | [ ] |
| Avg Execution Time | <10s | _____ | [ ] |
| Success Rate | >99% | _____ | [ ] |
| File Accuracy | 100% | _____ | [ ] |
| Date Org Accuracy | 100% | _____ | [ ] |

---

## 🎓 Test Completion Sign-Off

**Tested By:** _______________________  
**Date:** ____ / ____ / ______  
**Test Duration:** _______ hours  
**Overall Result:** [ ] PASS [ ] FAIL  

**Recommendation:** [ ] Approve [ ] Reject [ ] Needs Work

**Additional Notes:**
```
_____________________________________________________________________

_____________________________________________________________________

_____________________________________________________________________
```

---

**Testing Guide Version:** 1.0  
**Last Updated:** February 15, 2026  
**Status:** Ready for Execution ✅
