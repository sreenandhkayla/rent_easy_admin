'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const { initializeApp } = require('firebase-admin/app');
const { getFirestore, Timestamp } = require('firebase-admin/firestore');
const { syncBlacklistReport } = require('../src/blacklist_reports');

initializeApp({ projectId: 'demo-rent-easy' });
const db = getFirestore();

const BLACKLIST_ID = 'shopA_cust1';
const blacklistRef = db.doc(`blacklistedCustomers/${BLACKLIST_ID}`);
const owner = { userId: 'owner1', name: 'Anil', role: 'owner' };
const employee = { userId: 'emp1', name: 'Biju', role: 'employee' };

function incident(count, overrides = {}) {
  return {
    shopId: 'shopA',
    customerId: 'cust1',
    customerName: 'Rajesh Menon',
    customerPhone: '+919876543210',
    status: 'active',
    category: 'itemNotReturned',
    details: 'Mixer not returned',
    rentalId: 'rental1',
    rentalNumber: 'R-104',
    itemIds: [],
    type: 'permanent',
    expiresAt: null,
    blacklistedAt: Timestamp.fromMillis(1_700_000_000_000 + count),
    blacklistedBy: owner,
    removedAt: null,
    removedBy: null,
    removalReason: null,
    blacklistCount: count,
    activeReportId: null,
    ...overrides,
  };
}

function removal(data, reason) {
  return {
    ...data,
    status: 'removed',
    removedAt: Timestamp.fromMillis(1_800_000_000_000),
    removedBy: employee,
    removalReason: reason,
  };
}

async function write(before, after) {
  await blacklistRef.set(after);
  return syncBlacklistReport({ db, blacklistId: BLACKLIST_ID, before, after });
}

async function reports() {
  const snapshot = await db.collection('blacklistReports').orderBy('reportNumber').get();
  return snapshot.docs.map((doc) => ({ id: doc.id, ...doc.data() }));
}

async function history(reportId) {
  const snapshot = await db
    .collection(`blacklistReports/${reportId}/history`)
    .orderBy('at')
    .get();
  return snapshot.docs.map((doc) => ({ id: doc.id, ...doc.data() }));
}

async function reset() {
  await db.recursiveDelete(db.collection('blacklistReports'));
  await db.recursiveDelete(db.collection('blacklistedCustomers'));
  await db.recursiveDelete(db.collection('counters'));
  await db.recursiveDelete(db.collection('shops'));
  await db.doc('shops/shopA').set({ name: 'Kumar Rentals', ownerId: 'owner1' });
}

test('blacklisting creates one numbered report and links it', async () => {
  await reset();
  const first = incident(1);
  const result = await write(null, first);

  assert.deepEqual(result, {
    reportId: 'shopA_cust1_1',
    created: true,
    reportNumber: 1001,
  });
  const [report] = await reports();
  assert.equal(report.id, 'shopA_cust1_1');
  assert.equal(report.shopName, 'Kumar Rentals');
  assert.equal(report.status, 'pending');
  assert.equal(report.blacklistStatus, 'active');
  assert.equal(report.details, 'Mixer not returned');
  assert.deepEqual(report.submittedAt, first.blacklistedAt);
  assert.equal((await blacklistRef.get()).get('activeReportId'), 'shopA_cust1_1');
  const entries = await history('shopA_cust1_1');
  assert.deepEqual(entries.map((entry) => entry.id), ['submitted']);
  assert.equal(entries[0].actorName, 'Anil');
});

test('a repeated event and the link write create nothing new', async () => {
  await reset();
  const first = incident(1);
  await write(null, first);

  const again = await syncBlacklistReport({
    db,
    blacklistId: BLACKLIST_ID,
    before: null,
    after: first,
  });
  assert.deepEqual(again, { reportId: 'shopA_cust1_1', created: false });

  const linked = { ...first, activeReportId: 'shopA_cust1_1' };
  assert.equal(await write(first, linked), null);

  assert.equal((await reports()).length, 1);
  assert.equal((await db.doc('counters/blacklistReports').get()).get('lastNumber'), 1001);
});

test('the shop lifting a blacklist keeps the report open and adds history', async () => {
  await reset();
  const first = incident(1);
  await write(null, first);
  const lifted = removal({ ...first, activeReportId: 'shopA_cust1_1' }, 'Paid in full');

  assert.deepEqual(await write(first, lifted), {
    reportId: 'shopA_cust1_1',
    updated: true,
  });
  assert.deepEqual(
    await syncBlacklistReport({ db, blacklistId: BLACKLIST_ID, before: first, after: lifted }),
    { reportId: 'shopA_cust1_1', updated: false },
  );

  const [report] = await reports();
  assert.equal(report.status, 'pending');
  assert.equal(report.blacklistStatus, 'removed');
  assert.equal(report.removalReason, 'Paid in full');
  assert.equal(report.removedBy.name, 'Biju');
  const entries = await history('shopA_cust1_1');
  assert.deepEqual(entries.map((entry) => entry.id), ['submitted', 'liftedByShop']);
  assert.equal(entries[1].note, 'Paid in full');
});

test('blacklisting the customer again creates a second report', async () => {
  await reset();
  const first = incident(1);
  await write(null, first);
  const lifted = removal(first, null);
  await write(first, lifted);
  const second = incident(2, { category: 'paymentDefault' });

  const result = await write(lifted, second);

  assert.deepEqual(result, {
    reportId: 'shopA_cust1_2',
    created: true,
    reportNumber: 1002,
  });
  const all = await reports();
  assert.deepEqual(all.map((report) => report.id), ['shopA_cust1_1', 'shopA_cust1_2']);
  assert.equal(all[0].blacklistStatus, 'removed');
  assert.equal(all[1].blacklistStatus, 'active');
  assert.equal(all[1].category, 'paymentDefault');
  assert.equal((await blacklistRef.get()).get('activeReportId'), 'shopA_cust1_2');
});

test('an incident handled after it was lifted is created as lifted', async () => {
  await reset();
  const first = incident(1);
  await blacklistRef.set(removal(first, 'Returned the mixer'));

  const result = await syncBlacklistReport({
    db,
    blacklistId: BLACKLIST_ID,
    before: null,
    after: first,
  });

  assert.equal(result.created, true);
  const [report] = await reports();
  assert.equal(report.blacklistStatus, 'removed');
  assert.equal(report.removalReason, 'Returned the mixer');
  assert.equal((await blacklistRef.get()).get('activeReportId'), null);
  const entries = await history('shopA_cust1_1');
  assert.deepEqual(entries.map((entry) => entry.id), ['submitted', 'liftedByShop']);
});
