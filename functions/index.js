'use strict';

const { initializeApp } = require('firebase-admin/app');
const { getAuth } = require('firebase-admin/auth');
const { getFirestore } = require('firebase-admin/firestore');
const { getMessaging } = require('firebase-admin/messaging');
const { setGlobalOptions } = require('firebase-functions/v2');
const { onDocumentWritten } = require('firebase-functions/v2/firestore');
const { onSchedule } = require('firebase-functions/v2/scheduler');
const { BLACKLIST_COLLECTION } = require('./src/blacklist_report_rules');
const { syncBlacklistReport } = require('./src/blacklist_reports');
const { runDailyReminders } = require('./src/daily_reminders');
const { TIME_ZONE } = require('./src/reminder_rules');
const { isNewlyQueued } = require('./src/rules');
const { processQueuedNotification } = require('./src/send_notification');

initializeApp();
setGlobalOptions({ region: 'asia-south1', maxInstances: 5 });

exports.sendQueuedNotification = onDocumentWritten(
  {
    document: 'notifications/{notificationId}',
    timeoutSeconds: 540,
    memory: '512MiB',
    retry: false,
  },
  async (event) => {
    const before = event.data && event.data.before;
    const after = event.data && event.data.after;
    if (!after || !after.exists) return;
    if (
      !isNewlyQueued(before && before.exists ? before.data() : null, after.data())
    ) {
      return;
    }
    await processQueuedNotification({
      db: getFirestore(),
      auth: getAuth(),
      messaging: getMessaging(),
      ref: after.ref,
    });
  },
);

exports.sendDailyReminders = onSchedule(
  {
    schedule: '0 9 * * *',
    timeZone: TIME_ZONE,
    timeoutSeconds: 540,
    memory: '512MiB',
    retryCount: 0,
  },
  async () => {
    await runDailyReminders({ db: getFirestore(), messaging: getMessaging() });
  },
);

exports.onBlacklistWritten = onDocumentWritten(
  {
    document: `${BLACKLIST_COLLECTION}/{blacklistId}`,
    retry: false,
  },
  async (event) => {
    const before = event.data && event.data.before;
    const after = event.data && event.data.after;
    await syncBlacklistReport({
      db: getFirestore(),
      blacklistId: event.params.blacklistId,
      before: before && before.exists ? before.data() : null,
      after: after && after.exists ? after.data() : null,
    });
  },
);
