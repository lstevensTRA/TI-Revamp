/** @OnlyCurrentDoc */

function Blurb() {
  var spreadsheet = SpreadsheetApp.getActive();
  spreadsheet.getRange('J53:S57').activate();
  spreadsheet.getRange('U53').copyTo(spreadsheet.getActiveRange(), SpreadsheetApp.CopyPasteType.PASTE_VALUES, false);
};

function UntitledMacro() {
  var spreadsheet = SpreadsheetApp.getActive();
  spreadsheet.getRange('J53:S57').activate();
  spreadsheet.getRange('U52').copyTo(spreadsheet.getActiveRange(), SpreadsheetApp.CopyPasteType.PASTE_VALUES, false);
};

function UntitledMacro1() {
  var spreadsheet = SpreadsheetApp.getActive();
  spreadsheet.getRange('J53:S57').activate();
  spreadsheet.getRange('U150').copyTo(spreadsheet.getActiveRange(), SpreadsheetApp.CopyPasteType.PASTE_VALUES, false);
};

function Blurbs() {
  var spreadsheet = SpreadsheetApp.getActive();
  spreadsheet.getRange('J53:S63').activate();
  spreadsheet.getRange('U150').copyTo(spreadsheet.getActiveRange(), SpreadsheetApp.CopyPasteType.PASTE_VALUES, false);
};

function ProjectedBalance() {
  var spreadsheet = SpreadsheetApp.getActive();
  spreadsheet.getRange('J9').activate();
  spreadsheet.getCurrentCell().setFormula('=iferror(if(B9>0,vlookup(B9,\'Tax Projection\'!$A$43:$B$57,2,False)),"")');
  spreadsheet.getActiveRange().autoFill(spreadsheet.getRange('J9:J23'), SpreadsheetApp.AutoFillSeries.DEFAULT_SERIES);
  spreadsheet.getRange('J9:J23').activate();
};

function ProjectedBalance2() {
  var spreadsheet = SpreadsheetApp.getActive();
  spreadsheet.getRange('J47').activate();
};

function ProjectedBalance21() {
  var spreadsheet = SpreadsheetApp.getActive();
  spreadsheet.getRange('J47').activate();
};

function ProjectedBalance22() {
  var spreadsheet = SpreadsheetApp.getActive();
  spreadsheet.getRange('J10').activate();
  spreadsheet.getCurrentCell().setFormula('=iferror(if(B10>0,vlookup(B9,\'Tax Projection\'!$A$43:$B$57,2,false)),"")');
  spreadsheet.getRange('J47').activate();
};

function CaseGuide() {
  var spreadsheet = SpreadsheetApp.getActive();
  spreadsheet.getRange('N65').activate();
  spreadsheet.setActiveSheet(spreadsheet.getSheetByName('Case Guide'), true);
};

function CaseGuidePrint() {
  var spreadsheet = SpreadsheetApp.getActive();
  spreadsheet.getRange('J6').activate();
  spreadsheet.setActiveSheet(spreadsheet.getSheetByName('Case Guide'), true);
};

function QS1() {
  var spreadsheet = SpreadsheetApp.getActive();
  spreadsheet.getRange('J87:U87').activate();
  spreadsheet.getRange('AC87').copyTo(spreadsheet.getActiveRange(), SpreadsheetApp.CopyPasteType.PASTE_VALUES, false);
};

function QS2() {
  var spreadsheet = SpreadsheetApp.getActive();
  spreadsheet.getRange('J88:U88').activate();
  spreadsheet.getRange('AC88').copyTo(spreadsheet.getActiveRange(), SpreadsheetApp.CopyPasteType.PASTE_VALUES, false);
};

function QS3() {
  var spreadsheet = SpreadsheetApp.getActive();
  spreadsheet.getRange('J89:U89').activate();
  spreadsheet.getRange('AC89').copyTo(spreadsheet.getActiveRange(), SpreadsheetApp.CopyPasteType.PASTE_VALUES, false);
};

function QS4() {
  var spreadsheet = SpreadsheetApp.getActive();
  spreadsheet.getRange('J90:U90').activate();
  spreadsheet.getRange('AC90').copyTo(spreadsheet.getActiveRange(), SpreadsheetApp.CopyPasteType.PASTE_VALUES, false);
};

function QS5() {
  var spreadsheet = SpreadsheetApp.getActive();
  spreadsheet.getRange('J91:U91').activate();
  spreadsheet.getRange('AC91').copyTo(spreadsheet.getActiveRange(), SpreadsheetApp.CopyPasteType.PASTE_VALUES, false);
};

function QS6() {
  var spreadsheet = SpreadsheetApp.getActive();
  spreadsheet.getRange('J92:U92').activate();
  spreadsheet.getRange('AC92').copyTo(spreadsheet.getActiveRange(), SpreadsheetApp.CopyPasteType.PASTE_VALUES, false);
};

function QS7() {
  var spreadsheet = SpreadsheetApp.getActive();
  spreadsheet.getRange('J93:U93').activate();
  spreadsheet.getRange('AC93').copyTo(spreadsheet.getActiveRange(), SpreadsheetApp.CopyPasteType.PASTE_VALUES, false);
};

function QS8() {
  var spreadsheet = SpreadsheetApp.getActive();
  spreadsheet.getRange('J94:U94').activate();
  spreadsheet.getRange('AC94').copyTo(spreadsheet.getActiveRange(), SpreadsheetApp.CopyPasteType.PASTE_VALUES, false);
};

function QS9() {
  var spreadsheet = SpreadsheetApp.getActive();
  spreadsheet.getRange('J95:U95').activate();
  spreadsheet.getRange('AC95').copyTo(spreadsheet.getActiveRange(), SpreadsheetApp.CopyPasteType.PASTE_VALUES, false);
};

function QS10() {
  var spreadsheet = SpreadsheetApp.getActive();
  spreadsheet.getRange('J96:U96').activate();
  spreadsheet.getRange('AC96').copyTo(spreadsheet.getActiveRange(), SpreadsheetApp.CopyPasteType.PASTE_VALUES, false);
};

function QS11() {
  var spreadsheet = SpreadsheetApp.getActive();
  spreadsheet.getRange('J97:U97').activate();
  spreadsheet.getRange('AC97').copyTo(spreadsheet.getActiveRange(), SpreadsheetApp.CopyPasteType.PASTE_VALUES, false);
};

function QS12() {
  var spreadsheet = SpreadsheetApp.getActive();
  spreadsheet.getRange('J98:U98').activate();
  spreadsheet.getRange('AC98').copyTo(spreadsheet.getActiveRange(), SpreadsheetApp.CopyPasteType.PASTE_VALUES, false);
};

function QS13() {
  var spreadsheet = SpreadsheetApp.getActive();
  spreadsheet.getRange('J99:U99').activate();
  spreadsheet.getRange('AC99').copyTo(spreadsheet.getActiveRange(), SpreadsheetApp.CopyPasteType.PASTE_VALUES, false);
};

function QS14() {
  var spreadsheet = SpreadsheetApp.getActive();
  spreadsheet.getRange('J100:U100').activate();
  spreadsheet.getRange('AC100').copyTo(spreadsheet.getActiveRange(), SpreadsheetApp.CopyPasteType.PASTE_VALUES, false);
};

function QS15() {
  var spreadsheet = SpreadsheetApp.getActive();
  spreadsheet.getRange('J101:U101').activate();
  spreadsheet.getRange('AC101').copyTo(spreadsheet.getActiveRange(), SpreadsheetApp.CopyPasteType.PASTE_VALUES, false);
};

function QS16() {
  var spreadsheet = SpreadsheetApp.getActive();
  spreadsheet.getRange('J102:U102').activate();
  spreadsheet.getRange('AC102').copyTo(spreadsheet.getActiveRange(), SpreadsheetApp.CopyPasteType.PASTE_VALUES, false);
};

function QS17() {
  var spreadsheet = SpreadsheetApp.getActive();
  spreadsheet.getRange('J103:U103').activate();
  spreadsheet.getRange('AC103').copyTo(spreadsheet.getActiveRange(), SpreadsheetApp.CopyPasteType.PASTE_VALUES, false);
};

function QS18() {
  var spreadsheet = SpreadsheetApp.getActive();
  spreadsheet.getRange('J104:U104').activate();
  spreadsheet.getRange('AC104').copyTo(spreadsheet.getActiveRange(), SpreadsheetApp.CopyPasteType.PASTE_VALUES, false);
};

function QS19() {
  var spreadsheet = SpreadsheetApp.getActive();
  spreadsheet.getRange('J105:U105').activate();
  spreadsheet.getRange('AC105').copyTo(spreadsheet.getActiveRange(), SpreadsheetApp.CopyPasteType.PASTE_VALUES, false);
};

function QS20() {
  var spreadsheet = SpreadsheetApp.getActive();
  spreadsheet.getRange('J106:U106').activate();
  spreadsheet.getRange('AC106').copyTo(spreadsheet.getActiveRange(), SpreadsheetApp.CopyPasteType.PASTE_VALUES, false);
};

function QS21() {
  var spreadsheet = SpreadsheetApp.getActive();
  spreadsheet.getRange('J107:U107').activate();
  spreadsheet.getRange('AC107').copyTo(spreadsheet.getActiveRange(), SpreadsheetApp.CopyPasteType.PASTE_VALUES, false);
};

function QS22() {
  var spreadsheet = SpreadsheetApp.getActive();
  spreadsheet.getRange('J108:U108').activate();
  spreadsheet.getRange('AC108').copyTo(spreadsheet.getActiveRange(), SpreadsheetApp.CopyPasteType.PASTE_VALUES, false);
};

function QS23() {
  var spreadsheet = SpreadsheetApp.getActive();
  spreadsheet.getRange('J109:U109').activate();
  spreadsheet.getRange('AC109').copyTo(spreadsheet.getActiveRange(), SpreadsheetApp.CopyPasteType.PASTE_VALUES, false);
};

function QS24() {
  var spreadsheet = SpreadsheetApp.getActive();
  spreadsheet.getRange('J110:U110').activate();
  spreadsheet.getRange('AC110').copyTo(spreadsheet.getActiveRange(), SpreadsheetApp.CopyPasteType.PASTE_VALUES, false);
};

function QS25() {
  var spreadsheet = SpreadsheetApp.getActive();
  spreadsheet.getRange('J111:U111').activate();
  spreadsheet.getRange('AC111').copyTo(spreadsheet.getActiveRange(), SpreadsheetApp.CopyPasteType.PASTE_VALUES, false);
};

function QS26() {
  var spreadsheet = SpreadsheetApp.getActive();
  spreadsheet.getRange('J112:U112').activate();
  spreadsheet.getRange('AC112').copyTo(spreadsheet.getActiveRange(), SpreadsheetApp.CopyPasteType.PASTE_VALUES, false);
};

function QS27() {
  var spreadsheet = SpreadsheetApp.getActive();
  spreadsheet.getRange('J113:U113').activate();
  spreadsheet.getRange('AC113').copyTo(spreadsheet.getActiveRange(), SpreadsheetApp.CopyPasteType.PASTE_VALUES, false);
};

function QS28() {
  var spreadsheet = SpreadsheetApp.getActive();
  spreadsheet.getRange('J114:U114').activate();
  spreadsheet.getRange('AC114').copyTo(spreadsheet.getActiveRange(), SpreadsheetApp.CopyPasteType.PASTE_VALUES, false);
};

function QS29() {
  var spreadsheet = SpreadsheetApp.getActive();
  spreadsheet.getRange('J115:U115').activate();
  spreadsheet.getRange('AC115').copyTo(spreadsheet.getActiveRange(), SpreadsheetApp.CopyPasteType.PASTE_VALUES, false);
};

function QS30() {
  var spreadsheet = SpreadsheetApp.getActive();
  spreadsheet.getRange('J116:U116').activate();
  spreadsheet.getRange('AC116').copyTo(spreadsheet.getActiveRange(), SpreadsheetApp.CopyPasteType.PASTE_VALUES, false);
};

function MassClear() {
  var spreadsheet = SpreadsheetApp.getActive();
  spreadsheet.getRange('H70:S70').activate();
  spreadsheet.getRange('W70:W85').copyTo(spreadsheet.getActiveRange(), SpreadsheetApp.CopyPasteType.PASTE_VALUES, false);
};

function MassClear2() {
  var spreadsheet = SpreadsheetApp.getActive();
  spreadsheet.getRange('H70:S70').activate();
  spreadsheet.getRange('V70:V85').copyTo(spreadsheet.getActiveRange(), SpreadsheetApp.CopyPasteType.PASTE_VALUES, false);
  spreadsheet.getRange('K50:M65').activate();
  spreadsheet.getActiveRangeList().clear({contentsOnly: true, skipFilteredRows: true});
};

function RA() {
  var spreadsheet = SpreadsheetApp.getActive();
  spreadsheet.getRange('K55:M82').activate();
  spreadsheet.getActiveRangeList().clear({contentsOnly: true, skipFilteredRows: true});
  spreadsheet.getRange('J89:U116').activate();
  spreadsheet.getActiveRangeList().clear({contentsOnly: true, skipFilteredRows: true});
};

function PullAll() {
  var spreadsheet = SpreadsheetApp.getActive();
  spreadsheet.getRange('J89:U89').activate();
  spreadsheet.getRange('AC89:AC116').copyTo(spreadsheet.getActiveRange(), SpreadsheetApp.CopyPasteType.PASTE_VALUES, false);
};

function Hide() {
  var spreadsheet = SpreadsheetApp.getActive();
  spreadsheet.getRange('N135').activate();
};

function ResoOptionsPatch() {
  var spreadsheet = SpreadsheetApp.getActive();
  spreadsheet.getRange('D184').activate();
  spreadsheet.getCurrentCell().setFormula('=\'Logiqs Raw Data\'!c61');
  spreadsheet.getRange('D185').activate();
  spreadsheet.getCurrentCell().setFormula('=\'logiqs raw data\'!C76');
  spreadsheet.getRange('D186').activate();
  spreadsheet.getCurrentCell().setFormula('=SUM(\'logiqs raw data\'!AL7:AL8)');
  spreadsheet.getRange('E186').activate();
  spreadsheet.getCurrentCell().setFormula('=SUM(\'logiqs raw data\'!AK7:AK8)');
  spreadsheet.getRange('D187').activate();
  spreadsheet.getCurrentCell().setFormula('=\'logiqs raw data\'!AL5');
  spreadsheet.getRange('E188').activate();
  spreadsheet.getCurrentCell().setFormula('=\'logiqs raw data\'!AL4');
  spreadsheet.getRange('D189').activate();
  spreadsheet.getCurrentCell().setFormula('=\'logiqs raw data\'!B79');
  spreadsheet.getRange('D190').activate();
  spreadsheet.getCurrentCell().setFormula('=\'logiqs raw data\'!c80');
  spreadsheet.getRange('D194').activate();
  spreadsheet.getCurrentCell().setFormula('=\'logiqs raw data\'!b87');
  spreadsheet.getRange('D195').activate();
  spreadsheet.getCurrentCell().setFormula('=\'logiqs raw data\'!b88');
  spreadsheet.getRange('D196').activate();
  spreadsheet.getCurrentCell().setFormula('=\'logiqs raw data\'!b90');
  spreadsheet.getRange('D197').activate();
};

function AURcheck() {
  const spreadsheet = SpreadsheetApp.getActiveSpreadsheet();
  const sheet = spreadsheet.getActiveSheet();

  //Linking the tax periods from the original Tax Investigation Page
  for (let i = 9; i <= 49; i++) {
    const cell = sheet.getRange(`A${i}`);
    cell.setFormula(`='tax investigation'!D${i}`);
  }

  //Vlookup filing status
   for (let i = 9; i <= 49; i++) {
    sheet.getRange(`B${i}`).setFormula(`=iferror(VLOOKUP(A${i},'AT Raw Data'!A1:C50,3,FALSE),"")`);
  }

    //Vlookup filed or unfiled
   for (let i = 9; i <= 49; i++) {
    sheet.getRange(`C${i}`).setFormula(`=iferror(VLOOKUP(A${i},'AT Raw Data'!A1:C50,2,FALSE),"")`);
  }

      //Vlookup filed or unfiled
   for (let i = 9; i <= 49; i++) {
    sheet.getRange(`D${i}`).setFormula(`=iferror(VLOOKUP(A${i},'AT Raw Data'!A1:G50,7,FALSE),"")`);
   }
   function hideBoldRowsInD_manualOnly() {
  const sheet = SpreadsheetApp.getActiveSheet(); // or getSheetByName('YourSheet')
  const startRow = 9, endRow = 49, numRows = endRow - startRow + 1;
  const colD = 4;

  const range = sheet.getRange(startRow, colD, numRows, 1);
  const weights = range.getFontWeights(); // 'bold' | 'normal'

  const hide = [], show = [];
  for (let i = 0; i < numRows; i++) {
    const row = startRow + i;
    (weights[i][0] === 'bold' ? hide : show).push(row);
  }

  const toBlocks = rows => {
    if (!rows.length) return [];
    rows.sort((a,b)=>a-b);
    const out = [];
    let s = rows[0], e = rows[0];
    for (let i = 1; i < rows.length; i++) {
      if (rows[i] === e + 1) e = rows[i]; else { out.push([s,e]); s = e = rows[i]; }
    }
    out.push([s,e]);
    return out;
  };

  toBlocks(show).forEach(([s,e]) => sheet.showRows(s, e - s + 1));
  toBlocks(hide).forEach(([s,e]) => sheet.hideRows(s, e - s + 1));
   }
}

function hideBoldRowsInD() {
  const sheet = SpreadsheetApp.getActiveSheet(); // or getSheetByName('YourSheet')
  const startRow = 9, endRow = 49, numRows = endRow - startRow + 1;
  const colD = 4;

  const range = sheet.getRange(startRow, colD, numRows, 1);
  const values = range.getValues();            // for last-used detection
  const weights = range.getFontWeights();      // 'bold' | 'normal'

  // Find the last row with a non-empty value in column D (within 9..49)
  let lastUsedRow = startRow - 1; // if none, behaves like "no data yet"
  for (let i = numRows - 1; i >= 0; i--) {
    const v = values[i][0];
    if (v !== '' && v !== null) { lastUsedRow = startRow + i; break; }
  }

  // We will keep everything up to (lastUsedRow + 1) visible (subject to bold-hide rule),
  // and hide strictly after that (+2 onward).
  const keepThrough = Math.min(endRow, lastUsedRow + 1);

  const hide = [], show = [];
  for (let i = 0; i < numRows; i++) {
    const row = startRow + i;

    // Rows beyond keepThrough are hidden regardless
    if (row > keepThrough) {
      hide.push(row);
      continue;
    }

    // Within the kept region, apply your bold rule
    (weights[i][0] === 'bold' ? hide : show).push(row);
  }

  const toBlocks = rows => {
    if (!rows.length) return [];
    rows.sort((a,b)=>a-b);
    const out = [];
    let s = rows[0], e = rows[0];
    for (let i = 1; i < rows.length; i++) {
      if (rows[i] === e + 1) e = rows[i];
      else { out.push([s,e]); s = e = rows[i]; }
    }
    out.push([s,e]);
    return out;
  };

  // Show first (so previously hidden rows up to keepThrough get revealed if needed),
  // then hide according to both rules.
  toBlocks(show).forEach(([s,e]) => sheet.showRows(s, e - s + 1));
  toBlocks(hide).forEach(([s,e]) => sheet.hideRows(s, e - s + 1));
}

/***** CONFIG *****/
const TAX_SHEET_NAME = 'Tax Investigation';
const TAX_LOOKUP_COL = 4; // Column D
const TAX_START_ROW = 9;
const TAX_END_ROW   = 49;

const WI_PREFIX = 'WI Raw Data ';

// Destination block Q(17)–T(20)
const DEST_START_COL = 17;
const DEST_NUM_COLS  = 4;

// Behavior toggles
const OVERWRITE_MODE = 'last-wins'; 
// 'last-wins'  -> later sheets overwrite earlier
// 'first-wins' -> first sheet that sets a row locks it in
// 'blanks-only'-> only write when Q:T are all blank in the target row

/**
 * Ultra-batched entry point — attach this to your button
 */
function runWITransfers() {
  const ss = SpreadsheetApp.getActiveSpreadsheet();
  const taxSh = ss.getSheetByName(TAX_SHEET_NAME);
  if (!taxSh) throw new Error(`Sheet "${TAX_SHEET_NAME}" not found.`);

  // 1) Read lookup keys D9:D49 ONCE, normalize, map -> absolute row #
  const lookupVals = taxSh
    .getRange(TAX_START_ROW, TAX_LOOKUP_COL, (TAX_END_ROW - TAX_START_ROW + 1), 1)
    .getDisplayValues()
    .map(r => normalize(r[0]));

  const keyToRow = new Map();
  for (let i = 0; i < lookupVals.length; i++) {
    const v = lookupVals[i];
    if (v) keyToRow.set(v, TAX_START_ROW + i);
  }

  // 2) Read existing Q:T block ONCE into a buffer we will mutate
  const destRange = taxSh.getRange(TAX_START_ROW, DEST_START_COL, (TAX_END_ROW - TAX_START_ROW + 1), DEST_NUM_COLS);
  const destBuf   = destRange.getDisplayValues(); // 41 x 4 array of strings

  // Helper to check if row’s Q:T are blank
  const isRowBlank = idx => destBuf[idx - TAX_START_ROW].every(x => !String(x || '').trim());

  // 3) Build WI names in order, keep only existing
  const wiNames = buildWINameOrder_25to00_then99to90()
    .filter(name => !!ss.getSheetByName(name));

  // 4) For each WI sheet, batch-read once and push into buffer
  const SOURCE_BY_AK = {
    3:  ['AR7',  'AR8',  'AR9',  'AR10' ],   // AK3 -> Q:R:S:T
    28: ['AR32', 'AR33', 'AR34', 'AR35' ],   // AK28 -> Q:R:S:T
    53: ['AR57', 'AR58', 'AR59', 'AR60' ]    // AK53 -> Q:R:S:T
  };
  const checks = [3, 28, 53];

  let rowsTouched = new Set();
  let totalCellsWritten = 0;

  for (const name of wiNames) {
    const wiSh = ss.getSheetByName(name);
    if (!wiSh) continue;

    // Batch-read AK column once (AK1:AK60) then pick 3,28,53
    const akBlock = wiSh.getRange('AK1:AK60').getDisplayValues(); // 60x1
    const akVals = {
      3:  normalize(akBlock[2][0]),
      28: normalize(akBlock[27][0]),
      53: normalize(akBlock[52][0]),
    };

    // Batch-read all AR sources in one go via RangeList (3 ranges)
    const rl = wiSh.getRangeList(['AR7:AR10','AR32:AR35','AR57:AR60']);
    const [block3, block28, block53] = rl.getRanges().map(r => r.getDisplayValues()); // each 4x1

    const blockByAK = {
      3:  block3,
      28: block28,
      53: block53
    };

    for (const akRow of checks) {
      const key = akVals[akRow];
      if (!key) continue;                    // AK blank; skip
      if (!keyToRow.has(key)) continue;      // no match in D9:D49; skip

      const absRow = keyToRow.get(key);
      const bufIdx = absRow - TAX_START_ROW; // index into destBuf 0..40

      // Respect overwrite policy
      if (OVERWRITE_MODE === 'first-wins' && rowsTouched.has(absRow)) continue;
      if (OVERWRITE_MODE === 'blanks-only' && !isRowBlank(absRow)) continue;

      // Pull the 4 values for Q:T from pre-read block
      const block = blockByAK[akRow];
      // rows are 4x1, flatten to [Q, R, S, T]
      const rowVals = [block[0][0], block[1][0], block[2][0], block[3][0]];

      // Write into buffer
      destBuf[bufIdx] = rowVals.slice();
      rowsTouched.add(absRow);
      totalCellsWritten += 4;
    }
  }

  // 5) Single write back to Q:T
  if (rowsTouched.size > 0) {
    destRange.setValues(destBuf);
  }

  const msg = `WI transfer complete. Rows updated: ${rowsTouched.size}, Cells written: ${totalCellsWritten}`;
  SpreadsheetApp.getActive().toast(msg, 'Done', 6);
}

/***** HELPERS *****/

function normalize(v) {
  let s = (v == null ? '' : String(v)).trim();
  // remove thousands commas; keep slashes/dashes so dates still match visually
  s = s.replace(/,/g, '');
  return s;
}

function pad2(n) {
  const s = String(n);
  return s.length === 1 ? '0' + s : s;
}

function buildWINameOrder_25to00_then99to90() {
  const names = [];
  for (let i = 25; i >= 0; i--) names.push(WI_PREFIX + pad2(i));
  for (let j = 99; j >= 90; j--) names.push(WI_PREFIX + String(j));
  return names;
}

function DupeCheck() {
  const ss = SpreadsheetApp.getActive();
  const currentSheet = ss.getActiveSheet();

  // --- Define descending year order ---
  const years = [];
  for (let y = 25; y >= 0; y--) years.push(y.toString().padStart(2, "0")); // 25 → 00
  for (let y = 99; y >= 90; y--) years.push(y.toString()); // 99 → 90

  const results = [];

  for (const y of years) {
    const sheetName = `WI Raw Data ${Number(y)}`; // ensures 00→0 still matches WI Raw Data 0 if needed
    const sh = ss.getSheetByName(sheetName);
    if (!sh) continue;

    const rangeD = sh.getRange(2, 4, 271, 1).getDisplayValues(); // D2:D272
    const rangeA = sh.getRange(2, 1, 271, 1).getDisplayValues(); // A2:A272

    const hitAValues = [];
    const hitAddrs = [];

    for (let i = 0; i < rangeD.length; i++) {
      const v = String(rangeD[i][0]).trim().toLowerCase();
      if (v === "duplicate(s) found") {
        const rowNum = 2 + i;
        hitAddrs.push(`D${rowNum}`);
        hitAValues.push(rangeA[i][0]);
      }
    }

    if (hitAValues.length > 0) {
      const firstAddr = hitAddrs[0];
      const linkFormula = `=HYPERLINK("#gid=${sh.getSheetId()}&range=${firstAddr}", "${firstAddr}")`;

      results.push([
        sheetName,             // E - Sheet Name
        hitAValues.length,     // F - Count
        hitAValues.join(", "), // G - Matching A-values
        linkFormula,           // H - Clickable link
      ]);
    }
  }

  // Clear previous output (E2:H1000)
  currentSheet.getRange("E2:H1000").clearContent();

  if (results.length) {
    // Write data
    currentSheet.getRange(2, 5, results.length, 4).setValues(results);  // E2:H...

    // Apply hyperlink formulas to column H
    const formulas = results.map(r => [r[3]]);
    currentSheet.getRange(2, 8, formulas.length, 1).setFormulas(formulas);
  }
}

function NoAmendmentABC() {
  const ss = SpreadsheetApp.getActive();
  const sh = ss.getActiveSheet();

  // Table bounds
  const TABLE_START_ROW = 8;     // header row
  const DATA_FIRST_ROW  = 9;
  const DATA_LAST_ROW   = 49;
  const START_COL       = 4;     // D
  const END_COL         = 21;    // U
  const NUM_COLS        = END_COL - START_COL + 1;

  // Output on SAME sheet
  const OUT_LABEL_COL   = 4;     // D (label)
  const OUT_COUNT_COL   = 6;     // F (quantity)
  const OUT_START_ROW   = 53;    // first output row
  const OUT_MAX_ROWS    = 8;     // rows to clear

  // Extra outputs (G/I)
  const EXTRA_GI_START_ROW = 53; // G53/I53, then G54/I54
  const G_COL = 7;               // G
  const I_COL = 9;               // I

  const M_START_ROW     = 55;    // M55+
  const M_COL           = 13;    // M
  const L_COL           = 12;    // L

  // Column L mappings (EN DASH)
  const L_MAP = {
    'COMPLIANCE': '1',
    'BTPLN-W2': '1',
    '1040 – W2': '1',
    '1040 – 1099': '1',
    'RESO': '2',
    'ABC': '2',
    'NOTES': 'Info'
  };

  // Keyword set (adjust manually if needed)
  const KEYWORDS = [
    '1099-K', '1099-MISC', '1099-NEC', '1099-PATR', '1099-S',
    'K-1 (Form 1041)', 'K-1 (Form 1120S)', 'K-1 (Form 1065)'
  ];
  const KEYWORDS_LC = KEYWORDS.map(k => k.toLowerCase());

  // --- Header detection (flexible) ---
  const headerRow = sh.getRange(TABLE_START_ROW, START_COL, 1, NUM_COLS).getDisplayValues()[0];
  const idxReturnFiled = findHeaderIndex(headerRow, ['return filed','filed','filed status','return status','filing status'], { requireAllTokens: ['return','filed'] });
  const idxTaxYear     = findHeaderIndex(headerRow, ['tax year','taxyear','year','tax yr','ty','taxyr'],             { requireAllTokens: ['tax','year'] });
  if (idxReturnFiled === -1 || idxTaxYear === -1) {
    const hdrMsg = 'Headers seen: ' + headerRow.map(h => `[${h}]`).join(', ');
    throw new Error('Could not locate headers. ' + hdrMsg);
  }

  // Read table rows (9..49)
  const numRows = DATA_LAST_ROW - DATA_FIRST_ROW + 1;
  const data = sh.getRange(DATA_FIRST_ROW, START_COL, numRows, NUM_COLS).getDisplayValues();

  // Build list of RETURN INSTANCES (visible, unfiled)
  const instances = [];  // { year4, yy, suffix, rowIndex }
  for (let r = 0; r < numRows; r++) {
    const absRow = DATA_FIRST_ROW + r;
    if (sh.isRowHiddenByUser(absRow) || sh.isRowHiddenByFilter(absRow)) continue;

    const row = data[r];
    const rf  = String(row[idxReturnFiled] || '').trim().toLowerCase();
    if (rf !== 'unfiled') continue;

    const ty  = String(row[idxTaxYear] || '').trim();
    const m   = ty.match(/(\d{4})(?:\s+([A-Za-z]+))?/);
    if (!m) continue;

    const year4  = m[1];
    const yy     = year4.slice(2);
    const suffix = (m[2] || '').toUpperCase();
    instances.push({ year4, yy, suffix, rowIndex: absRow });
  }

  // Clear prior outputs
  clearBlock(sh, OUT_START_ROW, OUT_LABEL_COL, OUT_MAX_ROWS, 1);  // D
  clearBlock(sh, OUT_START_ROW, OUT_COUNT_COL, OUT_MAX_ROWS, 1);  // F
  clearBlock(sh, M_START_ROW, M_COL, 12, 1);                      // M
  clearBlock(sh, M_START_ROW, L_COL, 12, 1);                      // L
  // Clear G/I rows we will use (G53:I54)
  clearBlock(sh, EXTRA_GI_START_ROW, G_COL, 2, 1);                // G53..G54
  clearBlock(sh, EXTRA_GI_START_ROW, I_COL, 2, 1);                // I53..I54

  if (instances.length === 0) {
    SpreadsheetApp.getActive().toast('No unfiled years found (visible rows only).', 'Done', 5);
    safeCollapseRows(sh, 52, 82);
    safeCallPullAll();
    return;
  }

  // For each year, scan WI Raw Data yy once
  const yearHas1099 = new Map();
  const yearAssigned1099Once = new Map();
  const wiCache = {};

  function getYearHas1099(yy) {
    if (yearHas1099.has(yy)) return yearHas1099.get(yy);
    const sheetName = `WI Raw Data ${yy}`;
    const wi = ss.getSheetByName(sheetName);
    if (!wi) { yearHas1099.set(yy, false); return false; }
    if (!wiCache[sheetName]) {
      const maxRows = Math.min(1000, wi.getMaxRows());
      wiCache[sheetName] = wi.getRange(1, 1, maxRows, 1).getDisplayValues()
        .map(r => String(r[0] || '').toLowerCase());
    }
    const colA = wiCache[sheetName];
    const found1099 = KEYWORDS_LC.some(k => colA.some(a => a.includes(k)));
    yearHas1099.set(yy, found1099);
    return found1099;
  }

  // Classify per return instance
  let count1099 = 0, countW2 = 0;
  for (const inst of instances) {
    const has1099 = getYearHas1099(inst.yy);
    if (has1099 && !yearAssigned1099Once.get(inst.yy)) {
      inst.type = '1099';
      yearAssigned1099Once.set(inst.yy, true);
      count1099++;
    } else {
      inst.type = 'W2';
      countW2++;
    }
  }

  // Write summary: labels in D, counts in F (row 53+)
  let outRow = OUT_START_ROW;
  if (count1099 > 0) {
    sh.getRange(outRow, OUT_LABEL_COL).setValue('Tax Prep 1099'); // D##
    sh.getRange(outRow, OUT_COUNT_COL).setValue(count1099);       // F##
    outRow++;
  }
  if (countW2 > 0) {
    sh.getRange(outRow, OUT_LABEL_COL).setValue('Tax Prep W2');   // D##
    sh.getRange(outRow, OUT_COUNT_COL).setValue(countW2);         // F##
    outRow++;
  }

  // Extra G/I outputs:
  sh.getRange(53, G_COL).setValue('Tax Planning (General Withholdings)');
  sh.getRange(53, I_COL).setValue(1);
  sh.getRange(54, G_COL).setValue('Federal Resolution (ABC)');
  sh.getRange(54, I_COL).setValue(1);

  // M/L block (no NO-BAL; add BTPLN-W2 after COMPLIANCE; add ABC after RESO)
  let mRow = M_START_ROW;
  setML(sh, mRow++, L_COL, M_COL, 'COMPLIANCE', L_MAP);
  setML(sh, mRow++, L_COL, M_COL, 'BTPLN-W2',  L_MAP);
  if (count1099 > 0) setML(sh, mRow++, L_COL, M_COL, '1040 – 1099', L_MAP);
  if (countW2   > 0) setML(sh, mRow++, L_COL, M_COL, '1040 – W2',   L_MAP);
  setML(sh, mRow++, L_COL, M_COL, 'RESO', L_MAP);
  setML(sh, mRow++, L_COL, M_COL, 'ABC',  L_MAP);
  setML(sh, mRow++, L_COL, M_COL, 'NOTES',L_MAP);

  SpreadsheetApp.getActive().toast(
    `Returns: ${instances.length} (1099: ${count1099}, W2: ${countW2})`,
    'Summary',
    4
  );

  safeCollapseRows(sh, 52, 82);
  safeCallPullAll();
}

function normalizeHeader(s) {
  return String(s || '')
    .toLowerCase()
    .replace(/\s+/g, ' ')
    .trim()
    .replace(/[^a-z0-9 ]/g, '')
    .replace(/\s+/g, '');
}

function Congrats() {
  const ss = SpreadsheetApp.getActive();
  const sh = ss.getActiveSheet();

  // Table bounds
  const TABLE_START_ROW = 8;     // header row (D8:U8)
  const DATA_FIRST_ROW  = 9;
  const DATA_LAST_ROW   = 49;
  const START_COL       = 4;     // D
  const END_COL         = 21;    // U
  const NUM_COLS        = END_COL - START_COL + 1;

  // Output on SAME sheet
  const OUT_LABEL_COL   = 4;     // D (label: "Tax Prep 1099"/"Tax Prep W2")
  const OUT_COUNT_COL   = 6;     // F (quantity)
  const OUT_START_ROW   = 53;    // first output row
  const OUT_MAX_ROWS    = 8;     // rows to clear in D&F

  // M/L block
  const M_START_ROW     = 55;    // M55+
  const M_COL           = 13;    // M
  const L_COL           = 12;    // L

  // Column L mappings for each M label (note EN DASH U+2013)
  const L_MAP = {
    'COMPLIANCE': '1',
    '1040 – W2': '1',
    '1040 – 1099': '1',
    'RESO': '2',
    'NO-BAL': '2',
    'NOTES': 'Info'
  };

  // Keyword set (adjust manually if needed)
  const KEYWORDS = [
    '1099-K', '1099-MISC', '1099-NEC', '1099-PATR', '1099-S',
    'K-1 (Form 1041)', 'K-1 (Form 1120S)', 'K-1 (Form 1065)'
  ];
  const KEYWORDS_LC = KEYWORDS.map(k => k.toLowerCase());

  // --- Header detection (flexible) ---
  const headerRow = sh.getRange(TABLE_START_ROW, START_COL, 1, NUM_COLS).getDisplayValues()[0];
  const idxReturnFiled = findHeaderIndex(headerRow,
    ['return filed','filed','filed status','return status','filing status'],
    { requireAllTokens: ['return','filed'] }
  );
  const idxTaxYear = findHeaderIndex(headerRow,
    ['tax year','taxyear','year','tax yr','ty','taxyr'],
    { requireAllTokens: ['tax','year'] }
  );
  if (idxReturnFiled === -1 || idxTaxYear === -1) {
    const hdrMsg = 'Headers seen: ' + headerRow.map(h => `[${h}]`).join(', ');
    throw new Error('Could not locate headers. ' + hdrMsg);
  }

  // Read table rows (9..49)
  const numRows = DATA_LAST_ROW - DATA_FIRST_ROW + 1;
  const data = sh.getRange(DATA_FIRST_ROW, START_COL, numRows, NUM_COLS).getDisplayValues();

  // Build list of RETURN INSTANCES (visible, unfiled)
  // instance: { year4, yy, suffix, rowIndex }
  const instances = [];
  for (let r = 0; r < numRows; r++) {
    const absRow = DATA_FIRST_ROW + r;
    if (sh.isRowHiddenByUser(absRow) || sh.isRowHiddenByFilter(absRow)) continue;

    const row = data[r];
    const rf  = String(row[idxReturnFiled] || '').trim().toLowerCase();
    if (rf !== 'unfiled') continue;

    const ty  = String(row[idxTaxYear] || '').trim();
    const m   = ty.match(/(\d{4})(?:\s+([A-Za-z]+))?/); // capture suffix (TP/S/etc.) if present
    if (!m) continue;

    const year4  = m[1];
    const yy     = year4.slice(2);
    const suffix = (m[2] || '').toUpperCase();
    instances.push({ year4, yy, suffix, rowIndex: absRow });
  }

  // Clear prior outputs (D/F and M/L)
  clearBlock(sh, OUT_START_ROW, OUT_LABEL_COL, OUT_MAX_ROWS, 1);  // D
  clearBlock(sh, OUT_START_ROW, OUT_COUNT_COL, OUT_MAX_ROWS, 1);  // F
  clearBlock(sh, M_START_ROW, M_COL, 10, 1);                      // M
  clearBlock(sh, M_START_ROW, L_COL, 10, 1);                      // L

  if (instances.length === 0) {
    SpreadsheetApp.getActive().toast('No unfiled years found (visible rows only).', 'Done', 5);
    safeCollapseRows(sh, 52, 82);
    safeCallPullAll();
    return;
  }

  // For each year (yy), scan WI Raw Data yy once to detect 1099 presence
  const yearHas1099 = new Map();          // yy -> boolean
  const yearAssigned1099Once = new Map(); // yy -> boolean
  const wiCache = {}; // sheetName -> lowercased A:A array

  function getYearHas1099(yy) {
    if (yearHas1099.has(yy)) return yearHas1099.get(yy);
    const sheetName = `WI Raw Data ${yy}`;
    const wi = ss.getSheetByName(sheetName);
    if (!wi) { yearHas1099.set(yy, false); return false; }
    if (!wiCache[sheetName]) {
      const maxRows = Math.min(1000, wi.getMaxRows());
      wiCache[sheetName] = wi.getRange(1, 1, maxRows, 1).getDisplayValues()
        .map(r => String(r[0] || '').toLowerCase());
    }
    const colA = wiCache[sheetName];
    const found1099 = KEYWORDS_LC.some(k => colA.some(a => a.includes(k)));
    yearHas1099.set(yy, found1099);
    return found1099;
  }

  // Classify each return instance
  let count1099 = 0;
  let countW2   = 0;
  for (const inst of instances) {
    const has1099 = getYearHas1099(inst.yy);
    if (has1099 && !yearAssigned1099Once.get(inst.yy)) {
      inst.type = '1099';                // first return for that year becomes 1099
      yearAssigned1099Once.set(inst.yy, true);
      count1099++;
    } else {
      inst.type = 'W2';                  // additional returns default to W2
      countW2++;
    }
  }

  // Write summary: labels in D, counts in F (row 53+)
  let outRow = OUT_START_ROW;
  if (count1099 > 0) {
    sh.getRange(outRow, OUT_LABEL_COL).setValue('Tax Prep 1099'); // D##
    sh.getRange(outRow, OUT_COUNT_COL).setValue(count1099);       // F##
    outRow++;
  }
  if (countW2 > 0) {
    sh.getRange(outRow, OUT_LABEL_COL).setValue('Tax Prep W2');   // D##
    sh.getRange(outRow, OUT_COUNT_COL).setValue(countW2);         // F##
    outRow++;
  }

  // M/L block (with EN dashes and L mappings)
  let mRow = M_START_ROW;
  setML(sh, mRow++, L_COL, M_COL, 'COMPLIANCE', L_MAP);
  if (count1099 > 0) setML(sh, mRow++, L_COL, M_COL, '1040 – 1099', L_MAP);
  if (countW2   > 0) setML(sh, mRow++, L_COL, M_COL, '1040 – W2',   L_MAP);
  setML(sh, mRow++, L_COL, M_COL, 'RESO',   L_MAP);
  setML(sh, mRow++, L_COL, M_COL, 'NO-BAL', L_MAP);
  setML(sh, mRow++, L_COL, M_COL, 'NOTES',  L_MAP);

  SpreadsheetApp.getActive().toast(
    `Returns: ${instances.length} (1099: ${count1099}, W2: ${countW2})`,
    'Summary',
    4
  );

  // Collapse grouped rows 52–82 and call PullAll()
  safeCollapseRows(sh, 52, 82);
  safeCallPullAll();
}

/* ----------------- Helpers (required) ----------------- */

function normalizeHeader(s) {
  return String(s || '')
    .toLowerCase()
    .replace(/\s+/g, ' ')
    .trim()
    .replace(/[^a-z0-9 ]/g, '')
    .replace(/\s+/g, '');
}

function findHeaderIndex(headerRow, aliases, opts = {}) {
  const normAliases = (aliases || []).map(normalizeHeader);
  // Exact (normalized) alias match
  for (let i = 0; i < headerRow.length; i++) {
    const norm = normalizeHeader(headerRow[i]);
    if (normAliases.includes(norm)) return i;
  }
  // Token match fallback (e.g., must contain 'return' and 'filed')
  if (opts.requireAllTokens && opts.requireAllTokens.length) {
    const tokens = opts.requireAllTokens.map(t => t.toLowerCase());
    for (let i = 0; i < headerRow.length; i++) {
      const raw = String(headerRow[i] || '').toLowerCase();
      if (tokens.every(t => raw.includes(t))) return i;
    }
  }
  return -1;
}

function clearBlock(sh, startRow, col, numRows, numCols) {
  sh.getRange(startRow, col, numRows, numCols).clearContent();
}

function colLetterFromIndex(colNumber) {
  let n = colNumber, s = '';
  while (n > 0) {
    const r = (n - 1) % 26;
    s = String.fromCharCode(65 + r) + s;
    n = Math.floor((n - 1) / 26);
  }
  return s;
}

/**
 * Collapse any row groups overlapping startRow..endRow.
 * Tries Range.getRowGroups(), then per-row getRowGroup(row, depth).
 */
function safeCollapseRows(sh, startRow, endRow) {
  try {
    const rng = sh.getRange(startRow, 1, endRow - startRow + 1, sh.getMaxColumns());
    const groups = rng.getRowGroups && rng.getRowGroups();
    if (groups && groups.length) {
      groups.forEach(g => {
        let cur = g;
        while (cur) { cur.collapse(); cur = cur.getParentGroup(); }
      });
      return;
    }
  } catch (e) {}
  try {
    for (let r = startRow; r <= endRow; r++) {
      let grp = sh.getRowGroup(r, 1);
      if (!grp) {
        for (let d = 2; d <= 8 && !grp; d++) {
          try { grp = sh.getRowGroup(r, d); } catch (_) {}
        }
      }
      while (grp) { grp.collapse(); grp = grp.getParentGroup(); }
    }
  } catch (e) {}
}

/**
 * Run PullAll() if it exists in this project.
 */
function safeCallPullAll() {
  try {
    const root = (Function('return this'))();
    if (typeof PullAll === 'function') {
      PullAll();
    } else if (root && typeof root['PullAll'] === 'function') {
      root['PullAll']();
    } else {
      SpreadsheetApp.getActive().toast('PullAll() not found (skipped).', 'Info', 4);
    }
  } catch (e) {
    SpreadsheetApp.getActive().toast('PullAll() error: ' + e.message, 'Error', 6);
  }
}

/**
 * Write a label into M and its mapped value into L on the same row.
 */
function setML(sh, row, lCol, mCol, label, lmap) {
  sh.getRange(row, mCol).setValue(label);
  const mapped = Object.prototype.hasOwnProperty.call(lmap, label) ? lmap[label] : '';
  if (mapped !== '') sh.getRange(row, lCol).setValue(mapped);
}
