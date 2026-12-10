/**
 * Bilingual Banking PO / Clerk Reasoning Ability & English Language mock generator (Moderate to Hard, PO/Clerk exam level).
 *
 * Mirrors banking-quant-generator.js in format, difficulty, and verification:
 *   - 15 verified MCQs per sub-folder (same count, 4 options A-D, 15 min, +1 / -0.25)
 *   - Reasoning Ability (4 sub-folders, bilingual English + Hindi):
 *       1. Reasoning Ability / Puzzles & Seating        (3 PO-level sets x 5 Qs = 15 Qs)
 *       2. Reasoning Ability / Syllogism & Inequality   (15 Qs)
 *       3. Reasoning Ability / Coding, Blood & Direction (15 Qs)
 *       4. Reasoning Ability / Input-Output & Critical  (15 Qs)
 *   - English Language (4 sub-folders, English Qs + bilingual EN/HI explanations):
 *       1. English Language / Reading Comprehension     (3 PO-level passages x 5 Qs = 15 Qs)
 *       2. English Language / Cloze Test & Fillers      (1 Cloze x 5 Qs + 10 Fillers/Word Swap = 15 Qs)
 *       3. English Language / Error & Phrase Replacement (15 Qs)
 *       4. English Language / Para Jumbles & Connectors (15 Qs)
 *
 * Every question passes:
 *   1) Local validator (4 unique options, clean text, Devanagari check where bilingual, deterministic A/B/C/D shuffle)
 *   2) Check A: Strict Logic / Grammar Auditor
 *   3) Check B: Independent Blind Re-Solver (must match correctIndex without seeing key or explanation)
 */
const { seededRandom } = require("./free-mcq-topics.js");
const { parseJsonLoose } = require("./banking-quant-generator.js");

const LETTERS = ["A", "B", "C", "D"];
const QUESTIONS_PER_SUBFOLDER = 15;
const MAX_ROUNDS = 4;
const GEN_TEMPERATURE = 0.35;

const REASONING_SUBFOLDERS = [
  {
    id: "reasoning_puzzles",
    subjectGroup: "reasoning",
    autoSource: "banking_reasoning",
    bilingual: true,
    passageSets: 3,
    name: "Puzzles & Seating",
    subject: "Reasoning Ability / Puzzles & Seating",
    emoji: "🧩",
    description: "Floor-Flat, Box/Month-Date & Linear/Circular Seating Arrangement with Variables — IBPS PO / SBI PO Moderate to Hard",
  },
  {
    id: "reasoning_syllogism_ineq",
    subjectGroup: "reasoning",
    autoSource: "banking_reasoning",
    bilingual: true,
    passageSets: 0,
    name: "Syllogism & Inequality",
    subject: "Reasoning Ability / Syllogism & Inequality",
    emoji: "⚖️",
    description: "Only a Few / Possibility / Reverse Syllogism + Coded & Direct Inequality — IBPS PO / SBI PO Level",
  },
  {
    id: "reasoning_coding_blood",
    subjectGroup: "reasoning",
    autoSource: "banking_reasoning",
    bilingual: true,
    passageSets: 0,
    name: "Coding, Blood & Direction",
    subject: "Reasoning Ability / Coding, Blood & Direction",
    emoji: "🔐",
    description: "New-Pattern / Chinese Coding-Decoding, Coded Blood Relations, Multi-Step Direction Sense & Alphanumeric Series",
  },
  {
    id: "reasoning_io_critical",
    subjectGroup: "reasoning",
    autoSource: "banking_reasoning",
    bilingual: true,
    passageSets: 0,
    name: "Input-Output & Critical",
    subject: "Reasoning Ability / Input-Output & Critical",
    emoji: "🧠",
    description: "Machine Input-Output, Data Sufficiency (2 Statements), Order & Ranking, Statement-Assumption / Inference / Course of Action",
  },
];

const ENGLISH_SUBFOLDERS = [
  {
    id: "english_rc",
    subjectGroup: "english",
    autoSource: "banking_english",
    bilingual: false,
    passageSets: 3,
    name: "Reading Comprehension",
    subject: "English Language / Reading Comprehension",
    emoji: "📖",
    description: "3 Banking/Economy/Policy Reading Comprehension Passages (5 Qs each): Inference, Tone, Main Idea, Vocab-in-Context & True/False",
  },
  {
    id: "english_cloze_fillers",
    subjectGroup: "english",
    autoSource: "banking_english",
    bilingual: false,
    passageSets: 0,
    name: "Cloze Test & Fillers",
    subject: "English Language / Cloze Test & Fillers",
    emoji: "✍️",
    description: "Banking PO Cloze Passages, Double/Triple Fillers, Contextual Vocabulary & Word Swap / Usage",
  },
  {
    id: "english_error_phrase",
    subjectGroup: "english",
    autoSource: "banking_english",
    bilingual: false,
    passageSets: 0,
    name: "Error & Phrase Replacement",
    subject: "English Language / Error & Phrase Replacement",
    emoji: "🔍",
    description: "Multi-Part Error Spotting, Phrase Replacement / Sentence Improvement & Correct Sentence Identification — IBPS PO / SBI PO",
  },
  {
    id: "english_parajumbles",
    subjectGroup: "english",
    autoSource: "banking_english",
    bilingual: false,
    passageSets: 0,
    name: "Para Jumbles & Connectors",
    subject: "English Language / Para Jumbles & Connectors",
    emoji: "🔗",
    description: "Sentence Rearrangement / Para Jumbles, Sentence Starters & Connectors, Match the Columns & Odd Sentence Out",
  },
];

const ALL_RE_SUBFOLDERS = [...REASONING_SUBFOLDERS, ...ENGLISH_SUBFOLDERS];

const hasDevanagari = (s) => /[\u0900-\u097F]/.test(String(s || ""));
const oneLine = (s) => String(s == null ? "" : s).replace(/\s+/g, " ").trim();

function tidyMultiline(s) {
  return String(s == null ? "" : s)
    .replace(/\r/g, "")
    .split("\n")
    .map((line) => line.replace(/[ \t]+/g, " ").trim())
    .join("\n")
    .replace(/\n{3,}/g, "\n\n")
    .trim();
}

function hasRawLatex(s) {
  return /\\(frac|sqrt|times|div|pm|le|ge|neq|alpha|beta|theta|pi|sum|int)\b|\$\$/.test(String(s || ""));
}

function cleanQuestion(item, { bilingual, passage = "", passageHi = "", rnd }) {
  if (!item || typeof item !== "object") return null;
  const text = tidyMultiline(item.text || item.question || "");
  const textHi = bilingual ? tidyMultiline(item.textHi || "") : "";
  const rawOpts = Array.isArray(item.options) ? item.options.map(oneLine) : [];
  const rawOptsHi = bilingual && Array.isArray(item.optionsHi) ? item.optionsHi.map(oneLine) : [];
  const ci = Number(item.correctIndex);
  const explanation = tidyMultiline(item.explanation || "");
  const explanationHi = tidyMultiline(item.explanationHi || "");

  if (text.length < 12 || rawOpts.length !== 4 || !Number.isInteger(ci) || ci < 0 || ci > 3) return null;
  if (rawOpts.some((o) => !o || o.length > 220)) return null;
  if (new Set(rawOpts.map((o) => o.toLowerCase())).size !== 4) return null;
  if (!explanation || explanation.length < 12) return null;
  if (hasRawLatex(text) || rawOpts.some(hasRawLatex) || hasRawLatex(explanation)) return null;

  if (bilingual) {
    if (textHi.length < 8 || !hasDevanagari(textHi)) return null;
    if (rawOptsHi.length !== 4 || rawOptsHi.some((o) => !o)) return null;
    if (!explanationHi || !hasDevanagari(explanationHi)) return null;
  }

  // Deterministic shuffle so correctIndex is balanced across A/B/C/D.
  const order = [0, 1, 2, 3];
  for (let i = order.length - 1; i > 0; i--) {
    const j = Math.floor((rnd ? rnd() : Math.random()) * (i + 1));
    [order[i], order[j]] = [order[j], order[i]];
  }
  const options = order.map((idx) => rawOpts[idx]);
  const optionsHi = bilingual ? order.map((idx) => rawOptsHi[idx]) : [];
  const correctIndex = order.indexOf(ci);

  const out = {
    text,
    options,
    correctIndex,
    explanation,
    explanationHi: explanationHi && hasDevanagari(explanationHi) ? explanationHi : "",
  };
  if (bilingual) {
    out.textHi = textHi;
    out.optionsHi = optionsHi;
  } else {
    out.textHi = "";
    out.optionsHi = [];
  }
  if (passage) {
    out.passage = passage;
    out.passageHi = bilingual ? passageHi : "";
  }
  return out;
}

function getReasoningPuzzleSpecs(periodKey) {
  const weekNum = Number((/W(\d+)$/.exec(String(periodKey || "")) || [])[1]) || 1;
  const third = weekNum % 2 === 0 ? "Linear / Parallel Row Seating (10 persons facing North & South)" : "Circular / Square Table Seating (8 persons, some facing inside & some outside, with a variable)";
  return [
    { id: "floor_flat", label: "Floor-and-Flat or 8-Floor Building Puzzle with Variable" },
    { id: "month_box", label: "Month-Date Scheduling or 8-Box Stack Puzzle with Variable" },
    { id: "seating", label: third },
  ];
}

function getRcPassageSpecs(periodKey) {
  const weekNum = Number((/W(\d+)$/.exec(String(periodKey || "")) || [])[1]) || 1;
  const themes = [
    "Indian Banking, Digital Payments (UPI / CBDC) & Financial Inclusion",
    "Monetary Policy, Inflation, RBI Regulations & Credit Growth",
    "Climate Finance, Renewable Energy Transition & Sustainable Economy",
    "Artificial Intelligence in Finance, Cybersecurity & Data Privacy",
    "Global Supply Chains, MSME Growth & Export Competitiveness",
    "Education Technology, Workforce Reskilling & Demographic Dividend",
  ];
  const base = (weekNum * 3) % themes.length;
  return [0, 1, 2].map((k) => ({
    id: `rc_${k + 1}`,
    label: themes[(base + k) % themes.length],
  }));
}

function buildPassageSetPrompt({ subfolder, spec, periodLabel, previous, n }) {
  const avoid = previous.length ? `\nAvoid repeating these recent questions:\n- ${previous.slice(0, 15).join("\n- ")}\n` : "";
  if (subfolder.subjectGroup === "reasoning") {
    return `You are a senior IBPS PO / SBI PO Mains Reasoning paper setter.
Create ONE original, airtight, uniquely solvable Moderate-to-Hard Banking PO Reasoning puzzle set for ${periodLabel}.
Puzzle type: ${spec.label}
${avoid}
Rules:
1. The puzzle MUST have a SINGLE unique solution with zero ambiguity or contradiction.
2. Provide the complete Directions / Puzzle clues in BOTH clean English ("passage") and natural Devanagari Hindi ("passageHi").
3. Create ${n} distinct MCQs based ONLY on this puzzle (each with 4 unique options, bilingual English + Hindi, and crisp step-by-step explanation in English & Hindi).
4. Plain Unicode text only (no LaTeX, no markdown fences).

Return STRICT JSON object:
{
  "passage": "Directions: Study the following information carefully...\\n...",
  "passageHi": "निर्देश: निम्नलिखित जानकारी का ध्यानपूर्वक अध्ययन करें...\\n...",
  "questions": [
    {
      "text": "English question?",
      "textHi": "हिंदी प्रश्न?",
      "options": ["opt1", "opt2", "opt3", "opt4"],
      "optionsHi": ["विकल्प1", "विकल्प2", "विकल्प3", "विकल्प4"],
      "correctIndex": 0,
      "explanation": "Concise step-by-step solution in English.",
      "explanationHi": "हिंदी में स्पष्ट व्याख्या।"
    }
  ]
}`;
  }
  return `You are a senior IBPS PO / SBI PO English Language paper setter.
Create ONE original, exam-standard Banking PO Reading Comprehension passage (220–280 words) for ${periodLabel}.
Theme: ${spec.label}
${avoid}
Rules:
1. Passage must be cohesive, analytical, and authentic to SBI PO / IBPS PO exams.
2. Create ${n} distinct MCQs (mix of Inference, Main Idea, Author's Tone, True/False per passage, and Contextual Synonym/Antonym with the target word clearly quoted).
3. Questions & options MUST be in clean English. Explanations MUST be in English ("explanation") plus helpful Hindi meaning/explanation ("explanationHi" in Devanagari).
4. Plain text only (no LaTeX, no markdown fences).

Return STRICT JSON object:
{
  "passage": "Directions: Read the following passage carefully and answer the questions given below.\\n\\n...",
  "questions": [
    {
      "text": "Question in English?",
      "options": ["opt1", "opt2", "opt3", "opt4"],
      "correctIndex": 0,
      "explanation": "Clear explanation in English.",
      "explanationHi": "हिंदी में स्पष्ट व्याख्या।"
    }
  ]
}`;
}

function buildStandalonePrompt({ subfolder, periodLabel, previous, n }) {
  const avoid = previous.length ? `\nDo NOT repeat these recent questions:\n- ${previous.slice(0, 20).join("\n- ")}\n` : "";
  if (subfolder.bilingual) {
    return `You are a senior IBPS PO / SBI PO / RRB PO Reasoning Ability paper setter.
Generate ${n} original Moderate-to-Hard Banking PO/Clerk level MCQs for ${periodLabel}.
Sub-folder: ${subfolder.name}
Topics to cover evenly: ${subfolder.description}
${avoid}
Rules:
1. Every question MUST be 100% logically airtight with ONE unambiguous correct answer among 4 distinct options.
2. Provide complete bilingual English + natural Devanagari Hindi for text, options, and step-by-step explanation.
3. Plain Unicode text only (no raw LaTeX, no markdown fences).

Return STRICT JSON array of ${n} objects:
[
  {
    "text": "English question (include Statements & Conclusions clearly with newlines if needed)",
    "textHi": "हिंदी में वही पूरा प्रश्न",
    "options": ["Option 1", "Option 2", "Option 3", "Option 4"],
    "optionsHi": ["विकल्प 1", "विकल्प 2", "विकल्प 3", "विकल्प 4"],
    "correctIndex": 0,
    "explanation": "Step-by-step logical explanation in English.",
    "explanationHi": "हिंदी में स्पष्ट व्याख्या।"
  }
]`;
  }
  return `You are a senior IBPS PO / SBI PO / RRB PO English Language paper setter.
Generate ${n} original Moderate-to-Hard Banking PO/Clerk level MCQs for ${periodLabel}.
Sub-folder: ${subfolder.name}
Topics to cover evenly: ${subfolder.description}
${avoid}
Rules:
1. Every question MUST be grammatically and contextually airtight with strictly ONE correct answer among 4 distinct options.
2. Questions & options MUST be in clean English (authentic Banking exam format).
3. Explanations MUST be in English ("explanation") AND include a concise Devanagari Hindi explanation ("explanationHi") to help Hindi-medium aspirants.
4. Plain text only (no raw LaTeX, no markdown fences).

Return STRICT JSON array of ${n} objects:
[
  {
    "text": "Complete Banking PO English question...",
    "options": ["Option 1", "Option 2", "Option 3", "Option 4"],
    "correctIndex": 0,
    "explanation": "Clear grammar/context explanation in English.",
    "explanationHi": "हिंदी में स्पष्ट व्याख्या।"
  }
]`;
}

async function verifyBatch(candidates, { subfolder, key, callGemini }) {
  if (!candidates.length) return [];
  const sample = candidates.map((q, i) => ({
    i,
    ...(q.passage ? { passage: q.passage } : {}),
    text: q.text,
    options: q.options,
  }));

  // Check A: Strict Auditor (verifies uniqueness, accuracy, and no flawed clues/grammar)
  const auditItems = candidates.map((q, i) => ({
    i,
    ...(q.passage ? { passage: q.passage } : {}),
    text: q.text,
    options: q.options,
    answer: LETTERS[q.correctIndex],
    explanation: q.explanation,
  }));

  const auditPrompt = `You are a ruthless Banking PO exam quality auditor (${subfolder.subject}).
Inspect each question below. Mark "ok": true ONLY if:
- All facts/clues/grammar are 100% consistent and unambiguous.
- Exactly ONE option is undeniably correct and matches "answer".
- No contradictory conditions or broken logic.
Return STRICT JSON array: [{"i":0,"ok":true}, ...]

Questions:
${JSON.stringify(auditItems)}`;

  // Check B: Independent Blind Re-Solver (no answer key shown)
  const solvePrompt = `Solve each Banking PO ${subfolder.subject} question independently from scratch.
Return STRICT JSON array with ONLY the best option letter ("A","B","C","D"):
[{"i":0,"ans":"A"}, ...]

Questions:
${JSON.stringify(sample)}`;

  try {
    const [auditRaw, solveRaw] = await Promise.all([
      callGemini(auditPrompt, key, 0.1),
      callGemini(solvePrompt, key, 0.1),
    ]);
    const auditArr = parseJsonLoose(auditRaw);
    const solveArr = parseJsonLoose(solveRaw);
    const okMap = new Map();
    if (Array.isArray(auditArr)) {
      for (const a of auditArr) if (a && typeof a.i === "number") okMap.set(a.i, a.ok === true);
    }
    const solveMap = new Map();
    if (Array.isArray(solveArr)) {
      for (const s of solveArr) {
        if (s && typeof s.i === "number") {
          const idx = LETTERS.indexOf(String(s.ans || "").trim().toUpperCase());
          if (idx >= 0) solveMap.set(s.i, idx);
        }
      }
    }
    return candidates.filter((q, i) => okMap.get(i) === true && solveMap.get(i) === q.correctIndex);
  } catch (err) {
    console.warn(`  [${subfolder.id}] verification call failed: ${err.message}`);
    return [];
  }
}

async function generatePassageSubfolder({ subfolder, periodKey, periodLabel, previous, key, callGemini, target = QUESTIONS_PER_SUBFOLDER }) {
  const rnd = seededRandom(`banking_${subfolder.id}|${periodKey}`);
  const specs = subfolder.subjectGroup === "reasoning" ? getReasoningPuzzleSpecs(periodKey) : getRcPassageSpecs(periodKey);
  const perSet = 5;
  const all = [];

  for (let sIdx = 0; sIdx < specs.length && all.length < target; sIdx++) {
    const spec = specs[sIdx];
    const setQs = [];
    const seen = new Set([...previous, ...all.map((q) => q.text)].map((t) => oneLine(t).toLowerCase()));

    for (let round = 1; round <= MAX_ROUNDS && setQs.length < perSet; round++) {
      try {
        const ask = Math.max(perSet + 3, 8);
        console.log(`  [${subfolder.id}/${spec.id}] round ${round}: generating passage + ${ask} candidates...`);
        const prompt = buildPassageSetPrompt({
          subfolder,
          spec,
          periodLabel,
          previous: [...previous, ...all.map((q) => q.text)],
          n: ask,
        });
        const raw = await callGemini(prompt, key, GEN_TEMPERATURE);
        const parsed = parseJsonLoose(raw);
        const passage = tidyMultiline(parsed?.passage || "");
        const passageHi = subfolder.bilingual ? tidyMultiline(parsed?.passageHi || "") : "";
        const rawQs = Array.isArray(parsed?.questions) ? parsed.questions : [];
        if (passage.length < 60 || (subfolder.bilingual && !hasDevanagari(passageHi)) || rawQs.length < perSet) {
          console.warn(`  [${subfolder.id}/${spec.id}] round ${round}: incomplete passage/questions, retrying.`);
          continue;
        }
        const cleaned = [];
        for (const item of rawQs) {
          const q = cleanQuestion(item, { bilingual: subfolder.bilingual, passage, passageHi, rnd });
          if (!q) continue;
          const k = q.text.toLowerCase();
          if (seen.has(k)) continue;
          seen.add(k);
          cleaned.push(q);
        }
        if (cleaned.length < perSet) continue;
        const verified = await verifyBatch(cleaned, { subfolder, key, callGemini });
        if (verified.length >= perSet) {
          setQs.push(...verified.slice(0, perSet));
          console.log(`  [${subfolder.id}/${spec.id}] round ${round}: verified ${verified.length}/${cleaned.length} -> set complete (${setQs.length}/${perSet}).`);
        } else {
          console.warn(`  [${subfolder.id}/${spec.id}] round ${round}: only ${verified.length}/${perSet} verified, retrying fresh set.`);
        }
      } catch (err) {
        console.warn(`  [${subfolder.id}/${spec.id}] round ${round} failed: ${err.message}`);
      }
    }
    if (setQs.length < perSet) return [];
    all.push(...setQs.slice(0, perSet));
  }
  return all.length >= target ? all.slice(0, target) : [];
}

async function generateStandaloneSubfolder({ subfolder, periodKey, periodLabel, previous, key, callGemini, target = QUESTIONS_PER_SUBFOLDER }) {
  const rnd = seededRandom(`banking_${subfolder.id}|${periodKey}`);
  const out = [];
  const seen = new Set(previous.map((t) => oneLine(t).toLowerCase()));

  for (let round = 1; round <= MAX_ROUNDS && out.length < target; round++) {
    try {
      const need = target - out.length;
      const ask = Math.min(20, need + 6);
      console.log(`  [${subfolder.id}] round ${round}: requesting ${ask} candidates (have ${out.length}/${target})...`);
      const prompt = buildStandalonePrompt({
        subfolder,
        periodLabel,
        previous: [...previous, ...out.map((q) => q.text)],
        n: ask,
      });
      const raw = await callGemini(prompt, key, GEN_TEMPERATURE);
      const parsed = parseJsonLoose(raw);
      const arr = Array.isArray(parsed) ? parsed : Array.isArray(parsed?.questions) ? parsed.questions : [];
      const cleaned = [];
      for (const item of arr) {
        const q = cleanQuestion(item, { bilingual: subfolder.bilingual, rnd });
        if (!q) continue;
        const k = q.text.toLowerCase();
        if (seen.has(k)) continue;
        seen.add(k);
        cleaned.push(q);
      }
      if (!cleaned.length) continue;
      const verified = await verifyBatch(cleaned, { subfolder, key, callGemini });
      for (const q of verified) {
        if (out.length < target) out.push(q);
      }
      console.log(`  [${subfolder.id}] round ${round}: cleaned=${cleaned.length}, verified=${verified.length}, total=${out.length}/${target}`);
    } catch (err) {
      console.warn(`  [${subfolder.id}] round ${round} failed: ${err.message}`);
    }
  }
  return out.length >= target ? out.slice(0, target) : [];
}

async function generateReasoningOrEnglishSubfolder({ subfolder, periodKey, periodLabel, previous = [], key, callGemini }) {
  if (subfolder.passageSets > 0) {
    return generatePassageSubfolder({ subfolder, periodKey, periodLabel, previous, key, callGemini });
  }
  return generateStandaloneSubfolder({ subfolder, periodKey, periodLabel, previous, key, callGemini });
}

module.exports = {
  REASONING_SUBFOLDERS,
  ENGLISH_SUBFOLDERS,
  ALL_RE_SUBFOLDERS,
  QUESTIONS_PER_SUBFOLDER,
  cleanQuestion,
  generateReasoningOrEnglishSubfolder,
};
