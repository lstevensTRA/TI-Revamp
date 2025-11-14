# PDF Generation

## Overview

The system generates PDF reports for various purposes using ReportLab.

**Library**: ReportLab (`reportlab`)

**Common Uses**:
- Case summary reports
- Income comparison reports
- Closing letters
- Client communications

---

## PDF Generation Functions

### 1. Generate PDF Letter

**Function**: `generate_pdf_letter()`

**File**: `backend/app/utils/pdf_utils.py:130`

**Purpose**: Generate a PDF letter based on case data and template.

**Parameters**:
- `case_data` - Case information from Logiqs (Dict)
- `letter_template` - Letter template data (Dict)
- `custom_content` - Optional custom content (str)

**Returns**: Base64 encoded PDF content (str)

**Structure**:
1. Letterhead ("Tax Resolution Associates")
2. Date
3. Client information (name, address)
4. Letter body (from template or custom)
5. Signature area

**Styles**:
- Custom title style
- Custom header style
- Custom normal style

---

### 2. Generate Case Summary PDF

**Function**: `generate_case_summary_pdf()`

**File**: `backend/app/utils/pdf_utils.py:266`

**Purpose**: Generate a PDF case summary report.

**Parameters**:
- `case_data` - Case information (Dict)
- `activities` - Optional list of case activities
- `resolution_details` - Optional resolution details (Dict)

**Returns**: Base64 encoded PDF content (str)

**Structure**:
1. Title ("Case Summary Report")
2. Case Information (table)
   - Case ID
   - Client Name
   - Case Status
3. Activities (if provided)
4. Resolution Details (if provided)
5. Summary statistics

**Tables**: Uses ReportLab Table for structured data

---

### 3. Generate Income Comparison PDF

**Function**: `generate_income_comparison_pdf()`

**File**: `backend/app/utils/pdf_utils.py:424`

**Purpose**: Generate a PDF income comparison report.

**Parameters**:
- `comparison_data` - Income comparison data (Dict)

**Returns**: Base64 encoded PDF content (str)

**Structure**:
1. Title ("Income Comparison Report")
2. Client Information (table)
   - Client Name
   - Annual Income
   - Employer
   - Case ID
3. Comparison data (year-by-year)
4. Charts/graphs (if applicable)

---

## PDF Text Extraction

### Extract Text from PDF

**Function**: `extract_text_from_pdf()`

**File**: `backend/app/utils/pdf_utils.py:75`

**Purpose**: Extract text from PDF bytes for processing.

**Parameters**:
- `pdf_bytes` - PDF file as bytes

**Returns**: `(text, extraction_method)` tuple

**Methods**:
1. PyPDF2 (primary)
2. pdfplumber (fallback)
3. OCR (if text extraction fails)

**Used For**: 
- Parsing tax transcripts
- Extracting data from PDFs
- Processing documents

---

### Extract Text with Method

**Function**: `extract_text_from_pdf_with_method()`

**File**: `backend/app/utils/pdf_utils.py:76`

**Purpose**: Extract text and return the method used.

**Returns**: `(text, method_name)` tuple

**Methods**:
- `"pypdf2"`
- `"pdfplumber"`
- `"ocr"` (if implemented)

---

## PDF Processing

### Convert PDF to Images

**Function**: `convert_from_bytes()`

**Library**: `pdf2image`

**Purpose**: Convert PDF pages to images for OCR or vision processing.

**Used In**: 
- OpenAI Vision API calls
- OCR processing
- Document analysis

**⚠️ PII/FTI Issue**: PDF images sent to OpenAI Vision API may contain PII/FTI

---

## PDF Structure

### Document Structure

**Page Size**: Letter (8.5" x 11")

**Margins**: Standard ReportLab margins

**Components**:
- Header/Letterhead
- Body content
- Tables
- Footer (optional)

### Styles

**Title Style**:
- Font size: 16-18pt
- Bold
- Centered
- Space after: 30pt

**Header Style**:
- Font size: 12-14pt
- Bold
- Space before/after: 12pt

**Normal Style**:
- Font size: 10pt
- Regular weight
- Space after: 6pt

---

## ReportLab Components Used

### Document Components

- `SimpleDocTemplate` - Main document template
- `Paragraph` - Text paragraphs
- `Table` - Data tables
- `Spacer` - Vertical spacing
- `PageBreak` - Page breaks

### Styles

- `getSampleStyleSheet()` - Base styles
- `ParagraphStyle` - Custom styles
- `TA_CENTER` - Text alignment constants

---

## Integration Points

### Endpoints Using PDF Generation

**Currently**: No endpoints directly use PDF generation functions

**Potential Uses**:
- Case summary exports
- Client reports
- Closing letters
- Income analysis reports

### Data Sources

- Case data from Logiqs
- Analysis results
- Tax data from sheets
- Client information

---

## Error Handling

**Pattern**:
```python
try:
    # Generate PDF
    buffer = io.BytesIO()
    doc = SimpleDocTemplate(buffer, pagesize=letter)
    # ... build PDF ...
    pdf_content = buffer.getvalue()
    return base64.b64encode(pdf_content).decode('utf-8')
except Exception as e:
    logger.error(f"Error generating PDF: {e}")
    raise
```

---

## Future Enhancements

1. **Template System**: External template files
2. **Custom Branding**: Configurable letterhead
3. **Charts/Graphs**: Add visualizations
4. **Multi-page Support**: Better handling of long documents
5. **Digital Signatures**: Add signature support

---

## Related Files

- `backend/app/utils/pdf_utils.py` - All PDF functions
- `backend/app/routes/analysis_routes.py` - Potential endpoint location
- `backend/app/routes/closing_letters_routes.py` - Closing letter endpoints (if any)

