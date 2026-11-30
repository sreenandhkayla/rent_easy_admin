'use strict';

const BLACKLIST_COLLECTION = 'blacklistedCustomers';
const REPORTS_COLLECTION = 'blacklistReports';
const HISTORY_COLLECTION = 'history';
const COUNTER_PATH = 'counters/blacklistReports';
const FIRST_REPORT_NUMBER = 1001;

const BLACKLIST_STATUS = Object.freeze({
  active: 'active',
  removed: 'removed',
});

const REPORT_STATUS = Object.freeze({
  pending: 'pending',
  underReview: 'underReview',
  resolved: 'resolved',
  dismissed: 'dismissed',
});

const HISTORY_TYPE = Object.freeze({
  submitted: 'submitted',
  liftedByShop: 'liftedByShop',
});

const CHANGE = Object.freeze({
  blacklisted: 'blacklisted',
  removed: 'removed',
});

function countOf(data) {
  const count = Number(data && data.blacklistCount);
  return Number.isInteger(count) && count > 0 ? count : 1;
}

function reportIdFor(blacklistId, count) {
  return `${blacklistId}_${count}`;
}

function blacklistChange(before, after) {
  if (!after) return null;
  const wasActive = Boolean(before) && before.status === BLACKLIST_STATUS.active;
  if (after.status === BLACKLIST_STATUS.active) {
    if (!wasActive || countOf(before) !== countOf(after)) {
      return CHANGE.blacklisted;
    }
    return null;
  }
  if (wasActive && after.status === BLACKLIST_STATUS.removed) {
    return CHANGE.removed;
  }
  return null;
}

function nextReportNumber(counter) {
  const last = Number(counter && counter.lastNumber);
  return Number.isInteger(last) && last >= FIRST_REPORT_NUMBER
    ? last + 1
    : FIRST_REPORT_NUMBER;
}

function text(value) {
  return typeof value === 'string' && value.trim() ? value.trim() : null;
}

function actorFrom(value) {
  if (!value || typeof value !== 'object') return null;
  return {
    userId: text(value.userId),
    name: text(value.name),
    role: text(value.role),
  };
}

function removalFrom(source) {
  if (!source || source.status !== BLACKLIST_STATUS.removed) return null;
  return {
    removedAt: source.removedAt || null,
    removedBy: actorFrom(source.removedBy),
    removalReason: text(source.removalReason),
  };
}

function removalOf(current, count) {
  if (!current) return null;
  const currentCount = countOf(current);
  if (currentCount === count) return removalFrom(current);
  if (currentCount > count) {
    return { removedAt: null, removedBy: null, removalReason: null };
  }
  return null;
}

function reportFields({ blacklistId, incident, current, shop, reportNumber, now }) {
  const count = countOf(incident);
  const removal = removalOf(current, count);
  return {
    reportNumber,
    blacklistId,
    blacklistCount: count,
    shopId: text(incident.shopId),
    shopName: text(shop && shop.name),
    shopOwnerId: text(shop && shop.ownerId),
    customerId: text(incident.customerId),
    customerName: text(incident.customerName),
    customerPhone: text(incident.customerPhone),
    category: text(incident.category),
    details: text(incident.details),
    rentalId: text(incident.rentalId),
    rentalNumber: text(incident.rentalNumber),
    itemIds: Array.isArray(incident.itemIds) ? incident.itemIds : [],
    blacklistedBy: actorFrom(incident.blacklistedBy),
    submittedAt: incident.blacklistedAt || now,
    blacklistStatus: removal ? BLACKLIST_STATUS.removed : BLACKLIST_STATUS.active,
    removedAt: removal ? removal.removedAt : null,
    removedBy: removal ? removal.removedBy : null,
    removalReason: removal ? removal.removalReason : null,
    status: REPORT_STATUS.pending,
    assignedAdminId: null,
    assignedAdminName: null,
    decisionNote: null,
    decidedAt: null,
    decidedById: null,
    decidedByName: null,
    createdAt: now,
    updatedAt: now,
  };
}

function historyEntry(type, actor, at, note = null) {
  const by = actorFrom(actor);
  return {
    type,
    actorId: by ? by.userId : null,
    actorName: by ? by.name : null,
    actorRole: by ? by.role : null,
    note: text(note),
    at,
  };
}

function submittedEntry(report) {
  return historyEntry(
    HISTORY_TYPE.submitted,
    report.blacklistedBy,
    report.submittedAt,
  );
}

function liftedEntry(removal, now) {
  return historyEntry(
    HISTORY_TYPE.liftedByShop,
    removal.removedBy,
    removal.removedAt || now,
    removal.removalReason,
  );
}

module.exports = {
  BLACKLIST_COLLECTION,
  BLACKLIST_STATUS,
  CHANGE,
  COUNTER_PATH,
  FIRST_REPORT_NUMBER,
  HISTORY_COLLECTION,
  HISTORY_TYPE,
  REPORTS_COLLECTION,
  REPORT_STATUS,
  blacklistChange,
  countOf,
  liftedEntry,
  nextReportNumber,
  removalFrom,
  reportFields,
  reportIdFor,
  submittedEntry,
};
