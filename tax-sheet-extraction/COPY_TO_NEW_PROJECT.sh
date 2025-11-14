#!/bin/bash
# Script to copy web app transformation files to a new project

SOURCE_DIR="."
DEST_DIR="../tax-web-app"

# Create destination directory
mkdir -p "$DEST_DIR"

# Copy core web app files
echo "Copying core web app files..."
cp business_logic_extraction.py "$DEST_DIR/"
cp supabase-schema-modern.sql "$DEST_DIR/"
cp supabase-functions.sql "$DEST_DIR/"
cp api-endpoints-calculations.py "$DEST_DIR/"
cp validation-tests.py "$DEST_DIR/"
cp WEB_APP_TRANSFORMATION_COMPLETE.md "$DEST_DIR/"
cp WEB_APP_PROJECT_FILES.md "$DEST_DIR/"

# Copy reference files
echo "Copying reference files..."
cp macros.gs "$DEST_DIR/"
cp "AI Glossary.xlsx" "$DEST_DIR/" 2>/dev/null || echo "Warning: AI Glossary.xlsx not found"

# Create README for new project
cat > "$DEST_DIR/README.md" << 'README_EOF'
# Tax Web App Transformation

This project contains the modern web app transformation of the Google Sheets tax processing system.

## Files

- `business_logic_extraction.py` - All business logic and formulas
- `supabase-schema-modern.sql` - Modern relational database schema
- `supabase-functions.sql` - Database functions for calculations
- `api-endpoints-calculations.py` - FastAPI endpoints
- `validation-tests.py` - Calculation parity tests
- `WEB_APP_TRANSFORMATION_COMPLETE.md` - Complete documentation

## Reference Files

- `macros.gs` - Original macro automation logic
- `AI Glossary.xlsx` - Business rule definitions (needs extraction)

## Getting Started

1. Review `WEB_APP_TRANSFORMATION_COMPLETE.md` for full documentation
2. Extract data from `AI Glossary.xlsx` to populate business rule tables
3. Run `supabase-schema-modern.sql` to create the database schema
4. Run `supabase-functions.sql` to create database functions
5. Implement API endpoints from `api-endpoints-calculations.py`
6. Run validation tests from `validation-tests.py`
README_EOF

echo "✅ Files copied to $DEST_DIR"
echo ""
echo "Next steps:"
echo "1. Review WEB_APP_PROJECT_FILES.md for file descriptions"
echo "2. Extract AI Glossary.xlsx data to populate business rule tables"
echo "3. Review WEB_APP_TRANSFORMATION_COMPLETE.md for full documentation"
