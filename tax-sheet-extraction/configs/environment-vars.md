# Environment Variables

## Required Environment Variables

### Google Services

| Variable | Description | Default | Example |
|----------|-------------|---------|---------|
| `SERVICE_ACCOUNT_EMAIL` | Google Service Account email for impersonation | **REQUIRED** | `bot@project.iam.gserviceaccount.com` |
| `SERVICE_ACCOUNT_FILE` | Path to service account JSON credentials | `/etc/secrets/google-credentials.json` | `/path/to/credentials.json` |
| `TRA_FOLDER_ID` | Public Google Drive folder ID for case sheets | **REQUIRED** | `1abc123def456...` |
| `ADMIN_TRA_FOLDER_ID` | Admin/private Google Drive folder ID (Hub) | **REQUIRED** | `1xyz789ghi012...` |
| `TI_TEMPLATE_ID` | Template spreadsheet ID for TI sheets | Optional | `1LMbQyAchBYHU0L_KGYO-NEdNsqJriPGYq009iw2izho` |
| `AI_GLOSSARY_SHEET_ID` | Sheet ID for WI Raw Data glossary | **REQUIRED** | `1abc123...` |

**Alternative Google Auth** (if SERVICE_ACCOUNT_FILE not used):
- `GSPREAD_SERVICE_ACCOUNT_JSON` - Full JSON as string
- `PRIVATE_KEY` or `PRIVATE_KEY_RAW` - Service account private key
- `PROJECT_ID` - Google Cloud project ID
- `CLIENT_EMAIL` - Service account email
- `CLIENT_ID` - Service account client ID
- `PRIVATE_KEY_ID` - Private key ID
- `AUTH_URI` - OAuth2 auth URI (default: `https://accounts.google.com/o/oauth2/auth`)
- `TOKEN_URI` - Token URI (default: `https://oauth2.googleapis.com/token`)
- `AUTH_PROVIDER_CERT_URL` - Auth provider cert URL
- `CLIENT_CERT_URL` - Client cert URL

### OpenAI

| Variable | Description | Default | Example |
|----------|-------------|---------|---------|
| `OPENAI_API_KEY` | OpenAI API key for LLM processing | **REQUIRED** | `sk-...` |

### Logiqs TPS API

| Variable | Description | Default | Example |
|----------|-------------|---------|---------|
| `LOGIQS_API_KEY` | Logiqs API key | **REQUIRED** | `your-api-key` |
| `LOGIQS_SECRET_TOKEN` | Logiqs secret token | **REQUIRED** | `your-secret-token` |
| `LOGIQS_INVOICE_API_URL` | Invoice API URL | **REQUIRED** | `https://...` |
| `TPS_BASE_URL` | TPS API base URL | `https://tps.logiqs.com/publicapi/V3` | `https://tps.logiqs.com/publicapi/V3` |
| `CASE_SUMMARY_PATH` | Case summary API path | `Case/Case` | `Case/Case` |
| `CASE_SUMMARY_DEBT_KEYS` | Comma-separated debt field keys | `TotalDebt,TotalDebtAmount` | `TotalDebt,TotalDebtAmount` |
| `CASE_SUMMARY_FEE_KEYS` | Comma-separated fee field keys | `ResolutionFee,ResolutionFees,ResolutionFeeAmount` | `ResolutionFee,ResolutionFees` |
| `SERVICE_ACCOUNT_LOGIQS_USERNAME` | Fallback auth username | **REQUIRED** | `username` |
| `SERVICE_ACCOUNT_LOGIQS_PASSWORD` | Fallback auth password | **REQUIRED** | `password` |
| `LOGIQS_RUN_AS_USER_ID` | Default user ID for task assignment | `1483` | `1483` |
| `DEFAULT_LOGIQS_USER_ID` | Fallback user ID | `1483` | `1483` |

**Alternative Logiqs Auth**:
- `TPS_AUTH` or `LOGIQS_BASIC` - Direct Basic Auth string (e.g., `Basic base64string`)

### Application Configuration

| Variable | Description | Default | Example |
|----------|-------------|---------|---------|
| `DEBUG_MODE` | Enable debug mode | `false` | `true`, `1`, `yes` |

## Environment Variable Validation

The application validates required environment variables on startup. Missing variables will cause a critical error log.

**Validation Location**: `backend/app/config.py:36`

**Required Variables List**:
```python
REQUIRED_ENV_VARS = [
    "SERVICE_ACCOUNT_EMAIL",
    "TRA_FOLDER_ID",
    "ADMIN_TRA_FOLDER_ID",
    "OPENAI_API_KEY",
    "LOGIQS_SECRET_TOKEN",
    "LOGIQS_API_KEY",
    "LOGIQS_INVOICE_API_URL",
    "AI_GLOSSARY_SHEET_ID",
    "TPS_BASE_DEFAULT",
    "SERVICE_ACCOUNT_LOGIQS_USERNAME",
    "SERVICE_ACCOUNT_LOGIQS_PASSWORD"
]
```

## Environment Variable Access Pattern

All environment variables are accessed through `backend/app/config.py`:

```python
import os
from app import config

# Access pattern
SERVICE_ACCOUNT_EMAIL = config.SERVICE_ACCOUNT_EMAIL
TRA_FOLDER_ID = config.TRA_FOLDER_ID
OPENAI_API_KEY = config.OPENAI_API_KEY
```

## Notes

1. **Google Credentials**: Can be provided via file path or JSON string
2. **Logiqs Auth**: Can use API key/secret or Basic Auth string
3. **Debug Mode**: Optional, defaults to false
4. **TI Template**: Optional, commented out in validation (may not be used)
5. **Service Account File**: Default path is `/etc/secrets/google-credentials.json` (typical for containerized deployments)

## Security Considerations

⚠️ **Never commit these values to version control!**

- Use `.env` file for local development (add to `.gitignore`)
- Use secrets management for production (Kubernetes secrets, AWS Secrets Manager, etc.)
- Service account JSON should be stored securely and not in code

## Example .env File

```env
# Google Services
SERVICE_ACCOUNT_EMAIL=bot@project.iam.gserviceaccount.com
SERVICE_ACCOUNT_FILE=/etc/secrets/google-credentials.json
TRA_FOLDER_ID=1abc123def456ghi789
ADMIN_TRA_FOLDER_ID=1xyz789ghi012jkl345
AI_GLOSSARY_SHEET_ID=1sheet123456789

# OpenAI
OPENAI_API_KEY=sk-proj-...

# Logiqs TPS
LOGIQS_API_KEY=your-api-key
LOGIQS_SECRET_TOKEN=your-secret-token
LOGIQS_INVOICE_API_URL=https://tps.logiqs.com/...
TPS_BASE_URL=https://tps.logiqs.com/publicapi/V3
SERVICE_ACCOUNT_LOGIQS_USERNAME=username
SERVICE_ACCOUNT_LOGIQS_PASSWORD=password
LOGIQS_RUN_AS_USER_ID=1483

# Application
DEBUG_MODE=false
```

