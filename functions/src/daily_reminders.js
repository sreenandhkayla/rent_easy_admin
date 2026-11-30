'use strict';

const { FieldPath, FieldValue, Timestamp } = require('firebase-admin/firestore');
const logger = require('firebase-functions/logger');
const { chunk, collectTargets } = require('./rules');
const { USERS, removeDeadTokens, sendToTokens } = require('./push');
const {
  groupByShop,
  isSubscriptionExpiredStatus,
  reminderWindows,
  rentalReminder,
  shopSummary,
  subscriptionExpiredReminder,
  subscriptionExpiringReminder,
  validityExpiredReminder,
} = require('./reminder_rules');

const SHOPS = 'shops';
const RENTALS = 'rentals';
const ITEMS = 'items';
const INBOX = 'notifications';
const GET_ALL_LIMIT = 300;
const OWNER_FIELDS = ['fcmTokens', 'isDeleted', 'isAccountBlocked'];
const SHOP_FIELDS = ['name', 'ownerId', 'subscriptionStatus', 'subscriptionExpiresAt'];
const ALREADY_EXISTS = 6;

function toDate(value) {
  return value instanceof Timestamp ? value.toDate() : null;
}

function shopIdOf(ref) {
  const shop = ref.parent.parent;
  return shop && shop.parent.id === SHOPS ? shop.id : null;
}

function shopData(snapshot) {
  const data = snapshot.data() || {};
  return {
    name: data.name,
    ownerId: data.ownerId,
    subscriptionStatus: data.subscriptionStatus,
    subscriptionExpiresAt: toDate(data.subscriptionExpiresAt),
  };
}

async function rentalReminders(db, windows) {
  const snapshot = await db
    .collectionGroup(RENTALS)
    .where('status', '==', 'active')
    .where('returnDate', '>=', Timestamp.fromDate(windows.lateFrom))
    .where('returnDate', '<', Timestamp.fromDate(windows.tomorrowStart))
    .select('returnDate', 'rentalNumber', 'customer')
    .get();
  return snapshot.docs.flatMap((doc) => {
    const shopId = shopIdOf(doc.ref);
    if (!shopId) return [];
    const data = doc.data();
    const reminder = rentalReminder(
      shopId,
      doc.id,
      { ...data, returnDate: toDate(data.returnDate) },
      windows.now,
    );
    return reminder ? [reminder] : [];
  });
}

async function subscriptionReminders(db, windows) {
  const shops = db.collection(SHOPS);
  const [expiring, expired] = await Promise.all([
    shops
      .where('subscriptionStatus', '==', 'active')
      .where('subscriptionExpiresAt', '>', Timestamp.fromDate(windows.now))
      .where(
        'subscriptionExpiresAt',
        '<=',
        Timestamp.fromDate(windows.expiringUntil),
      )
      .select(...SHOP_FIELDS)
      .get(),
    shops
      .where(
        'subscriptionExpiresAt',
        '>=',
        Timestamp.fromDate(windows.catchUpFrom),
      )
      .where('subscriptionExpiresAt', '<=', Timestamp.fromDate(windows.now))
      .select(...SHOP_FIELDS)
      .get(),
  ]);
  const shopsById = new Map();
  const reminders = [];
  for (const doc of expiring.docs) {
    const shop = shopData(doc);
    shopsById.set(doc.id, shop);
    const reminder = subscriptionExpiringReminder(doc.id, shop);
    if (reminder) reminders.push(reminder);
  }
  for (const doc of expired.docs) {
    const shop = shopData(doc);
    shopsById.set(doc.id, shop);
    if (!isSubscriptionExpiredStatus(shop.subscriptionStatus)) continue;
    const reminder = subscriptionExpiredReminder(doc.id, shop);
    if (reminder) reminders.push(reminder);
  }
  return { reminders, shopsById };
}

async function itemReminders(db, windows) {
  const snapshot = await db
    .collectionGroup(ITEMS)
    .where('validUntil', '>=', Timestamp.fromDate(windows.catchUpFrom))
    .where('validUntil', '<=', Timestamp.fromDate(windows.now))
    .select('name', 'validUntil')
    .get();
  return snapshot.docs.flatMap((doc) => {
    const shopId = shopIdOf(doc.ref);
    if (!shopId) return [];
    const data = doc.data();
    const reminder = validityExpiredReminder(shopId, doc.id, {
      ...data,
      validUntil: toDate(data.validUntil),
    });
    return reminder ? [reminder] : [];
  });
}

async function loadDocs(db, collection, ids, fields) {
  const found = new Map();
  for (const idChunk of chunk(ids, GET_ALL_LIMIT)) {
    const refs = idChunk.map((id) => db.collection(collection).doc(id));
    const snapshots = await db.getAll(...refs, {
      fieldMask: fields.map((field) => new FieldPath(field)),
    });
    for (const snapshot of snapshots) {
      if (snapshot.exists) found.set(snapshot.id, snapshot);
    }
  }
  return found;
}

async function saveToInboxes(db, reminders) {
  const writer = db.bulkWriter();
  writer.onWriteError(() => false);
  const created = [];
  let failedWrites = 0;
  const writes = reminders.map((reminder) =>
    writer
      .create(
        db.collection(SHOPS).doc(reminder.shopId).collection(INBOX).doc(reminder.id),
        {
          type: reminder.type,
          title: reminder.title,
          description: reminder.description,
          referenceId: reminder.referenceId,
          referenceType: reminder.referenceType,
          source: 'dailyReminder',
          isRead: false,
          createdAt: FieldValue.serverTimestamp(),
        },
      )
      .then(() => created.push(reminder))
      .catch((error) => {
        if (error.code === ALREADY_EXISTS) return;
        failedWrites += 1;
        logger.error('Could not save a reminder', {
          reminderId: reminder.id,
          error: error.message,
        });
      }),
  );
  await writer.close();
  await Promise.all(writes);
  return { created, failedWrites };
}

async function runDailyReminders({ db, messaging, now = new Date() }) {
  const windows = reminderWindows(now);
  const [rentals, subscriptions, items] = await Promise.all([
    rentalReminders(db, windows),
    subscriptionReminders(db, windows),
    itemReminders(db, windows),
  ]);
  const candidates = [...rentals, ...subscriptions.reminders, ...items];
  const { created, failedWrites } = await saveToInboxes(db, candidates);

  const byShop = groupByShop(created);
  const missingShopIds = [...byShop.keys()].filter(
    (shopId) => !subscriptions.shopsById.has(shopId),
  );
  const loadedShops = await loadDocs(db, SHOPS, missingShopIds, SHOP_FIELDS);
  const shops = new Map(subscriptions.shopsById);
  for (const [shopId, snapshot] of loadedShops) {
    shops.set(shopId, shopData(snapshot));
  }

  const ownerIds = [
    ...new Set(
      [...byShop.keys()]
        .map((shopId) => shops.get(shopId) && shops.get(shopId).ownerId)
        .filter((ownerId) => typeof ownerId === 'string' && ownerId),
    ),
  ];
  const owners = await loadDocs(db, USERS, ownerIds, OWNER_FIELDS);

  let pushesSent = 0;
  let devicesDelivered = 0;
  let devicesFailed = 0;
  let shopsWithoutDevices = 0;
  for (const [shopId, reminders] of byShop) {
    const shop = shops.get(shopId);
    const owner = shop && owners.get(shop.ownerId);
    const targets = collectTargets(
      owner ? [{ id: owner.id, data: owner.data() }] : [],
    );
    if (targets.tokens.length === 0) {
      shopsWithoutDevices += 1;
      continue;
    }
    const summary = shopSummary(shop.name, reminders);
    const result = await sendToTokens(
      messaging,
      { ...summary, data: { ...summary.data, shopId } },
      targets.tokens,
    );
    pushesSent += 1;
    devicesDelivered += result.delivered;
    devicesFailed += result.failed;
    try {
      await removeDeadTokens(db, result.deadTokens, targets.tokenOwner);
    } catch (error) {
      logger.warn('Could not remove dead tokens', { error: error.message });
    }
  }

  const stats = {
    candidates: candidates.length,
    newReminders: created.length,
    failedWrites,
    shops: byShop.size,
    pushesSent,
    shopsWithoutDevices,
    devicesDelivered,
    devicesFailed,
  };
  logger.info('Daily reminders finished', stats);
  return stats;
}

module.exports = { runDailyReminders };
