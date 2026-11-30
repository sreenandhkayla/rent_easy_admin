'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const { initializeApp } = require('firebase-admin/app');
const { getFirestore, Timestamp } = require('firebase-admin/firestore');
const { runDailyReminders } = require('../src/daily_reminders');

const NOW = new Date('2026-11-30T03:30:00Z');
const DAY = 24 * 60 * 60 * 1000;
const at = (offsetMs) => Timestamp.fromDate(new Date(NOW.getTime() + offsetMs));

initializeApp({ projectId: 'demo-rent-easy' });
const db = getFirestore();

function fakeMessaging() {
  const sent = [];
  return {
    sent,
    async sendEachForMulticast(message) {
      sent.push(message);
      return { responses: message.tokens.map(() => ({ success: true })) };
    },
  };
}

async function seed() {
  const batch = db.batch();
  batch.set(db.doc('users/owner1'), { fcmTokens: ['token-1'] });
  batch.set(db.doc('users/owner2'), { fcmTokens: [] });
  batch.set(db.doc('shops/shopA'), {
    name: 'Kumar Rentals',
    ownerId: 'owner1',
    subscriptionStatus: 'active',
    subscriptionExpiresAt: at(3 * DAY),
  });
  batch.set(db.doc('shops/shopB'), {
    name: 'Nair Sound',
    ownerId: 'owner2',
    subscriptionStatus: 'expired',
    subscriptionExpiresAt: at(-1 * DAY),
  });
  batch.set(db.doc('shops/shopC'), {
    name: 'Never Subscribed',
    ownerId: 'owner1',
    subscriptionStatus: 'unsubscribed',
    subscriptionExpiresAt: at(-1 * DAY),
  });
  const rental = (status, offsetMs, number) => ({
    status,
    returnDate: at(offsetMs),
    rentalNumber: number,
    customer: { name: 'Rajesh Menon' },
  });
  batch.set(db.doc('shops/shopA/rentals/dueToday'), rental('active', 9 * 60 * 60 * 1000, 'R-1'));
  batch.set(db.doc('shops/shopA/rentals/late3'), rental('active', -3 * DAY, 'R-2'));
  batch.set(db.doc('shops/shopA/rentals/late2'), rental('active', -2 * DAY, 'R-3'));
  batch.set(db.doc('shops/shopA/rentals/returned'), rental('returned', 9 * 60 * 60 * 1000, 'R-4'));
  batch.set(db.doc('shops/shopB/items/expiredItem'), {
    name: 'Tata Ace',
    validUntil: at(-1 * DAY),
  });
  batch.set(db.doc('shops/shopA/items/validItem'), {
    name: 'Generator',
    validUntil: at(10 * DAY),
  });
  await batch.commit();
}

async function inbox(shopId) {
  const snapshot = await db.collection(`shops/${shopId}/notifications`).get();
  return snapshot.docs.map((doc) => ({ id: doc.id, ...doc.data() }));
}

test('the daily job writes inbox reminders once and pushes one summary per shop', async () => {
  await seed();

  const messaging = fakeMessaging();
  const first = await runDailyReminders({ db, messaging, now: NOW });

  const shopA = await inbox('shopA');
  assert.deepEqual(shopA.map((r) => r.id).sort(), [
    'lateReturn_late3_2026-11-27_3',
    'returnDue_dueToday_2026-11-30',
    'subscriptionExpiring_shopA_2026-12-03',
  ]);
  assert.ok(shopA.every((r) => r.isRead === false && r.source === 'dailyReminder'));

  const shopB = await inbox('shopB');
  assert.deepEqual(shopB.map((r) => r.id).sort(), [
    'subscriptionExpired_shopB_2026-11-29',
    'validityExpired_expiredItem_2026-11-29',
  ]);
  assert.deepEqual(await inbox('shopC'), []);

  assert.equal(messaging.sent.length, 1);
  assert.deepEqual(messaging.sent[0].tokens, ['token-1']);
  assert.equal(messaging.sent[0].notification.title, 'Kumar Rentals: 3 reminders');
  assert.equal(messaging.sent[0].data.shopId, 'shopA');
  assert.equal(first.newReminders, 5);
  assert.equal(first.pushesSent, 1);
  assert.equal(first.shopsWithoutDevices, 1);

  const secondMessaging = fakeMessaging();
  const second = await runDailyReminders({ db, messaging: secondMessaging, now: NOW });
  assert.equal(second.newReminders, 0);
  assert.equal(second.pushesSent, 0);
  assert.equal(secondMessaging.sent.length, 0);
  assert.equal((await inbox('shopA')).length, 3);
});
