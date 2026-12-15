import { type DocumentData } from 'firebase-admin/firestore';
import { mirrorWrites, prefixText } from '../shared/searchMirror';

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

/** The list-row fields plus flat text copies of the array fields, which the text index needs. */
export const projectCatalogue = (catalogueDocument: DocumentData) => {
  const authorsText = (catalogueDocument.authors ?? []).join(' ');
  // The DDC number rides in `keywordsText`, which the text index already reads (no index change), both whole
  // and in parts (`823.914` and `823`, `914`), so a search finds it however the index splits at the dot.
  const ddc = String(catalogueDocument.ddc ?? '').trim();
  const ddcWords = [...new Set([ddc, ...ddc.split(/[^\p{L}\p{N}]+/u)])].filter(Boolean);
  const keywordsText = [...(catalogueDocument.keywords ?? []), ...ddcWords].join(' ');
  return {
    ...projectRow(catalogueDocument),
    // Not `language`: the text index reads that field as its language override and rejects null.
    bookLanguage: catalogueDocument.language ?? null,
    authorsText,
    keywordsText,
    prefixText: prefixText(
      catalogueDocument.title ?? '',
      catalogueDocument.subtitle ?? '',
      authorsText,
      catalogueDocument.publisher ?? '',
      keywordsText,
    ),
  };
};

// Each library collection's search mirror runs inside its one trigger (`audit.ts`), not a trigger of its own.
export const mirrorCatalogue = mirrorWrites(COLL, projectCatalogue);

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
