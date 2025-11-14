-- Migration: Add extraction progress tracking
-- This allows detailed progress updates during extraction

-- ============================================================================
-- === EXTRACTION PROGRESS TABLE ==============================================
-- ============================================================================

CREATE TABLE IF NOT EXISTS extraction_progress (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    case_id TEXT NOT NULL, -- Case number (not UUID for easier querying)
    step TEXT NOT NULL, -- Current step (e.g., "extracting_wi", "saving_at")
    progress INTEGER NOT NULL DEFAULT 0, -- 0-100
    message TEXT NOT NULL, -- Human-readable message
    details JSONB, -- Additional details (saved counts, errors, etc.)
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    UNIQUE(case_id) -- One active progress per case
);

CREATE INDEX IF NOT EXISTS idx_extraction_progress_case_id ON extraction_progress(case_id);

-- Add trigger for updated_at
CREATE TRIGGER update_extraction_progress_updated_at
    BEFORE UPDATE ON extraction_progress
    FOR EACH ROW
    EXECUTE FUNCTION update_updated_at_column();

COMMENT ON TABLE extraction_progress IS 'Tracks detailed extraction progress for each case';
COMMENT ON COLUMN extraction_progress.case_id IS 'Case number (text) for easy querying';
COMMENT ON COLUMN extraction_progress.step IS 'Current extraction step';
COMMENT ON COLUMN extraction_progress.progress IS 'Progress percentage (0-100)';
COMMENT ON COLUMN extraction_progress.message IS 'Human-readable progress message';
COMMENT ON COLUMN extraction_progress.details IS 'Additional progress details (JSONB)';


