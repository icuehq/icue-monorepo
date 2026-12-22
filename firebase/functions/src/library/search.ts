import { type DocumentData, getFirestore, type Timestamp } from 'firebase-admin/firestore';
import type { Change } from '../shared/audit';
import { applyChange, mirrorWrites, prefixText, sameProjection } from '../shared/searchMirror';

export { prefixText };

/** Catalogue search mirror (FRS 11.4): same pattern as inventory items (architecture §10). */
const COLL = 'libraryCatalogue';
const ROW = [
  'title',
  'subtitle',
  'authors',
  'publisher',
  'ddc',
  'year',
  'categoryId',
  'classIds',
  'libraryIds',
  'copyCount',
  'availableCopies',
  'status',
  'createdAt',
] as const;
/** The text index covers title, subtitle, authorsText, publisher, keywordsText and prefixText (`firebase/scripts/create-search-index.sh`). */

const projectRow = (catalogueDocument: DocumentData) =>
  Object.fromEntries(ROW.map((field) => [field, catalogueDocument[field] ?? null]));

/** A code as the text index may see it: whole, and in parts (`823.914` and `823`, `914`; `ACC-12` and `ACC`, `12`). */
const codeWords = (...codes: string[]) => [
  ...new Set(codes.flatMap((code) => [code, ...code.split(/[^\p{L}\p{N}]+/u)]).filter(Boolean)),
];

/**
 * The list-row fields plus flat text copies of the array fields, which the text index needs.
 * [accessionNumbers] are those of the title's copies.
 */
export const projectCatalogue = (
  catalogueDocument: DocumentData,
  accessionNumbers: string[] = [],
) => {
  const authorsText = (catalogueDocument.authors ?? []).join(' ');
  // The DDC and accession numbers ride in `keywordsText`, which the text index already reads (no index change).
  // Accession numbers stay out of `prefixText`: 123 must not find 1234.
  const keywords = [
    ...(catalogueDocument.keywords ?? []),
    ...codeWords(String(catalogueDocument.ddc ?? '').trim()),
  ];
  return {
    ...projectRow(catalogueDocument),
    // Not `language`: the text index reads that field as its language override and rejects null.
    bookLanguage: catalogueDocument.language ?? null,
    authorsText,
    keywordsText: [...keywords, ...codeWords(...accessionNumbers)].join(' '),
    prefixText: prefixText(
      catalogueDocument.title ?? '',
      catalogueDocument.subtitle ?? '',
      authorsText,
      catalogueDocument.publisher ?? '',
      keywords.join(' '),
    ),
  };
};

/** The accession numbers of each title's copies, for up to 30 titles (one `in` query). */
export async function accessionNumbersByTitle(branchPath: string, titleIds: string[]) {
  const copies = await getFirestore()
    .collection(`${branchPath}/libraryCopies`)
    .where('catalogueId', 'in', titleIds)
    .select('catalogueId', 'accessionNumber')
    .get();
  return groupAccessionNumbers(copies.docs);
}

export function groupAccessionNumbers(copies: FirebaseFirestore.QueryDocumentSnapshot[]) {
  const numbers = new Map<string, string[]>();
  for (const copy of copies) {
    const number = copy.get('accessionNumber') as string | undefined;
    if (!number) continue;
    const titleId = copy.get('catalogueId') as string;
    numbers.set(titleId, [...(numbers.get(titleId) ?? []), number]);
  }
  return numbers;
}

async function mirrorTitle(
  branchPath: string,
  titleId: string,
  title: DocumentData | undefined,
  changedAt: Timestamp | undefined,
) {
  const numbers = title
    ? (await accessionNumbersByTitle(branchPath, [titleId])).get(titleId)
    : undefined;
  await applyChange(
    COLL,
    (data) => projectCatalogue(data, numbers),
    branchPath,
    titleId,
    title,
    changedAt,
  );
}

/** A title write; added and deleted copies arrive here too, as they change its `copyCount`. */
export async function mirrorCatalogue({ branchPath, docId, before, after, changedAt }: Change) {
  if (!sameProjection(projectCatalogue, before, after))
    await mirrorTitle(branchPath, docId, after, changedAt);
}

/** An edited accession number changes the copy only, so its title is mirrored again from here. */
export async function mirrorAccessionNumber({ branchPath, before, after, changedAt }: Change) {
  if (!after || before?.accessionNumber === after.accessionNumber) return;
  const titleId = after.catalogueId as string;
  const title = await getFirestore().doc(`${branchPath}/${COLL}/${titleId}`).get();
  await mirrorTitle(branchPath, titleId, title.data(), changedAt);
}

// Each library collection's search mirror runs inside its one trigger (`audit.ts`), not a trigger of its own.
/** Issue Books search mirror (loans): whole words of the book title, member name or admission number. */
const LOANS = 'libraryLoans';
const LOAN_TEXT = ['bookTitle', 'memberName', 'admissionNumber'];

const LOAN_ROW = [...LOAN_TEXT, 'libraryId', 'status', 'dueDate', 'issuedDate'];

/** The [row] fields of [document] plus `prefixText` of its [text] fields, so a half-typed word matches. */
const mirrorRow = (document: DocumentData, row: string[], text: string[]) => ({
  ...Object.fromEntries(row.map((field) => [field, document[field] ?? null])),
  prefixText: prefixText(...text.map((field) => document[field] ?? '')),
});

export const projectLoan = (loan: DocumentData) => mirrorRow(loan, LOAN_ROW, LOAN_TEXT);

export const mirrorLoans = mirrorWrites(LOANS, projectLoan);

/** Lost & Damaged search mirror (incidents): whole words of the book title, member name or admission number. */
const INCIDENTS = 'libraryIncidents';
const INCIDENT_ROW = [...LOAN_TEXT, 'libraryId', 'status', 'type', 'createdAt'];

export const projectIncident = (incident: DocumentData) =>
  mirrorRow(incident, INCIDENT_ROW, LOAN_TEXT);

export const mirrorIncidents = mirrorWrites(INCIDENTS, projectIncident);

/**
 * Members search mirror: whole words or typed prefixes of the member's name or admission number. `onLoan`
 * is flattened from `activeLoans` because the mirror filters only by equality.
 */
const MEMBERS = 'libraryMembers';

export const projectMember = (member: DocumentData) => ({
  name: member.name ?? null,
  admissionNumber: member.admissionNumber ?? null,
  personErpId: member.personErpId ?? null,
  memberType: member.memberType ?? null,
  libraryIds: member.libraryIds ?? [],
  blocked: member.blocked ?? false,
  createdAt: member.createdAt ?? null,
  onLoan: (member.activeLoans ?? 0) > 0,
  prefixText: prefixText(member.name ?? '', member.admissionNumber ?? ''),
});

export const mirrorMembers = mirrorWrites(MEMBERS, projectMember);

/** Fines search mirror: whole words or typed prefixes of the member name, admission number, book title or accession no. */
const FINES = 'libraryFines';
const FINE_TEXT = ['memberName', 'admissionNumber', 'bookTitle', 'barcode'];
const FINE_ROW = [...FINE_TEXT, 'libraryId', 'status', 'type', 'createdAt'];

export const projectFine = (fine: DocumentData) => mirrorRow(fine, FINE_ROW, FINE_TEXT);

export const mirrorFines = mirrorWrites(FINES, projectFine);
