"""
Data transformation functions for Supabase migration.

All functions based on Data Transformations section in data-structures.md.
"""

from typing import Optional
import re
from datetime import datetime


def normalize_ssn(ssn: Optional[str]) -> Optional[str]:
    """
    From data-structures.md line 303-311: SSN Normalization
    
    Purpose: Normalize SSN format (remove dashes/spaces)
    Input: "123-45-6789" or "123 45 6789" or "123456789"
    Output: "123456789"
    
    Returns None if input is None or invalid.
    """
    if not ssn:
        return None
    
    # Remove all non-digit characters
    normalized = ''.join(filter(str.isdigit, str(ssn)))
    
    # Validate length (should be 9 digits)
    if len(normalized) == 9:
        return normalized
    
    return None


def normalize_currency_str(value: Optional[str]) -> Optional[str]:
    """
    From data-structures.md line 315-323: Currency Normalization
    
    Purpose: Normalize currency strings
    Input: "$1,000.00" or "1000" or "$1,000"
    Output: "$1,000.00" (normalized format)
    
    Returns None if input is None or invalid.
    """
    if not value:
        return None
    
    value = str(value).strip()
    
    # If already has $, return as-is (assuming it's formatted)
    if value.startswith('$'):
        return value
    
    # Try to parse as number and format
    try:
        # Remove commas and parse
        num_str = value.replace(',', '').replace('$', '')
        num = float(num_str)
        # Format with $ and 2 decimal places
        return f"${num:,.2f}"
    except (ValueError, AttributeError):
        # If can't parse, return original
        return value if value else None


def normalize_date_mdy(date_str: Optional[str]) -> Optional[str]:
    """
    From data-structures.md line 327-335: Date Normalization
    
    Purpose: Normalize dates to MM/DD/YYYY format
    Input: "2024-01-15" or "01/15/24" or "01/15/2024" or "01-15-2024"
    Output: "01/15/2024"
    
    Supported formats:
    - %m/%d/%Y - 01/15/2024
    - %m/%d/%y - 01/15/24
    - %Y-%m-%d - 2024-01-15
    - %Y/%m/%d - 2024/01/15
    - %m-%d-%Y - 01-15-2024
    
    Returns None if input is None or can't be parsed.
    """
    if not date_str:
        return None
    
    date_str = str(date_str).strip()
    
    # Try different date formats
    formats = [
        "%m/%d/%Y",
        "%m/%d/%y",
        "%Y-%m-%d",
        "%Y/%m/%d",
        "%m-%d-%Y"
    ]
    
    for fmt in formats:
        try:
            d = datetime.strptime(date_str, fmt)
            return f"{d.month:02d}/{d.day:02d}/{d.year}"
        except ValueError:
            continue
    
    # If no format matched, return original
    return date_str


def normalize_form_name(form_name: Optional[str]) -> Optional[str]:
    """
    Normalize form names for matching.
    
    Examples:
    - "Form W-2" → "W-2"
    - "1099-B" → "1099-B"
    - "Form 1099-MISC" → "1099-MISC"
    
    Returns None if input is None.
    """
    if not form_name:
        return None
    
    form_name = str(form_name).strip()
    
    # Remove "Form " prefix if present
    if form_name.upper().startswith("FORM "):
        form_name = form_name[5:].strip()
    
    return form_name


def normalize_service_name(service_name: Optional[str]) -> Optional[str]:
    """
    Normalize service names for matching.
    
    Process:
    - Lowercase
    - Remove extra whitespace
    - Trim
    
    Returns None if input is None.
    """
    if not service_name:
        return None
    
    # Normalize whitespace and lowercase
    normalized = re.sub(r"\s+", " ", str(service_name).strip().lower())
    return normalized if normalized else None


def prettify_title(title: Optional[str]) -> Optional[str]:
    """
    Format title strings for display.
    
    Process:
    - Capitalize words
    - Preserve all-caps words
    - Remove extra spaces
    
    Example: "tax consultation fee" → "Tax Consultation Fee"
    
    Returns None if input is None.
    """
    if not title:
        return None
    
    title = str(title).strip()
    
    # Remove extra spaces
    title = re.sub(r"\s+", " ", title)
    
    # Capitalize words (preserve all-caps)
    words = title.split()
    formatted_words = []
    for word in words:
        if word.isupper():
            formatted_words.append(word)
        else:
            formatted_words.append(word.capitalize())
    
    return " ".join(formatted_words)


def try_int(value: Optional[str]) -> Optional[int]:
    """
    Safely convert string to int.
    
    Handles:
    - String numbers: "123" → 123
    - Float strings: "123.45" → 123
    - None → None
    - Invalid → None
    
    Returns None if conversion fails.
    """
    if value is None:
        return None
    
    try:
        # Try to convert to float first (handles decimals), then int
        return int(float(str(value).strip()))
    except (ValueError, TypeError, AttributeError):
        return None


def parse_iso_date(date_str: Optional[str]) -> Optional[datetime]:
    """
    Parse ISO format date string to datetime.
    
    Handles:
    - "2024-01-15T17:00:00" → datetime
    - "2024-01-15T17:00:00Z" → datetime (with timezone)
    - "2024-01-15T17:00:00+00:00" → datetime (with timezone)
    
    Returns None if parsing fails.
    """
    if not date_str:
        return None
    
    date_str = str(date_str).strip()
    
    # Handle Z timezone indicator
    if date_str.endswith('Z'):
        date_str = date_str[:-1] + '+00:00'
    
    try:
        return datetime.fromisoformat(date_str)
    except (ValueError, AttributeError):
        return None


def format_currency_for_display(amount: Optional[float]) -> str:
    """
    Format numeric amount as currency string.
    
    Input: 1000.0 or 1000.50
    Output: "$1,000.00" or "$1,000.50"
    
    Returns "$0" if amount is None or invalid.
    """
    if amount is None:
        return "$0"
    
    try:
        return f"${float(amount):,.2f}"
    except (ValueError, TypeError):
        return "$0"

