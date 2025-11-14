# API Keys and Authentication

## Required API Keys

### 1. Google Service Account

**Type**: Service Account JSON file or JSON string

**Purpose**: 
- Authenticate with Google Sheets API v4
- Authenticate with Google Drive API v3
- Impersonate users for Drive/Sheets operations

**Location**: 
- File: `/etc/secrets/google-credentials.json` (default)
- OR: Environment variable `GSPREAD_SERVICE_ACCOUNT_JSON` (full JSON string)
- OR: Individual components via environment variables

**Required Scopes**:
- `https://www.googleapis.com/auth/spreadsheets`
- `https://www.googleapis.com/auth/drive`
- `https://www.googleapis.com/auth/drive.readonly`

**How to Obtain**:
1. Go to Google Cloud Console
2. Create or select a project
3. Enable Google Sheets API and Google Drive API
4. Create a Service Account
5. Generate JSON key file
6. Share target folders with service account email

**Service Account JSON Structure**:
```json
{
  "type": "service_account",
  "project_id": "your-project-id",
  "private_key_id": "...",
  "private_key": "-----BEGIN PRIVATE KEY-----\n...\n-----END PRIVATE KEY-----\n",
  "client_email": "bot@project.iam.gserviceaccount.com",
  "client_id": "...",
  "auth_uri": "https://accounts.google.com/o/oauth2/auth",
  "token_uri": "https://oauth2.googleapis.com/token",
  "auth_provider_x509_cert_url": "https://www.googleapis.com/oauth2/v1/certs",
  "client_x509_cert_url": "..."
}
```

---

### 2. OpenAI API Key

**Type**: API Key (string)

**Purpose**: 
- LLM processing for WI parsing
- LLM enhancement for AT transactions
- LLM cleaning for TRT data

**Location**: Environment variable `OPENAI_API_KEY`

**Format**: `sk-proj-...` or `sk-...`

**Models Used**:
- `gpt-4o-mini` - WI parsing, TRT cleaning
- `gpt-3.5-turbo-1106` - AT enhancement

**How to Obtain**:
1. Go to https://platform.openai.com
2. Create account or sign in
3. Go to API Keys section
4. Create new secret key
5. Copy key (shown only once)

**⚠️ Security Note**: 
- See `backend/PII_FTI_COMPLIANCE_ANALYSIS.md` for PII/FTI compliance concerns
- Currently sends full tax documents to OpenAI (NOT COMPLIANT)
- Tokenization recommended before LLM calls

---

### 3. Logiqs TPS API Credentials

**Type**: API Key + Secret Token OR Basic Auth

**Purpose**: 
- Update case data in Logiqs
- Create tasks in Logiqs
- Retrieve case information

**Location**: 
- `LOGIQS_API_KEY` and `LOGIQS_SECRET_TOKEN` (preferred)
- OR: `TPS_AUTH` or `LOGIQS_BASIC` (Basic Auth string)

**Format**: 
- API Key: Alphanumeric string
- Secret Token: Alphanumeric string
- Basic Auth: `Basic base64(api_key:secret_token)`

**Base URL**: `https://tps.logiqs.com/publicapi/V3`

**Endpoints Used**:
- `POST /UpdateCase/UpdateCase` - Update case
- `POST /Task/Task` - Create task
- `GET /Case/Case` - Get case summary

**How to Obtain**:
- Contact Logiqs support for API credentials
- Obtain from Logiqs admin panel (if available)

**Additional Logiqs Credentials**:
- `SERVICE_ACCOUNT_LOGIQS_USERNAME` - Fallback username
- `SERVICE_ACCOUNT_LOGIQS_PASSWORD` - Fallback password
- `LOGIQS_RUN_AS_USER_ID` - Default user ID for tasks (default: `1483`)

---

## Authentication Flow

### Google Services Authentication

```python
# Pattern used in code
from google.oauth2.service_account import Credentials
import gspread
from googleapiclient.discovery import build

# Method 1: From file
creds = Credentials.from_service_account_file(
    "/etc/secrets/google-credentials.json",
    scopes=["https://www.googleapis.com/auth/spreadsheets"]
)

# Method 2: From dict (environment variable)
sa_info = json.loads(os.getenv("GSPREAD_SERVICE_ACCOUNT_JSON"))
creds = Credentials.from_service_account_info(sa_info, scopes=scopes)

# Build clients
sheets_svc = build("sheets", "v4", credentials=creds)
drive_svc = build("drive", "v3", credentials=creds)
gspread_client = gspread.authorize(creds)
```

**User Impersonation**:
```python
# Impersonate a user for their Drive/Sheets
creds = Credentials.from_service_account_file(
    service_account_file,
    scopes=scopes,
    subject=user_email  # Impersonate this user
)
```

### OpenAI Authentication

```python
# Pattern used in code
from openai import AsyncOpenAI

client = AsyncOpenAI(api_key=os.getenv("OPENAI_API_KEY"))

# Usage
response = await client.chat.completions.create(
    model="gpt-4o-mini",
    messages=[...]
)
```

### Logiqs TPS Authentication

```python
# Pattern used in code
import requests
import base64

# Method 1: API Key + Secret
api_key = os.getenv("LOGIQS_API_KEY")
secret = os.getenv("LOGIQS_SECRET_TOKEN")
auth_str = base64.b64encode(f"{api_key}:{secret}".encode()).decode()
headers = {
    "Authorization": f"Basic {auth_str}",
    "Content-Type": "application/json"
}

# Method 2: Direct Basic Auth
auth = os.getenv("TPS_AUTH") or os.getenv("LOGIQS_BASIC")
if not auth.lower().startswith(("basic ", "bearer ")):
    auth = f"Basic {auth}"
headers = {"Authorization": auth}

# API call
response = requests.post(
    f"{TPS_BASE_URL}/UpdateCase/UpdateCase",
    headers=headers,
    json=payload
)
```

---

## Security Best Practices

1. **Never commit API keys to version control**
   - Use `.gitignore` for `.env` files
   - Use secrets management in production

2. **Rotate keys regularly**
   - Google Service Account: Rotate every 90 days
   - OpenAI API Key: Rotate if compromised
   - Logiqs Credentials: Rotate per company policy

3. **Use least privilege**
   - Google Service Account: Only necessary scopes
   - Logiqs API: Only necessary permissions

4. **Monitor usage**
   - Google Cloud Console: Monitor API usage
   - OpenAI Dashboard: Monitor token usage and costs
   - Logiqs: Monitor API calls

5. **Store securely**
   - Local: `.env` file (not in repo)
   - Production: Kubernetes secrets, AWS Secrets Manager, etc.
   - CI/CD: Secure environment variables

---

## Testing API Keys

### Test Google Service Account
```python
import gspread
from google.oauth2.service_account import Credentials

creds = Credentials.from_service_account_file(
    "path/to/credentials.json",
    scopes=["https://www.googleapis.com/auth/spreadsheets"]
)
gc = gspread.authorize(creds)
# Should not raise an error
```

### Test OpenAI API Key
```python
from openai import AsyncOpenAI

client = AsyncOpenAI(api_key="your-key")
# Make a test call
response = await client.chat.completions.create(
    model="gpt-4o-mini",
    messages=[{"role": "user", "content": "test"}]
)
# Should return a response
```

### Test Logiqs TPS API
```bash
curl -X GET "https://tps.logiqs.com/publicapi/V3/Case/Case?CaseID=12345" \
  -H "Authorization: Basic $(echo -n 'api_key:secret' | base64)" \
  -H "Content-Type: application/json"
```

---

## Troubleshooting

### Google Authentication Errors
- **"Invalid credentials"**: Check service account JSON format
- **"Permission denied"**: Ensure service account email has access to folders
- **"Token expired"**: Credentials may need refresh (handled automatically)

### OpenAI Authentication Errors
- **"Invalid API key"**: Check key format (should start with `sk-`)
- **"Rate limit exceeded"**: Wait or upgrade plan
- **"Insufficient quota"**: Check OpenAI account billing

### Logiqs TPS Authentication Errors
- **"401 Unauthorized"**: Check API key and secret token
- **"403 Forbidden"**: Check user permissions in Logiqs
- **"Invalid credentials"**: Verify Basic Auth format

