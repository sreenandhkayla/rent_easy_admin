'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const {
  CHANGE,
  FIRST_REPORT_NUMBER,
  blacklistChange,
  countOf,
  liftedEntry,
  nextReportNumber,
  reportFields,
  reportIdFor,
  submittedEntry,
} = require('../src/blacklist_report_rules');

const active = (count, extra = {}) => ({ status: 'active', blacklistCount: count, ...extra });
const removed = (count, extra = {}) => ({ status: 'removed', blacklistCount: count, ...extra });

test('a new or repeated blacklisting is a new incident', () => {
  assert.equal(blacklistChange(null, active(1)), CHANGE.blacklisted);
  assert.equal(blacklistChange(removed(1), active(2)), CHANGE.blacklisted);
  assert.equal(blacklistChange(active(1), active(2)), CHANGE.blacklisted);
});

test('a removal is reported only when an active blacklist ends', () => {
  assert.equal(blacklistChange(active(1), removed(1)), CHANGE.removed);
  assert.equal(blacklistChange(removed(1), removed(1)), null);
  assert.equal(blacklistChange(null, removed(1)), null);
});

test('other writes, including linking the report, change nothing', () => {
  assert.equal(
    blacklistChange(active(1), active(1, { activeReportId: 'b_1' })),
    null,
  );
  assert.equal(blacklistChange(active(1), null), null);
  assert.equal(blacklistChange(removed(1), { status: 'expired' }), null);
});

test('the report ID is the blacklist ID plus the incident count', () => {
  assert.equal(reportIdFor('shop_customer', 3), 'shop_customer_3');
  assert.equal(countOf({ blacklistCount: 2 }), 2);
  assert.equal(countOf({}), 1);
  assert.equal(countOf({ blacklistCount: 'x' }), 1);
  assert.equal(countOf(null), 1);
});

test('report numbers start at the first number and then count up', () => {
  assert.equal(nextReportNumber(undefined), FIRST_REPORT_NUMBER);
  assert.equal(nextReportNumber({}), FIRST_REPORT_NUMBER);
  assert.equal(nextReportNumber({ lastNumber: 5 }), FIRST_REPORT_NUMBER);
  assert.equal(nextReportNumber({ lastNumber: 1007 }), 1008);
});

const incident = active(2, {
  shopId: 'shopA',
  customerId: 'cust1',
  customerName: ' Rajesh Menon ',
  customerPhone: '+919876543210',
  category: 'itemNotReturned',
  details: '',
  rentalId: 'rental1',
  rentalNumber: 'R-104',
  itemIds: ['item1'],
  blacklistedAt: 'blacklisted-at',
  blacklistedBy: { userId: 'owner1', name: 'Anil', role: 'owner' },
});

test('a report copies the incident and starts pending', () => {
  const report = reportFields({
    blacklistId: 'shopA_cust1',
    incident,
    current: incident,
    shop: { name: 'Kumar Rentals', ownerId: 'owner1' },
    reportNumber: 1001,
    now: 'now',
  });
  assert.equal(report.reportNumber, 1001);
  assert.equal(report.blacklistCount, 2);
  assert.equal(report.shopName, 'Kumar Rentals');
  assert.equal(report.shopOwnerId, 'owner1');
  assert.equal(report.customerName, 'Rajesh Menon');
  assert.equal(report.details, null);
  assert.deepEqual(report.itemIds, ['item1']);
  assert.equal(report.submittedAt, 'blacklisted-at');
  assert.equal(report.status, 'pending');
  assert.equal(report.blacklistStatus, 'active');
  assert.equal(report.removedAt, null);
  assert.equal(report.assignedAdminId, null);
  assert.equal(report.createdAt, 'now');
});

test('a report for an incident already lifted records the removal', () => {
  const report = reportFields({
    blacklistId: 'shopA_cust1',
    incident,
    current: removed(2, {
      removedAt: 'removed-at',
      removedBy: { userId: 'emp1', name: 'Biju', role: 'employee' },
      removalReason: 'Paid in full',
    }),
    shop: null,
    reportNumber: 1002,
    now: 'now',
  });
  assert.equal(report.shopName, null);
  assert.equal(report.blacklistStatus, 'removed');
  assert.equal(report.removedAt, 'removed-at');
  assert.deepEqual(report.removedBy, {
    userId: 'emp1',
    name: 'Biju',
    role: 'employee',
  });
  assert.equal(report.removalReason, 'Paid in full');
});

test('a later incident means this one was lifted, without its details', () => {
  const report = reportFields({
    blacklistId: 'shopA_cust1',
    incident,
    current: active(3),
    shop: null,
    reportNumber: 1003,
    now: 'now',
  });
  assert.equal(report.blacklistStatus, 'removed');
  assert.equal(report.removedAt, null);
  assert.equal(report.removedBy, null);
});

test('history entries name the actor and the time', () => {
  assert.deepEqual(
    submittedEntry({
      blacklistedBy: { userId: 'owner1', name: 'Anil', role: 'owner' },
      submittedAt: 'blacklisted-at',
    }),
    {
      type: 'submitted',
      actorId: 'owner1',
      actorName: 'Anil',
      actorRole: 'owner',
      note: null,
      at: 'blacklisted-at',
    },
  );
  assert.deepEqual(
    liftedEntry(
      { removedAt: null, removedBy: null, removalReason: ' Settled ' },
      'now',
    ),
    {
      type: 'liftedByShop',
      actorId: null,
      actorName: null,
      actorRole: null,
      note: 'Settled',
      at: 'now',
    },
  );
});
