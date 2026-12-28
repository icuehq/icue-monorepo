import { auditClientChanges, auditClientWrites } from '../shared/audit';
import { noticeFine, noticeIncident, noticeLoan } from './notices';
import {
  mirrorAccessionNumber,
  mirrorCatalogue,
  mirrorFines,
  mirrorIncidents,
  mirrorLoans,
  mirrorMembers,
} from './search';
import { recordStats } from './stats';

const withStats = (collection: string) => (change: Parameters<typeof recordStats>[1]) =>
  recordStats(collection, change);

// One trigger per library collection: the audit entry, then its extras (notices, analytics summary, search
// mirror), so a write starts one function.
export const auditLibraryCatalogue = auditClientWrites(
  'libraryCatalogue',
  withStats('libraryCatalogue'),
  mirrorCatalogue,
);
// No trigger on copy creates: new copies are counted by `auditLibraryBooks`, once per acquisition record.
const copyChanges = auditClientChanges(
  'libraryCopies',
  withStats('libraryCopies'),
  mirrorAccessionNumber,
);
export const auditLibraryCopyUpdates = copyChanges.updated;
export const auditLibraryCopyDeletes = copyChanges.deleted;
export const auditLibraryBooks = auditClientWrites('libraryBooks', withStats('libraryBooks'));
export const auditLibraryMembers = auditClientWrites(
  'libraryMembers',
  withStats('libraryMembers'),
  mirrorMembers,
);
export const auditLibraryPolicies = auditClientWrites('libraryBorrowingPolicies');
export const auditLibraryLoans = auditClientWrites(
  'libraryLoans',
  noticeLoan,
  withStats('libraryLoans'),
  mirrorLoans,
);
export const auditLibraryFines = auditClientWrites(
  'libraryFines',
  noticeFine,
  withStats('libraryFines'),
  mirrorFines,
);
export const auditLibraryIncidents = auditClientWrites(
  'libraryIncidents',
  noticeIncident,
  withStats('libraryIncidents'),
  mirrorIncidents,
);
