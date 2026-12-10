/**
 * Auto-fetches Banking PO / Clerk Mock Tests TWICE A MONTH directly into Firestore `mockTests`
 * under the single `Banking PO/Clerk 2026` folder (Homescreen > Mock Tests > Banking PO/Clerk 2026):
 *
 *   1) Quant (4 sub-folders x 15 bilingual PO-level Qs):
 *        - Quant / Speed Maths
 *        - Quant / Arithmetic (includes Variable-Based PO questions)
 *        - Quant / Advanced Maths
 *        - Quant / Data Interpretation (3 graph-backed DI sets with PNG chart images)
 *   2) Reasoning Ability (4 sub-folders x 15 bilingual PO-level Qs):
 *        - Reasoning Ability / Puzzles & Seating (3 sets x 5 Qs)
 *        - Reasoning Ability / Syllogism & Inequality
 *        - Reasoning Ability / Coding, Blood & Direction
 *        - Reasoning Ability / Input-Output & Critical
 *   3) English Language (4 sub-folders x 15 PO-level Qs with EN/HI explanations):
 *        - English Language / Reading Comprehension (3 passages x 5 Qs)
 *        - English Language / Cloze Test & Fillers
 *        - English Language / Error & Phrase Replacement
 *        - English Language / Para Jumbles & Connectors
 *
 * Schedule (fetch-banking-quant-mocks.yml):
 *   - Runs ONLY in the 1st and 3rd week of every month (Monday 9:30 AM IST, retries Wed & Fri for any skipped set).
 *   - Timer & marking: reads Admin Panel saved settings from `appConfig/bankingQuant`
 *     (overridable per run via DURATION_MINUTES / MARKS_PER_QUESTION / NEGATIVE_MARKS),
 *     falling back to 15 minutes, +1 mark, -0.25 negative marking.
 *   - Retention: auto-generated Banking mocks older than 2 months are automatically removed (manual tests are untouched).
 */
const core = require("./fetch-free-mcqs.js");
const { resolveWeek, shiftWeek } = require("./fetch-free-english.js");
const { weekLabel } = require("./fetch-free-weekly.js");
const quantGen = require("./banking-quant-generator.js");
const reGen = require("./banking-re-generator.js");

const { callGemini, istDateStr, dateMinusMonths, oneLine, sleep } = core;
const { QUANT_SUBFOLDERS, QUESTIONS_PER_SUBFOLDER, generateQuantSubfolder } = quantGen;
const { REASONING_SUBFOLDERS, ENGLISH_SUBFOLDERS, generateReasoningOrEnglishSubfolder } = reGen;

const ALL_SUBFOLDERS = [
  ...QUANT_SUBFOLDERS.map((s) => ({ ...s, subjectGroup: "quant", autoSource: "banking_quant" })),
  ...REASONING_SUBFOLDERS,
  ...ENGLISH_SUBFOLDERS,
];

const DEFAULT_FOLDER_NAME = process.env.BANKING_FOLDER_NAME || process.env.QUANT_FOLDER_NAME || "Banking PO/Clerk 2026";
const KEEP_MONTHS = process.env.QUANT_KEEP_MONTHS !== undefined ? Number(process.env.QUANT_KEEP_MONTHS) : 2;
const PREVIOUS_WEEKS = 6;
const PAUSE_BETWEEN_TESTS_MS = 4000;
const SHORT_MONTHS = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"];
const AUTO_SOURCES = ["banking_quant", "banking_reasoning", "banking_english"];

const DEFAULT_SETTINGS = {
  durationMinutes: 15,
  marksPerQuestion: 1,
  negativeMarks: 0.25,
};

const docIdFor = (subfolderId, weekKey, subjectGroup = "quant") =>
  subjectGroup === "quant"
    ? `auto_banking_quant_${subfolderId}_${weekKey}`
    : `auto_banking_${subfolderId}_${weekKey}`;

/** Parses optional numeric env override; returns null when blank or invalid. */
function parseOptionalNumber(raw, { min = 0, max = 1000, integer = false } = {}) {
  const s = String(raw == null ? "" : raw).trim();
  if (!s) return null;
  const n = Number(s);
  if (!Number.isFinite(n) || n < min || n > max) return null;
  return integer ? Math.round(n) : n;
}

/** Resolves exam settings: GitHub workflow input > Firestore appConfig/bankingQuant > DEFAULT_SETTINGS. */
async function loadTestSettings(db) {
  let saved = {};
  try {
    const snap = await db.collection("appConfig").doc("bankingQuant").get();
    if (snap.exists && snap.data()) saved = snap.data();
  } catch (err) {
    console.warn("Could not read appConfig/bankingQuant (using defaults):", err.message);
  }

  const savedDur = parseOptionalNumber(saved.durationMinutes, { min: 0, max: 300, integer: true });
  const savedMarks = parseOptionalNumber(saved.marksPerQuestion, { min: 0.25, max: 100 });
  const savedNeg = parseOptionalNumber(saved.negativeMarks, { min: 0, max: 100 });

  const envDur = parseOptionalNumber(process.env.DURATION_MINUTES, { min: 0, max: 300, integer: true });
  const envMarks = parseOptionalNumber(process.env.MARKS_PER_QUESTION, { min: 0.25, max: 100 });
  const envNeg = parseOptionalNumber(process.env.NEGATIVE_MARKS, { min: 0, max: 100 });

  const durationMinutes = envDur !== null ? envDur : savedDur !== null ? savedDur : DEFAULT_SETTINGS.durationMinutes;
  const marksPerQuestion = envMarks !== null ? envMarks : savedMarks !== null ? savedMarks : DEFAULT_SETTINGS.marksPerQuestion;
  const rawNeg = envNeg !== null ? envNeg : savedNeg !== null ? savedNeg : DEFAULT_SETTINGS.negativeMarks;
  const negativeMarks = Math.min(rawNeg, marksPerQuestion);

  return { durationMinutes, marksPerQuestion, negativeMarks };
}

/** "Speed Maths · Week 48 · 23 Nov – 29 Nov 2026" — matches Free MCQs / Mock Tests tile format. */
function formatTestTitle(subfolderName, week) {
  const fmt = (d, withYear) => {
    const [y, m, day] = d.split("-").map(Number);
    return `${day} ${SHORT_MONTHS[m - 1]}${withYear ? ` ${y}` : ""}`;
  };
  const sameYear = week.periodStart.slice(0, 4) === week.periodEnd.slice(0, 4);
  const wNum = Number(/W(\d+)$/.exec(week.weekKey)[1]);
  const range = `${fmt(week.periodStart, !sameYear)} – ${fmt(week.periodEnd, true)}`;
  return `${subfolderName} · Week ${wNum} · ${range}`;
}

/**
 * ALWAYS locks onto the single existing free "Banking PO/Clerk 2026" folder (or any "Banking PO/Clerk*" folder)
 * so duplicate Banking PO/Clerk folders are never created.
 */
async function ensureBankingFolder(db, admin, folderName = DEFAULT_FOLDER_NAME) {
  const norm = (s) => String(s || "").trim().toLowerCase().replace(/\s+/g, " ");
  const targetKey = norm(folderName);
  const baseKey = "banking po/clerk";
  const snap = await db.collection("mockTestFolders").get();

  const exactFree = [];
  const exactAny = [];
  const prefixFree = [];
  const prefixAny = [];

  for (const doc of snap.docs) {
    const data = doc.data() || {};
    const name = norm(data.examName);
    const isFree = !Array.isArray(data.batchIds) || data.batchIds.length === 0;
    if (name === targetKey) {
      (isFree ? exactFree : exactAny).push(doc);
    } else if (name.startsWith(baseKey) || name.replace(/\s*\/\s*/g, "/").startsWith(baseKey)) {
      (isFree ? prefixFree : prefixAny).push(doc);
    }
  }

  const pick = exactFree[0] || prefixFree[0] || exactAny[0] || prefixAny[0];
  if (pick) {
    console.log(`Locked onto existing Mock Tests folder "${pick.data().examName}" (id=${pick.id}).`);
    return pick.id;
  }

  const ref = await db.collection("mockTestFolders").add({
    examName: folderName.trim(),
    batchIds: [],
    createdAt: admin.firestore.FieldValue.serverTimestamp(),
  });
  console.log(`Created FREE Mock Tests folder "${folderName}" (id=${ref.id}).`);
  return ref.id;
}

/** Deletes only auto-generated Banking mocks (Quant, Reasoning, English) older than KEEP_MONTHS. */
async function purgeOldQuantMocks(db) {
  if (!KEEP_MONTHS || KEEP_MONTHS <= 0) return 0;
  const cutoff = dateMinusMonths(istDateStr(0), KEEP_MONTHS);
  let totalDeleted = 0;

  for (const srcTag of AUTO_SOURCES) {
    const snap = await db.collection("mockTests").where("autoSource", "==", srcTag).get();
    const stale = snap.docs.filter((d) => {
      const start = String((d.data() || {}).periodStart || "");
      return start && start < cutoff;
    });
    for (let i = 0; i < stale.length; i += 400) {
      const batch = db.batch();
      stale.slice(i, i + 400).forEach((d) => batch.delete(d.ref));
      await batch.commit();
    }
    if (stale.length) {
      totalDeleted += stale.length;
      console.log(`Deleted ${stale.length} ${srcTag} mock(s) older than ${cutoff}: ${stale.map((d) => d.id).join(", ")}`);
    }
  }
  return totalDeleted;
}

/** Reads previous 6 weeks' question texts for one sub-folder to avoid repeats. */
async function loadPreviousTexts(db, subfolder, week) {
  const refs = [];
  for (let k = 1; k <= PREVIOUS_WEEKS; k++) {
    refs.push(db.collection("mockTests").doc(docIdFor(subfolder.id, shiftWeek(week, -k).weekKey, subfolder.subjectGroup)));
  }
  const snaps = await db.getAll(...refs);
  const out = [];
  for (const s of snaps) {
    if (!s.exists) continue;
    for (const q of s.data().questions || []) {
      const t = oneLine(q && q.text);
      if (t) out.push(t);
    }
  }
  return out.slice(0, 40);
}

async function main() {
  const week = resolveWeek(process.env.WEEK);
  const GEMINI_KEY = process.env.GEMINI_API_KEY || "";
  const IMAGE_TOKEN = process.env.IMAGE_UPLOAD_TOKEN || "";
  if (!GEMINI_KEY) {
    console.error("GEMINI_API_KEY secret is missing. Add it in GitHub: Settings > Secrets and variables > Actions.");
    process.exit(1);
  }
  const admin = require("firebase-admin");
  admin.initializeApp({ credential: admin.credential.cert(JSON.parse(process.env.FIREBASE_SERVICE_ACCOUNT)) });
  const db = admin.firestore();

  const force = process.env.FORCE === "true";
  const notify = process.env.QUANT_NOTIFY !== "false";
  const onlySubj = String(process.env.ONLY_SUBJECT || "").trim().toLowerCase();
  const onlySub = String(process.env.ONLY_SUBFOLDER || "").trim().toLowerCase();
  const label = weekLabel(week);
  const settings = await loadTestSettings(db);

  console.log(
    `Building Banking PO/Clerk 2026 Mocks (Quant + Reasoning Ability + English Language) for ${week.weekKey} (${week.periodStart} to ${week.periodEnd}) | ` +
      `Settings: ${settings.durationMinutes} min, +${settings.marksPerQuestion} / -${settings.negativeMarks}.`
  );

  // 0) Retention cleanup (only auto-generated Banking mocks older than KEEP_MONTHS).
  await purgeOldQuantMocks(db);

  // 1) Resolve locked target Mock Tests folder ("Banking PO/Clerk 2026").
  const folderId = await ensureBankingFolder(db, admin);

  // 2) Select sub-folders to build.
  let targets = ALL_SUBFOLDERS;
  if (onlySubj) {
    targets = targets.filter((s) => s.subjectGroup === onlySubj);
  }
  if (onlySub) {
    targets = targets.filter((s) => s.id === onlySub);
  }
  if (!targets.length) {
    console.error(
      `No matching targets for ONLY_SUBJECT="${onlySubj}", ONLY_SUBFOLDER="${onlySub}". ` +
        `Subjects: quant, reasoning, english. Subfolders: ${ALL_SUBFOLDERS.map((s) => s.id).join(", ")}`
    );
    process.exit(1);
  }

  let newTests = 0;
  let failed = 0;

  for (const sub of targets) {
    const id = docIdFor(sub.id, week.weekKey, sub.subjectGroup);
    const ref = db.collection("mockTests").doc(id);
    if (!force) {
      const snap = await ref.get();
      if (snap.exists) {
        console.log(`${id}: already exists, skipped.`);
        continue;
      }
    }

    if (sub.id === "data_interpretation" && !IMAGE_TOKEN) {
      console.error("IMAGE_UPLOAD_TOKEN secret is missing: required to upload DI Graph PNG images to ysh-images.");
      failed++;
      continue;
    }

    console.log(`${id} (${sub.subject}): generating ${QUESTIONS_PER_SUBFOLDER} PO/Clerk-level questions...`);
    const previous = await loadPreviousTexts(db, sub, week);
    const questions =
      sub.subjectGroup === "quant"
        ? await generateQuantSubfolder({
            subfolder: sub,
            periodKey: week.weekKey,
            periodLabel: label,
            previous,
            key: GEMINI_KEY,
            callGemini,
            imageToken: IMAGE_TOKEN,
          })
        : await generateReasoningOrEnglishSubfolder({
            subfolder: sub,
            periodKey: week.weekKey,
            periodLabel: label,
            previous,
            key: GEMINI_KEY,
            callGemini,
          });

    if (questions.length < QUESTIONS_PER_SUBFOLDER) {
      failed++;
      console.error(`${id}: only ${questions.length}/${QUESTIONS_PER_SUBFOLDER} verified question(s) — not published.`);
      continue;
    }

    await ref.set({
      folderId,
      title: formatTestTitle(sub.name, week),
      subject: sub.subject,
      examStage: "",
      durationMinutes: settings.durationMinutes,
      marksPerQuestion: settings.marksPerQuestion,
      negativeMarks: settings.negativeMarks,
      questions,
      autoGenerated: true,
      autoSource: sub.autoSource,
      subfolderId: sub.id,
      weekKey: week.weekKey,
      periodStart: week.periodStart,
      periodEnd: week.periodEnd,
      level: "Moderate to Hard (Banking PO/Clerk)",
      createdAt: admin.firestore.FieldValue.serverTimestamp(),
    });
    newTests++;
    console.log(`${id}: published (${questions.length} verified questions into folder ${folderId}).`);
    await sleep(PAUSE_BETWEEN_TESTS_MS);
  }

  // 3) Light up the "Mock Tests" red dot on Homescreen + queue bilingual push notification.
  if (newTests > 0) {
    try {
      await db.collection("appConfig").doc("main").set(
        { newMocksAt: admin.firestore.FieldValue.serverTimestamp() },
        { merge: true }
      );
      console.log("Updated appConfig/main.newMocksAt.");
    } catch (err) {
      console.warn("Could not update appConfig/main.newMocksAt:", err.message);
    }

    if (notify) {
      try {
        await db.collection("notifications").add({
          title: "📝 New Banking PO/Clerk Mocks! / नए Banking PO/Clerk मॉक्स!",
          body: "New Quant, Reasoning Ability & English Language PO/Clerk mocks (15 Qs each) are live in Mock Tests > Banking PO/Clerk 2026.",
          sent: false,
          sentAt: admin.firestore.FieldValue.serverTimestamp(),
        });
        console.log("Queued Banking PO/Clerk push notification.");
      } catch (err) {
        console.warn("Notification skipped:", err.message);
      }
    }
  }

  console.log(`Done: ${newTests} new Banking mock(s) published for ${week.weekKey}, ${failed} failed.`);
  return failed;
}

module.exports = {
  ALL_SUBFOLDERS,
  docIdFor,
  formatTestTitle,
  ensureBankingFolder,
  purgeOldQuantMocks,
  loadTestSettings,
  parseOptionalNumber,
  DEFAULT_FOLDER_NAME,
  DEFAULT_SETTINGS,
};

if (require.main === module) {
  main()
    .then((failed) => process.exit(failed > 0 ? 1 : 0))
    .catch((err) => {
      console.error("fetch-banking-quant-mocks failed:", err.message);
      process.exit(1);
    });
}
