"""
Populate Normalized V2 Schema Tables Directly from Logiqs Interview API Response

This module populates the normalized V2 tables (household_information, financial_accounts,
real_property_v2, vehicles_v2, monthly_expenses, income_sources, irs_standards) directly
from the interview API response, BEFORE data hits Excel.

This replaces the need to migrate from logiqs_raw_data table.
"""

import logging
from typing import Dict, Any, List, Optional
from decimal import Decimal
from datetime import datetime
from supabase import Client

logger = logging.getLogger(__name__)


def safe_get(data, *keys, default=None):
    """Safely extract nested dictionary values"""
    for key in keys:
        if isinstance(data, dict):
            data = data.get(key)
        else:
            return default
        if data is None:
            return default
    return data if data is not None else default


def safe_decimal(value, default=0):
    """Safely convert to Decimal"""
    try:
        if value is None or value == '':
            return default
        return Decimal(str(value))
    except (ValueError, TypeError):
        return default


def safe_date(value):
    """Safely convert to date"""
    if not value:
        return None
    try:
        if isinstance(value, str):
            for fmt in ['%Y-%m-%d', '%m/%d/%Y', '%m-%d-%Y']:
                try:
                    return datetime.strptime(value, fmt).date()
                except:
                    continue
        return None
    except:
        return None


def safe_int(value, default=0):
    """Safely convert to integer"""
    try:
        if value is None or value == '':
            return default
        return int(float(value))
    except (ValueError, TypeError):
        return default


async def populate_household_information(
    supabase: Client,
    case_uuid: str,
    interview_data: Dict[str, Any]
) -> bool:
    """Populate household_information table from interview data"""
    try:
        employment = interview_data.get('employment', {})
        expenses = interview_data.get('expenses', {})
        
        # Calculate household size
        total_members = safe_int(safe_get(employment, 'clientHouseMembers'), default=1)
        under_65 = safe_int(safe_get(expenses, 'familySize', 'under65'), default=0)
        over_65 = safe_int(safe_get(expenses, 'familySize', 'over65'), default=0)
        
        payload = {
            'case_id': case_uuid,
            'total_household_members': total_members,
            'members_under_65': under_65,
            'members_over_65': over_65,
            'taxpayer_next_tax_return': safe_get(employment, 'clientNextTaxReturn'),
            'taxpayer_spouse_claim': safe_get(employment, 'clientSpouseClaim'),
            'spouse_next_tax_return': safe_get(employment, 'spouseNextTaxReturn'),
            'spouse_spouse_claim': safe_get(employment, 'spouseSpouseClaim'),
            'taxpayer_length_of_residency': safe_get(employment, 'clientLengthofresidency'),
            'taxpayer_occupancy_status': safe_get(employment, 'clientOccupancyStatus'),
            'spouse_length_of_residency': safe_get(employment, 'spouseLengthofresidency'),
            'spouse_occupancy_status': safe_get(employment, 'spouseOccupancyStatus'),
            'state': safe_get(expenses, 'location', 'state'),
            'county': safe_get(expenses, 'location', 'county'),
            'excel_reference_map': {
                'b10': 'total_household_members',
                'b50': 'members_under_65',
                'b51': 'members_over_65',
                'b11': 'taxpayer_next_tax_return',
                'b12': 'taxpayer_spouse_claim',
                'b52': 'state',
                'b53': 'county'
            }
        }
        
        # Upsert household information
        existing = supabase.table('household_information').select('id').eq('case_id', case_uuid).execute()
        if existing.data:
            supabase.table('household_information').update(payload).eq('case_id', case_uuid).execute()
        else:
            supabase.table('household_information').insert(payload).execute()
        
        logger.info(f"Populated household_information for case {case_uuid}")
        return True
    except Exception as e:
        logger.error(f"Error populating household_information: {e}", exc_info=True)
        return False


async def populate_financial_accounts(
    supabase: Client,
    case_uuid: str,
    interview_data: Dict[str, Any]
) -> int:
    """Populate financial_accounts table from interview data"""
    try:
        assets = interview_data.get('assets', {})
        bank_accounts = safe_get(assets, 'bankAccounts', 'accountsGrid', default=[])
        
        if not bank_accounts:
            return 0
        
        # Delete existing accounts for this case
        supabase.table('financial_accounts').delete().eq('case_id', case_uuid).execute()
        
        accounts_inserted = 0
        for idx, account in enumerate(bank_accounts):
            payload = {
                'case_id': case_uuid,
                'account_type': safe_get(account, 'type', default='other').lower(),
                'institution_name': safe_get(account, 'fullName'),
                'account_holder_name': safe_get(account, 'fullName'),
                'current_balance': safe_decimal(safe_get(account, 'balance')),
                'as_of_date': datetime.now().date(),
                'is_joint': False,  # Could be determined from account data if available
                'is_primary': idx == 0
            }
            
            supabase.table('financial_accounts').insert(payload).execute()
            accounts_inserted += 1
        
        logger.info(f"Populated {accounts_inserted} financial_accounts for case {case_uuid}")
        return accounts_inserted
    except Exception as e:
        logger.error(f"Error populating financial_accounts: {e}", exc_info=True)
        return 0


async def populate_real_property_v2(
    supabase: Client,
    case_uuid: str,
    interview_data: Dict[str, Any]
) -> int:
    """Populate real_property_v2 table from interview data"""
    try:
        assets = interview_data.get('assets', {})
        properties = safe_get(assets, 'realProperty', 'propertyGrid', default=[])
        
        if not properties:
            return 0
        
        # Delete existing properties for this case
        supabase.table('real_property_v2').delete().eq('case_id', case_uuid).execute()
        
        properties_inserted = 0
        for idx, property_data in enumerate(properties):
            # Determine property type (first one is usually primary residence)
            property_type = 'primary_residence' if idx == 0 else 'rental'
            
            payload = {
                'case_id': case_uuid,
                'property_type': property_type,
                'address': safe_get(property_data, 'propertyAddress', default=''),
                'current_market_value': safe_decimal(safe_get(property_data, 'currentValue')),
                'purchase_date': safe_date(safe_get(property_data, 'purchasedDate')),
                'purchase_price': safe_decimal(safe_get(property_data, 'purchasedPrice')),
                'mortgage_balance': safe_decimal(safe_get(property_data, 'loanBalance')),
                'monthly_payment': safe_decimal(safe_get(property_data, 'monthlyPayment')),
                'final_payment_date': safe_date(safe_get(property_data, 'finalPaymentDate'))
            }
            
            supabase.table('real_property_v2').insert(payload).execute()
            properties_inserted += 1
        
        logger.info(f"Populated {properties_inserted} real_property_v2 records for case {case_uuid}")
        return properties_inserted
    except Exception as e:
        logger.error(f"Error populating real_property_v2: {e}", exc_info=True)
        return 0


async def populate_vehicles_v2(
    supabase: Client,
    case_uuid: str,
    interview_data: Dict[str, Any]
) -> int:
    """Populate vehicles_v2 table from interview data"""
    try:
        assets = interview_data.get('assets', {})
        vehicles = safe_get(assets, 'vehicles', 'vehiclesGrid', default=[])
        
        if not vehicles:
            return 0
        
        # Delete existing vehicles for this case
        supabase.table('vehicles_v2').delete().eq('case_id', case_uuid).execute()
        
        vehicles_inserted = 0
        for vehicle_data in vehicles:
            # Determine vehicle type from make/model if possible
            make = safe_get(vehicle_data, 'make', default='').lower()
            vehicle_type = 'car'  # default
            if 'truck' in make or 'pickup' in make:
                vehicle_type = 'truck'
            elif 'motorcycle' in make:
                vehicle_type = 'motorcycle'
            elif 'rv' in make or 'motorhome' in make:
                vehicle_type = 'rv'
            
            payload = {
                'case_id': case_uuid,
                'vehicle_type': vehicle_type,
                'year': safe_int(safe_get(vehicle_data, 'year')),
                'make': safe_get(vehicle_data, 'make'),
                'model': safe_get(vehicle_data, 'model'),
                'current_value': safe_decimal(safe_get(vehicle_data, 'currentValue')),
                'mileage': safe_int(safe_get(vehicle_data, 'mileage')),
                'loan_balance': safe_decimal(safe_get(vehicle_data, 'loanBalance')),
                'monthly_payment': safe_decimal(safe_get(vehicle_data, 'monthlyPayment')),
                'final_payment_date': safe_date(safe_get(vehicle_data, 'finalPaymentDate')),
                'primary_use': 'personal'  # Default, could be determined from data
            }
            
            supabase.table('vehicles_v2').insert(payload).execute()
            vehicles_inserted += 1
        
        logger.info(f"Populated {vehicles_inserted} vehicles_v2 records for case {case_uuid}")
        return vehicles_inserted
    except Exception as e:
        logger.error(f"Error populating vehicles_v2: {e}", exc_info=True)
        return 0


async def populate_monthly_expenses(
    supabase: Client,
    case_uuid: str,
    interview_data: Dict[str, Any]
) -> int:
    """Populate monthly_expenses table from interview data"""
    try:
        expenses = interview_data.get('expenses', {})
        raw_data = interview_data.get('raw_data', {})
        
        # Delete existing expenses for this case
        supabase.table('monthly_expenses').delete().eq('case_id', case_uuid).execute()
        
        expenses_inserted = 0
        
        # Food/Clothing/Misc expenses
        food_clothing = safe_get(expenses, 'foodClothingMisc', default={})
        expense_mappings = [
            ('food', safe_get(food_clothing, 'food')),
            ('housekeeping', safe_get(food_clothing, 'housekeeping')),
            ('apparel', safe_get(food_clothing, 'apparel')),
            ('personal_care', safe_get(food_clothing, 'personalCare')),
            ('misc', safe_get(food_clothing, 'misc')),
        ]
        
        for category, amount in expense_mappings:
            if amount is not None:
                payload = {
                    'case_id': case_uuid,
                    'expense_category': category,
                    'amount': safe_decimal(amount),
                    'frequency': 'monthly',
                    'is_irs_standard': False,
                    'use_irs_standard': False
                }
                supabase.table('monthly_expenses').insert(payload).execute()
                expenses_inserted += 1
        
        # Housing expenses
        housing = safe_get(expenses, 'housing', default={})
        housing_mappings = [
            ('housing', 'mortgage_1', safe_get(housing, 'mortgageLien1')),
            ('housing', 'mortgage_2', safe_get(housing, 'mortgageLien2')),
            ('housing', 'rent', safe_get(housing, 'rent')),
            ('housing', 'insurance', safe_get(housing, 'insurance')),
            ('housing', 'property_tax', safe_get(housing, 'propertyTax')),
        ]
        
        for category, subcategory, amount in housing_mappings:
            if amount is not None:
                payload = {
                    'case_id': case_uuid,
                    'expense_category': 'housing',
                    'expense_subcategory': subcategory,
                    'amount': safe_decimal(amount),
                    'frequency': 'monthly',
                    'is_irs_standard': False,
                    'use_irs_standard': False
                }
                supabase.table('monthly_expenses').insert(payload).execute()
                expenses_inserted += 1
        
        # Utilities
        utilities = safe_get(housing, 'utilities', default={})
        utility_mappings = [
            ('utilities', 'gas', safe_get(utilities, 'gas')),
            ('utilities', 'electricity', safe_get(utilities, 'electricity')),
            ('utilities', 'water', safe_get(utilities, 'water')),
            ('utilities', 'sewer', safe_get(utilities, 'sewer')),
            ('utilities', 'cable', safe_get(utilities, 'cable')),
            ('utilities', 'trash', safe_get(utilities, 'trash')),
            ('utilities', 'phone', safe_get(utilities, 'phone')),
        ]
        
        for category, subcategory, amount in utility_mappings:
            if amount is not None:
                payload = {
                    'case_id': case_uuid,
                    'expense_category': 'utilities',
                    'expense_subcategory': subcategory,
                    'amount': safe_decimal(amount),
                    'frequency': 'monthly',
                    'is_irs_standard': False,
                    'use_irs_standard': False
                }
                supabase.table('monthly_expenses').insert(payload).execute()
                expenses_inserted += 1
        
        # Healthcare
        healthcare = safe_get(expenses, 'healthcare', default={})
        healthcare_mappings = [
            ('healthcare', 'insurance', safe_get(healthcare, 'healthInsurance')),
            ('healthcare', 'prescriptions', safe_get(healthcare, 'prescriptions')),
            ('healthcare', 'copays', safe_get(healthcare, 'copays')),
        ]
        
        for category, subcategory, amount in healthcare_mappings:
            if amount is not None:
                payload = {
                    'case_id': case_uuid,
                    'expense_category': 'healthcare',
                    'expense_subcategory': subcategory,
                    'amount': safe_decimal(amount),
                    'frequency': 'monthly',
                    'is_irs_standard': False,
                    'use_irs_standard': False
                }
                supabase.table('monthly_expenses').insert(payload).execute()
                expenses_inserted += 1
        
        # Transportation
        transportation = safe_get(expenses, 'transportation', default={})
        if safe_get(transportation, 'autoPayment1'):
            payload = {
                'case_id': case_uuid,
                'expense_category': 'transportation',
                'expense_subcategory': 'auto_payment_1',
                'amount': safe_decimal(safe_get(transportation, 'autoPayment1')),
                'frequency': 'monthly',
                'is_irs_standard': False,
                'use_irs_standard': False
            }
            supabase.table('monthly_expenses').insert(payload).execute()
            expenses_inserted += 1
        
        if safe_get(transportation, 'autoPayment2'):
            payload = {
                'case_id': case_uuid,
                'expense_category': 'transportation',
                'expense_subcategory': 'auto_payment_2',
                'amount': safe_decimal(safe_get(transportation, 'autoPayment2')),
                'frequency': 'monthly',
                'is_irs_standard': False,
                'use_irs_standard': False
            }
            supabase.table('monthly_expenses').insert(payload).execute()
            expenses_inserted += 1
        
        if safe_get(transportation, 'autoInsurance'):
            payload = {
                'case_id': case_uuid,
                'expense_category': 'transportation',
                'expense_subcategory': 'auto_insurance',
                'amount': safe_decimal(safe_get(transportation, 'autoInsurance')),
                'frequency': 'monthly',
                'is_irs_standard': False,
                'use_irs_standard': False
            }
            supabase.table('monthly_expenses').insert(payload).execute()
            expenses_inserted += 1
        
        # Taxes
        if safe_get(expenses, 'taxes'):
            payload = {
                'case_id': case_uuid,
                'expense_category': 'taxes',
                'amount': safe_decimal(safe_get(expenses, 'taxes')),
                'frequency': 'monthly',
                'is_irs_standard': False,
                'use_irs_standard': False
            }
            supabase.table('monthly_expenses').insert(payload).execute()
            expenses_inserted += 1
        
        # Other expenses from raw_data
        other_expense_mappings = [
            ('court_payments', safe_get(raw_data, 'ExpenseCourtPayments')),
            ('child_care', safe_get(raw_data, 'ExpenseChildCare')),
            ('insurance', 'whole_life', safe_get(raw_data, 'ExpenseWholeLifeInsurance')),
            ('insurance', 'term_life', safe_get(raw_data, 'ExpenseTermLifeInsurance')),
        ]
        
        for category, *rest in other_expense_mappings:
            if len(rest) == 1:
                amount = rest[0]
                subcategory = None
            else:
                subcategory, amount = rest
            
            if amount is not None:
                payload = {
                    'case_id': case_uuid,
                    'expense_category': category,
                    'expense_subcategory': subcategory,
                    'amount': safe_decimal(amount),
                    'frequency': 'monthly',
                    'is_irs_standard': False,
                    'use_irs_standard': False
                }
                supabase.table('monthly_expenses').insert(payload).execute()
                expenses_inserted += 1
        
        logger.info(f"Populated {expenses_inserted} monthly_expenses records for case {case_uuid}")
        return expenses_inserted
    except Exception as e:
        logger.error(f"Error populating monthly_expenses: {e}", exc_info=True)
        return 0


async def populate_income_sources(
    supabase: Client,
    case_uuid: str,
    interview_data: Dict[str, Any]
) -> int:
    """Populate income_sources table from interview data"""
    try:
        income = interview_data.get('income', {})
        raw_data = interview_data.get('raw_data', {})
        
        # Delete existing income sources for this case
        supabase.table('income_sources').delete().eq('case_id', case_uuid).execute()
        
        income_inserted = 0
        
        # Taxpayer income
        taxpayer_income = safe_get(income, 'taxpayerIncome', default={})
        taxpayer_mappings = [
            ('wages', safe_get(taxpayer_income, 'wages')),
            ('social_security', safe_get(taxpayer_income, 'socialSecurity')),
            ('pension', safe_get(taxpayer_income, 'pension')),
        ]
        
        for income_type, amount in taxpayer_mappings:
            if amount is not None:
                payload = {
                    'case_id': case_uuid,
                    'person_type': 'taxpayer',
                    'income_type': income_type,
                    'amount': safe_decimal(amount),
                    'frequency': 'annual'
                }
                supabase.table('income_sources').insert(payload).execute()
                income_inserted += 1
        
        # Spouse income
        spouse_income = safe_get(income, 'spouseIncome', default={})
        spouse_mappings = [
            ('wages', safe_get(spouse_income, 'wages')),
            ('social_security', safe_get(spouse_income, 'socialSecurity')),
            ('pension', safe_get(spouse_income, 'pension')),
        ]
        
        for income_type, amount in spouse_mappings:
            if amount is not None:
                payload = {
                    'case_id': case_uuid,
                    'person_type': 'spouse',
                    'income_type': income_type,
                    'amount': safe_decimal(amount),
                    'frequency': 'annual'
                }
                supabase.table('income_sources').insert(payload).execute()
                income_inserted += 1
        
        # Other income
        other_income = safe_get(income, 'otherIncome', default={})
        other_mappings = [
            ('dividends_interest', safe_get(other_income, 'dividendsInterest')),
            ('rental_gross', safe_get(other_income, 'rentalGross')),
            ('rental_expenses', safe_get(other_income, 'rentalExpenses')),
            ('distributions', safe_get(other_income, 'distributions')),
            ('alimony', safe_get(other_income, 'alimony')),
            ('child_support', safe_get(other_income, 'childSupport')),
            ('other', safe_get(other_income, 'other')),
        ]
        
        for income_type, amount in other_mappings:
            if amount is not None:
                payload = {
                    'case_id': case_uuid,
                    'person_type': 'joint',
                    'income_type': income_type,
                    'amount': safe_decimal(amount),
                    'frequency': 'annual'
                }
                supabase.table('income_sources').insert(payload).execute()
                income_inserted += 1
        
        # Additional income
        if safe_get(raw_data, 'IncomeAdditional1'):
            payload = {
                'case_id': case_uuid,
                'person_type': 'other',
                'income_type': 'additional_1',
                'amount': safe_decimal(safe_get(raw_data, 'IncomeAdditional1')),
                'frequency': 'annual'
            }
            supabase.table('income_sources').insert(payload).execute()
            income_inserted += 1
        
        if safe_get(raw_data, 'IncomeAdditional2'):
            payload = {
                'case_id': case_uuid,
                'person_type': 'other',
                'income_type': 'additional_2',
                'amount': safe_decimal(safe_get(raw_data, 'IncomeAdditional2')),
                'frequency': 'annual'
            }
            supabase.table('income_sources').insert(payload).execute()
            income_inserted += 1
        
        logger.info(f"Populated {income_inserted} income_sources records for case {case_uuid}")
        return income_inserted
    except Exception as e:
        logger.error(f"Error populating income_sources: {e}", exc_info=True)
        return 0


async def populate_irs_standards(
    supabase: Client,
    case_uuid: str,
    interview_data: Dict[str, Any]
) -> bool:
    """Populate irs_standards table from interview data"""
    try:
        result = interview_data.get('Result', {})
        expenses = interview_data.get('expenses', {})
        household_info = interview_data.get('household', {})
        
        # Calculate household size
        household_size = safe_int(safe_get(expenses, 'familySize', 'under65'), default=0) + \
                         safe_int(safe_get(expenses, 'familySize', 'over65'), default=0)
        if household_size == 0:
            household_size = 1  # Default to 1 if not specified
        
        payload = {
            'case_id': case_uuid,
            'household_size': household_size,
            'state': safe_get(expenses, 'location', 'state'),
            'county': safe_get(expenses, 'location', 'county'),
            'food_standard': safe_decimal(safe_get(result, 'Food')),
            'housekeeping_standard': safe_decimal(safe_get(result, 'Housekeeping')),
            'apparel_standard': safe_decimal(safe_get(result, 'Apparel')),
            'personal_care_standard': safe_decimal(safe_get(result, 'PersonalCare')),
            'misc_standard': safe_decimal(safe_get(result, 'Misc')),
            'public_transportation_standard': safe_decimal(safe_get(result, 'PublicTrans')),
            'health_out_of_pocket_standard': safe_decimal(safe_get(result, 'HealthOutOfPocket')),
            # Note: housing_standard, operating_cost_car, ownership_cost_car_one, ownership_cost_car_two
            # would need to come from IRS standards API or lookup table
        }
        
        # Upsert IRS standards
        existing = supabase.table('irs_standards').select('id').eq('case_id', case_uuid).execute()
        if existing.data:
            supabase.table('irs_standards').update(payload).eq('case_id', case_uuid).execute()
        else:
            supabase.table('irs_standards').insert(payload).execute()
        
        logger.info(f"Populated irs_standards for case {case_uuid}")
        return True
    except Exception as e:
        logger.error(f"Error populating irs_standards: {e}", exc_info=True)
        return False


async def populate_all_v2_tables(
    supabase: Client,
    case_uuid: str,
    interview_data: Dict[str, Any]
) -> Dict[str, Any]:
    """
    Populate all normalized V2 tables from interview API response
    
    This is the main entry point that populates:
    - household_information
    - financial_accounts
    - real_property_v2
    - vehicles_v2
    - monthly_expenses
    - income_sources
    - irs_standards
    """
    results = {
        'household_information': False,
        'financial_accounts': 0,
        'real_property_v2': 0,
        'vehicles_v2': 0,
        'monthly_expenses': 0,
        'income_sources': 0,
        'irs_standards': False
    }
    
    try:
        results['household_information'] = await populate_household_information(
            supabase, case_uuid, interview_data
        )
        
        results['financial_accounts'] = await populate_financial_accounts(
            supabase, case_uuid, interview_data
        )
        
        results['real_property_v2'] = await populate_real_property_v2(
            supabase, case_uuid, interview_data
        )
        
        results['vehicles_v2'] = await populate_vehicles_v2(
            supabase, case_uuid, interview_data
        )
        
        results['monthly_expenses'] = await populate_monthly_expenses(
            supabase, case_uuid, interview_data
        )
        
        results['income_sources'] = await populate_income_sources(
            supabase, case_uuid, interview_data
        )
        
        results['irs_standards'] = await populate_irs_standards(
            supabase, case_uuid, interview_data
        )
        
        logger.info(f"Successfully populated all V2 tables for case {case_uuid}: {results}")
        return results
        
    except Exception as e:
        logger.error(f"Error populating V2 tables: {e}", exc_info=True)
        return results

