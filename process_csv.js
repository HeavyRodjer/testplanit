const fs = require('fs');
const path = require('path');

const inputPath = path.join(__dirname, 'SALT_qase_import.csv');
const outputPath = path.join(__dirname, 'SALT_testplanit_import.csv');

if (!fs.existsSync(inputPath)) {
    console.error('Error: SALT_qase_import.csv not found!');
    process.exit(1);
}

const data = fs.readFileSync(inputPath, 'utf8');
console.log('Parsing CSV...');
const rows = parseCSV(data);

if (rows.length === 0) {
    console.error('Error: CSV file is empty!');
    process.exit(1);
}

const header = rows[0];
const colIndices = {};
header.forEach((name, idx) => {
    colIndices[name.trim()] = idx;
});

// We want to keep only these columns and transform their data type/values
const targetColumns = [
    { source: 'title', target: 'name' },
    { source: 'description', target: 'description' },
    { source: 'preconditions', target: 'preconditions' },
    { source: 'steps_actions', target: 'steps_actions', transform: (val, row) => {
        const rawActions = val;
        const stepsResultsIdx = colIndices['steps_results'];
        const rawResults = stepsResultsIdx !== undefined ? row[stepsResultsIdx] : '';
        
        const actions = parseSteps(rawActions);
        const results = parseSteps(rawResults);
        
        if (actions.length === 0 && results.length === 0) return '';
        
        if (actions.length <= 1 && results.length > 1) {
            const act = actions[0] || '';
            const res = results.join('<br>');
            return `${act} | ${res}`;
        }
        if (results.length <= 1 && actions.length > 1) {
            const act = actions.join('<br>');
            const res = results[0] || '';
            return `${act} | ${res}`;
        }
        
        const maxLen = Math.max(actions.length, results.length);
        const stepParts = [];
        for (let j = 0; j < maxLen; j++) {
            const act = actions[j] || '';
            const res = results[j] || '';
            stepParts.push(`${act} | ${res}`);
        }
        return stepParts.join('\n');
    }},
    { source: 'steps_results', target: 'steps_results', transform: () => '' },
    { source: 'steps_data', target: 'steps_data', transform: (val) => {
        return val.replace(/\r?\n/g, '<br>');
    }},
    { source: 'priority', target: 'priority', transform: (val) => {
        if (val === '1') return 'High';
        if (val === '2') return 'Medium';
        if (val === '3') return 'Low';
        return val;
    }},
    { source: 'isManual', target: 'automated', transform: (val) => {
        if (val === '1') return 'false';
        if (val === '0') return 'true';
        return 'false'; // default to manual
    }},
    { source: 'tags', target: 'tags' }
];

const newRows = [];
// Create new header
const newHeader = targetColumns.map(col => col.target);
newRows.push(newHeader);

// Process each data row
for (let i = 1; i < rows.length; i++) {
    const row = rows[i];
    // Check if row is empty or incomplete
    if (row.length < header.length) {
        continue;
    }
    
    const newRow = [];
    let isEmptyRow = true;
    
    targetColumns.forEach(col => {
        const srcIdx = colIndices[col.source];
        let val = srcIdx !== undefined ? row[srcIdx] : '';
        if (val) {
            val = val.trim();
        } else {
            val = '';
        }
        
        if (col.transform) {
            val = col.transform(val, row);
        }
        
        newRow.push(val);
        if (val !== '' && col.target !== 'automated') {
            isEmptyRow = false;
        }
    });
    
    if (!isEmptyRow) {
        newRows.push(newRow);
    }
}

console.log(`Writing cleaned CSV with ${newRows.length - 1} test cases...`);
fs.writeFileSync(outputPath, stringifyCSV(newRows), 'utf8');
console.log('Success! Cleaned file written to: SALT_testplanit_import.csv');

function parseCSV(text) {
    const lines = [];
    let row = [];
    let cell = '';
    let inQuotes = false;
    for (let i = 0; i < text.length; i++) {
        const char = text[i];
        const nextChar = text[i + 1];
        if (inQuotes) {
            if (char === '"') {
                if (nextChar === '"') {
                    cell += '"';
                    i++; // skip next quote
                } else {
                    inQuotes = false;
                }
            } else {
                cell += char;
            }
        } else {
            if (char === '"') {
                inQuotes = true;
            } else if (char === ',') {
                row.push(cell);
                cell = '';
            } else if (char === '\r' || char === '\n') {
                row.push(cell);
                cell = '';
                if (row.length > 0 || cell !== '') {
                    row.push(cell);
                    cell = '';
                }
                if (row.length > 0) {
                    lines.push(row);
                }
                row = [];
                if (char === '\r' && nextChar === '\n') {
                    i++;
                }
            } else {
                cell += char;
            }
        }
    }
    if (cell || row.length > 0) {
        row.push(cell);
        lines.push(row);
    }
    return lines;
}

function stringifyCSV(rows) {
    return rows.map(row => {
        return row.map(cell => {
            if (cell === null || cell === undefined) return '';
            let str = cell.toString();
            if (str.includes(',') || str.includes('"') || str.includes('\n') || str.includes('\r')) {
                return '"' + str.replace(/"/g, '""') + '"';
            }
            return str;
        }).join(',');
    }).join('\n');
}

function parseSteps(text) {
    if (!text) return [];
    const lines = text.split(/\r?\n/);
    const steps = [];
    let currentStep = null;
    let currentNum = null;
    
    for (let line of lines) {
        const trimmed = line.trim();
        if (!trimmed || trimmed === '-----') continue;
        
        const match = trimmed.match(/^\s*(\d+)\s*[\.\)]/);
        if (match) {
            const num = parseInt(match[1], 10);
            if (currentNum === null || num !== currentNum) {
                if (currentStep !== null) {
                    steps.push(currentStep);
                }
                currentStep = trimmed;
                currentNum = num;
                continue;
            }
        }
        
        if (currentStep === null) {
            currentStep = trimmed;
            currentNum = null;
        } else {
            currentStep += '<br>' + trimmed;
        }
    }
    if (currentStep !== null) {
        steps.push(currentStep);
    }
    return steps;
}
