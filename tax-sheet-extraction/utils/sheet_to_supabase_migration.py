"""
Migration utilities for converting backend data structures to Supabase records.

All functions use EXACT field names from data-structures.md to ensure compatibility.
"""

from typing import Dict, List, Any, Optional
import json
from datetime import datetime

# Import the exact data structures from our backend
# Note: These imports assume the backend code is available
# from app.utils.logiqs_fill import SheetData
# from app.models.response_models import WIAnalysisResponse, ATRecord, WIFormData, TRTRecord


def migrate_sheet_data(sheet_data: Dict[str, Any]) -> Dict[str, Any]:
    """
    Converts SheetData dataclass to Supabase record.
    
    Using exact fields from data-structures.md line 10-31:
    - ti_rep: Optional[str] from line 21
    - tax_liability: Optional[str] from line 22
    - total_assigned_fees: Optional[str] from line 23
    - upsale_pricing_agent_name: Optional[str] from line 24
    - upsale_complete_date: Optional[str] from line 25
    - complexity_score: Optional[str] from line 26
    - assigned_so_name: Optional[str] from line 27
    - so2_name: Optional[str] from line 28
    - has_tasks: bool from line 30
    
    Note: services_rows (line 29) needs separate table - use migrate_sheet_data_services()
    """
    return {
        'ti_rep': sheet_data.get('ti_rep'),
        'tax_liability': sheet_data.get('tax_liability'),
        'total_assigned_fees': sheet_data.get('total_assigned_fees'),
        'upsale_pricing_agent_name': sheet_data.get('upsale_pricing_agent_name'),
        'upsale_complete_date': sheet_data.get('upsale_complete_date'),
        'complexity_score': sheet_data.get('complexity_score'),
        'assigned_so_name': sheet_data.get('assigned_so_name'),
        'so2_name': sheet_data.get('so2_name'),
        'has_tasks': sheet_data.get('has_tasks', False)
    }


def migrate_sheet_data_services(sheet_data_id: str, services_rows: List[tuple]) -> List[Dict[str, Any]]:
    """
    Converts services_rows from SheetData to Supabase records.
    
    From data-structures.md line 29:
    services_rows: List[Tuple[str, str, bool]]  # (left, right, selected)
    
    Returns list of dicts for batch insert into sheet_data_services table.
    """
    return [
        {
            'sheet_data_id': sheet_data_id,
            'left_value': row[0],
            'right_value': row[1],
            'selected': row[2] if len(row) > 2 else False
        }
        for row in services_rows
    ]


def migrate_at_record(at_data: Dict[str, Any]) -> Dict[str, Any]:
    """
    Converts AT Record structure to Supabase record.
    
    Based on structure at data-structures.md line 107-126:
    - tax_year: str from line 114
    - owner: str from line 115 ("E" or "P")
    - source_file: str from line 116
    - filing_status: str from line 117
    - adjusted_gross_income: float from line 118
    - taxable_income: float from line 119
    - tax_per_return: float from line 120
    - account_balance: float from line 121
    - accrued_interest: float from line 122
    - accrued_penalty: float from line 123
    
    Note: transactions (line 124) needs separate function - use migrate_at_transactions()
    """
    return {
        'tax_year': at_data.get('tax_year'),
        'owner': at_data.get('owner'),
        'source_file': at_data.get('source_file'),
        'filing_status': at_data.get('filing_status'),
        'adjusted_gross_income': at_data.get('adjusted_gross_income'),
        'taxable_income': at_data.get('taxable_income'),
        'tax_per_return': at_data.get('tax_per_return'),
        'account_balance': at_data.get('account_balance'),
        'accrued_interest': at_data.get('accrued_interest'),
        'accrued_penalty': at_data.get('accrued_penalty')
    }


def migrate_at_transactions(at_record_id: str, transactions: List[Dict[str, Any]]) -> List[Dict[str, Any]]:
    """
    Converts AT transactions list to Supabase records.
    
    From data-structures.md line 124:
    transactions: List[Dict]  # Code, Explanation, Date, Data
    
    Returns list of dicts for batch insert into at_transactions table.
    """
    return [
        {
            'at_record_id': at_record_id,
            'code': trans.get('Code'),
            'explanation': trans.get('Explanation'),
            'date': trans.get('Date'),
            'data': trans.get('Data')
        }
        for trans in transactions
    ]


def migrate_wi_form(wi_data: Dict[str, Any]) -> Dict[str, Any]:
    """
    Converts WI Form structure to Supabase record.
    
    Based on structure at data-structures.md line 130-156:
    - Year: str from line 137
    - Form: str from line 138
    - Category: str from line 139
    - Issuer: nested object from line 140-143 (flattened)
    - Recipient: nested object from line 145-148 (flattened)
    - Fields: Dict[str, Any] from line 150 (stored as JSONB)
    - Income: float from line 151
    - Withholding: float from line 152
    - filing_status: str from line 153
    - combined_income: float from line 154
    """
    # Extract nested Issuer and Recipient objects
    issuer = wi_data.get('Issuer', {})
    recipient = wi_data.get('Recipient', {})
    
    return {
        'year': wi_data.get('Year'),
        'form_type': wi_data.get('Form'),
        'category': wi_data.get('Category'),
        'issuer_id': issuer.get('ID') if isinstance(issuer, dict) else None,
        'issuer_name': issuer.get('Name') if isinstance(issuer, dict) else None,
        'issuer_address': issuer.get('Address') if isinstance(issuer, dict) else None,
        'recipient_id': recipient.get('ID') if isinstance(recipient, dict) else None,
        'recipient_name': recipient.get('Name') if isinstance(recipient, dict) else None,
        'recipient_address': recipient.get('Address') if isinstance(recipient, dict) else None,
        'fields': json.dumps(wi_data.get('Fields', {})) if wi_data.get('Fields') else None,  # JSONB field
        'income': wi_data.get('Income'),
        'withholding': wi_data.get('Withholding'),
        'filing_status': wi_data.get('filing_status'),
        'combined_income': wi_data.get('combined_income')
    }


def migrate_trt_record(trt_data: Dict[str, Any]) -> Dict[str, Any]:
    """
    Converts TRT Record structure to Supabase record.
    
    Based on structure at data-structures.md line 160-177:
    - Response Date: str from line 167
    - Form Number: str from line 168
    - Tax Period Ending: str from line 169
    - Primary SSN: str from line 170
    - Spouse SSN: str from line 171
    - Type: str from line 172
    - Category: str from line 173
    - Sub Category: str from line 174
    - Data: str from line 175
    """
    return {
        'response_date': trt_data.get('Response Date'),
        'form_number': trt_data.get('Form Number'),
        'tax_period_ending': trt_data.get('Tax Period Ending'),
        'primary_ssn': trt_data.get('Primary SSN'),
        'spouse_ssn': trt_data.get('Spouse SSN'),
        'type': trt_data.get('Type'),
        'category': trt_data.get('Category'),
        'sub_category': trt_data.get('Sub Category'),
        'data': trt_data.get('Data')
    }


def migrate_tax_projection_row(projection_data: Dict[str, Any]) -> Dict[str, Any]:
    """
    Converts Tax Projection Row structure to Supabase record.
    
    Based on structure at data-structures.md line 181-197:
    - Tax Period: str from line 188
    - TP Income: float from line 189
    - TP Withholding: float from line 190
    - Spouse Income: float from line 191
    - Spouse Withholding: float from line 192
    - Combined Income: float from line 193
    - Combined Withholding: float from line 194
    - Projected Tax: float from line 195
    """
    return {
        'tax_period': projection_data.get('Tax Period'),
        'tp_income': projection_data.get('TP Income'),
        'tp_withholding': projection_data.get('TP Withholding'),
        'spouse_income': projection_data.get('Spouse Income'),
        'spouse_withholding': projection_data.get('Spouse Withholding'),
        'combined_income': projection_data.get('Combined Income'),
        'combined_withholding': projection_data.get('Combined Withholding'),
        'projected_tax': projection_data.get('Projected Tax')
    }


def migrate_updatecase_payload(updatecase_data: Dict[str, Any]) -> Dict[str, Any]:
    """
    Converts UpdateCase Payload structure to Supabase record.
    
    Based on structure at data-structures.md line 203-224:
    - CaseID: int from line 208
    - ServiceID: int from line 209
    - ServiceID1-6: int from line 210-212 (optional)
    - UDF fields from line 213-221
    """
    udf = updatecase_data.get('UDF', [{}])
    udf_dict = udf[0] if isinstance(udf, list) and len(udf) > 0 else {}
    
    return {
        'case_id': updatecase_data.get('CaseID'),
        'service_id': updatecase_data.get('ServiceID'),
        'service_id1': updatecase_data.get('ServiceID1'),
        'service_id2': updatecase_data.get('ServiceID2'),
        'service_id3': updatecase_data.get('ServiceID3'),
        'service_id4': updatecase_data.get('ServiceID4'),
        'service_id5': updatecase_data.get('ServiceID5'),
        'service_id6': updatecase_data.get('ServiceID6'),
        'udf13': udf_dict.get('udf13'),  # TI Rep
        'udf28': udf_dict.get('udf28'),  # Upsale Complete Date
        'udf29': udf_dict.get('udf29'),  # Tax Liability
        'udf53': udf_dict.get('udf53'),  # Assigned SO
        'udf73': udf_dict.get('udf73'),  # Upsale Pricing Agent
        'udf91': udf_dict.get('udf91')   # Complexity Score
    }


def migrate_task_payload(task_data: Dict[str, Any]) -> tuple[Dict[str, Any], List[Dict[str, Any]]]:
    """
    Converts Task Payload structure to Supabase records.
    
    Based on structure at data-structures.md line 226-239:
    - CaseID: int from line 231
    - Subject: str from line 232
    - TaskType: int from line 233
    - DueDate: str from line 234 (ISO format)
    - Reminder: str from line 235 (ISO format)
    - UserID: List[int] from line 236 (separate table)
    - Comments: str from line 237
    
    Returns: (task_record, task_users_list)
    """
    # Parse ISO date strings to timestamps
    due_date = None
    reminder = None
    
    if task_data.get('DueDate'):
        try:
            due_date = datetime.fromisoformat(task_data['DueDate'].replace('Z', '+00:00'))
        except (ValueError, AttributeError):
            pass
    
    if task_data.get('Reminder'):
        try:
            reminder = datetime.fromisoformat(task_data['Reminder'].replace('Z', '+00:00'))
        except (ValueError, AttributeError):
            pass
    
    task_record = {
        'case_id': task_data.get('CaseID'),
        'subject': task_data.get('Subject'),
        'task_type': task_data.get('TaskType'),
        'due_date': due_date,
        'reminder': reminder,
        'comments': task_data.get('Comments')
    }
    
    # User IDs need separate table
    user_ids = task_data.get('UserID', [])
    task_users = [
        {'user_id': user_id}
        for user_id in user_ids if isinstance(user_id, int)
    ]
    
    return task_record, task_users


def migrate_wi_analysis_response(wi_analysis: Dict[str, Any]) -> tuple[Dict[str, Any], List[Dict[str, Any]]]:
    """
    Converts WIAnalysisResponse structure to Supabase records.
    
    Based on structure at data-structures.md line 37-63:
    - case_id: str from line 44
    - years_analyzed: List[str] from line 45
    - summary.total_years: int from line 47
    - summary.total_forms: int from line 48
    - summary.by_year: Dict from line 49-59 (separate table)
    
    Returns: (summary_record, year_summary_list)
    """
    summary = wi_analysis.get('summary', {})
    by_year = summary.get('by_year', {})
    
    summary_record = {
        'total_years': summary.get('total_years'),
        'total_forms': summary.get('total_forms'),
        'years_analyzed': wi_analysis.get('years_analyzed', [])
    }
    
    year_summaries = []
    for year, year_data in by_year.items():
        year_summaries.append({
            'year': year,
            'total_income': year_data.get('total_income'),
            'estimated_agi': year_data.get('estimated_agi'),
            'number_of_forms': year_data.get('number_of_forms'),
            'se_income': year_data.get('se_income'),
            'se_withholding': year_data.get('se_withholding'),
            'nonse_income': year_data.get('nonse_income'),
            'nonse_withholding': year_data.get('nonse_withholding')
        })
    
    return summary_record, year_summaries

