'use strict';

const { Timestamp } = require('firebase-admin/firestore');
const logger = require('firebase-functions/logger');
const {
  BLACKLIST_COLLECTION,
  BLACKLIST_STATUS,
  CHANGE,
  COUNTER_PATH,
  HISTORY_COLLECTION,
  HISTORY_TYPE,
  REPORTS_COLLECTION,
  blacklistChange,
  countOf,
  liftedEntry,
  nextReportNumber,
  removalFrom,
  reportFields,
  reportIdFor,
  submittedEntry,
} = require('./blacklist_report_rules');

const SHOPS = 'shops';

function isCurrentIncident(current, count) {
  return (
    Boolean(current) &&
    current.status === BLACKLIST_STATUS.active &&
    countOf(current) === count
  );
}

async function createReport(db, blacklistId, incident) {
  const count = countOf(incident);
  const reportId = reportIdFor(blacklistId, count);
  const reportRef = db.collection(REPORTS_COLLECTION).doc(reportId);
  const blacklistRef = db.collection(BLACKLIST_COLLECTION).doc(blacklistId);
  const counterRef = db.doc(COUNTER_PATH);
  const shopId = typeof incident.shopId === 'string' ? incident.shopId : '';
  const shopRef = shopId ? db.collection(SHOPS).doc(shopId) : null;

  return db.runTransaction(async (transaction) => {
    const [reportSnap, blacklistSnap, counterSnap, shopSnap] =
      await transaction.getAll(
        reportRef,
        blacklistRef,
        counterRef,
        ...(shopRef ? [shopRef] : []),
      );
    const current = blacklistSnap.exists ? blacklistSnap.data() : null;
    const shouldLink =
      isCurrentIncident(current, count) && current.activeReportId !== reportId;

    if (reportSnap.exists) {
      if (shouldLink) {
        transaction.update(blacklistRef, { activeReportId: reportId });
      }
      return { reportId, created: false };
    }

    const now = Timestamp.now();
    const reportNumber = nextReportNumber(counterSnap.data());
    const report = reportFields({
      blacklistId,
      incident,
      current,
      shop: shopSnap && shopSnap.exists ? shopSnap.data() : null,
      reportNumber,
      now,
    });
    const history = reportRef.collection(HISTORY_COLLECTION);

    transaction.set(counterRef, { lastNumber: reportNumber, updatedAt: now }, {
      merge: true,
    });
    transaction.set(reportRef, report);
    transaction.set(history.doc(HISTORY_TYPE.submitted), submittedEntry(report));
    if (report.blacklistStatus === BLACKLIST_STATUS.removed) {
      transaction.set(
        history.doc(HISTORY_TYPE.liftedByShop),
        liftedEntry(report, now),
      );
    }
    if (shouldLink) {
      transaction.update(blacklistRef, { activeReportId: reportId });
    }
    return { reportId, created: true, reportNumber };
  });
}

async function markLifted(db, blacklistId, after) {
  const reportId = reportIdFor(blacklistId, countOf(after));
  const reportRef = db.collection(REPORTS_COLLECTION).doc(reportId);
  const removal = removalFrom(after);

  return db.runTransaction(async (transaction) => {
    const snapshot = await transaction.get(reportRef);
    if (
      !snapshot.exists ||
      snapshot.get('blacklistStatus') === BLACKLIST_STATUS.removed
    ) {
      return { reportId, updated: false };
    }
    const now = Timestamp.now();
    transaction.update(reportRef, {
      blacklistStatus: BLACKLIST_STATUS.removed,
      removedAt: removal.removedAt,
      removedBy: removal.removedBy,
      removalReason: removal.removalReason,
      updatedAt: now,
    });
    transaction.set(
      reportRef.collection(HISTORY_COLLECTION).doc(HISTORY_TYPE.liftedByShop),
      liftedEntry(removal, now),
    );
    return { reportId, updated: true };
  });
}

async function syncBlacklistReport({ db, blacklistId, before, after }) {
  switch (blacklistChange(before, after)) {
    case CHANGE.blacklisted: {
      const result = await createReport(db, blacklistId, after);
      if (result.created) {
        logger.info('Blacklist report created', {
          blacklistId,
          reportId: result.reportId,
          reportNumber: result.reportNumber,
        });
      }
      return result;
    }
    case CHANGE.removed:
      return markLifted(db, blacklistId, after);
    default:
      return null;
  }
}

module.exports = { createReport, syncBlacklistReport };
