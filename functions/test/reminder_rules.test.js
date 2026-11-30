'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const {
  REMINDER,
  groupByShop,
  isSubscriptionExpiredStatus,
  istDateKey,
  istDayStart,
  lateDays,
  reminderWindows,
  rentalReminder,
  shopSummary,
  subscriptionExpiredReminder,
  subscriptionExpiringReminder,
  validityExpiredReminder,
} = require('../src/reminder_rules');

const NINE_AM_IST = new Date('2026-11-30T03:30:00Z');

test('days follow India time, not UTC', () => {
  assert.equal(istDayStart(NINE_AM_IST).toISOString(), '2026-11-29T18:30:00.000Z');
  assert.equal(istDateKey(NINE_AM_IST), '2026-11-30');
  assert.equal(istDateKey(new Date('2026-11-29T18:29:59Z')), '2026-11-29');
  assert.equal(istDateKey(new Date('2026-11-29T18:30:00Z')), '2026-11-30');
});

test('late days count calendar days in India', () => {
  assert.equal(lateDays(new Date('2026-11-30T12:30:00Z'), NINE_AM_IST), 0);
  assert.equal(lateDays(new Date('2026-11-29T20:00:00Z'), NINE_AM_IST), 0);
  assert.equal(lateDays(new Date('2026-11-29T18:00:00Z'), NINE_AM_IST), 1);
  assert.equal(lateDays(new Date('2026-11-23T10:00:00Z'), NINE_AM_IST), 7);
});

test('the windows cover today, a week of late returns and the catch-up days', () => {
  const windows = reminderWindows(NINE_AM_IST);
  assert.equal(windows.tomorrowStart.toISOString(), '2026-11-30T18:30:00.000Z');
  assert.equal(windows.lateFrom.toISOString(), '2026-11-22T18:30:00.000Z');
  assert.equal(windows.expiringUntil.toISOString(), '2026-12-07T03:30:00.000Z');
  assert.equal(windows.catchUpFrom.toISOString(), '2026-11-27T03:30:00.000Z');
});

const rental = (returnDate) => ({
  returnDate,
  rentalNumber: 'R-1041',
  customer: { name: 'Rajesh Menon' },
});

test('a rental due today gets a return-due reminder with its time', () => {
  const reminder = rentalReminder(
    'shop1',
    'rent1',
    rental(new Date('2026-11-30T12:30:00Z')),
    NINE_AM_IST,
  );
  assert.equal(reminder.type, REMINDER.returnDue);
  assert.equal(reminder.id, 'returnDue_rent1_2026-11-30');
  assert.equal(reminder.title, 'Return due today');
  assert.match(reminder.description, /^Rajesh Menon · R-1041 · by 6:00\s?pm$/i);
  assert.equal(reminder.referenceId, 'rent1');
  assert.equal(reminder.referenceType, 'rental');
});

test('late returns only remind on days 1, 3 and 7', () => {
  const at = (days) =>
    rentalReminder(
      'shop1',
      'rent1',
      rental(new Date(NINE_AM_IST.getTime() - days * 24 * 60 * 60 * 1000)),
      NINE_AM_IST,
    );
  assert.equal(at(1).type, REMINDER.lateReturn);
  assert.equal(at(1).description, 'Rajesh Menon · R-1041 · 1 day late');
  assert.equal(at(1).id, 'lateReturn_rent1_2026-11-29_1');
  assert.equal(at(2), null);
  assert.equal(at(3).description, 'Rajesh Menon · R-1041 · 3 days late');
  assert.equal(at(5), null);
  assert.equal(at(7).id, 'lateReturn_rent1_2026-11-23_7');
  assert.equal(at(8), null);
});

test('a rental without a customer name still reads well', () => {
  const reminder = rentalReminder(
    'shop1',
    'rent2',
    { returnDate: new Date('2026-11-30T12:30:00Z') },
    NINE_AM_IST,
  );
  assert.match(reminder.description, /^Customer · by /);
});

test('subscription reminders are once per expiry date', () => {
  const shop = {
    name: 'Kumar Rentals',
    subscriptionExpiresAt: new Date('2026-12-04T10:00:00Z'),
  };
  const expiring = subscriptionExpiringReminder('shop1', shop);
  assert.equal(expiring.id, 'subscriptionExpiring_shop1_2026-12-04');
  assert.equal(expiring.description, 'Kumar Rentals · expires on 4 Dec 2026');
  const expired = subscriptionExpiredReminder('shop1', shop);
  assert.equal(expired.id, 'subscriptionExpired_shop1_2026-12-04');
  assert.equal(expired.description, 'Kumar Rentals · renew to keep creating rentals');
  assert.equal(subscriptionExpiringReminder('shop1', {}), null);
});

test('only active or expired subscriptions count as expired', () => {
  assert.equal(isSubscriptionExpiredStatus('active'), true);
  assert.equal(isSubscriptionExpiredStatus('expired'), true);
  assert.equal(isSubscriptionExpiredStatus('unsubscribed'), false);
});

test('item validity reminders are once per validity date', () => {
  const reminder = validityExpiredReminder('shop1', 'item1', {
    name: 'Tata Ace Mini Truck',
    validUntil: new Date('2026-11-29T05:00:00Z'),
  });
  assert.equal(reminder.id, 'validityExpired_item1_2026-11-29');
  assert.equal(reminder.description, 'Tata Ace Mini Truck · expired on 29 Nov 2026');
  assert.equal(reminder.referenceType, 'item');
});

test('one reminder is pushed as it is', () => {
  const summary = shopSummary('Kumar Rentals', [
    {
      id: 'r1',
      type: REMINDER.returnDue,
      title: 'Return due today',
      description: 'Rajesh · R-1',
      referenceId: 'rent1',
      referenceType: 'rental',
    },
  ]);
  assert.equal(summary.title, 'Return due today');
  assert.equal(summary.body, 'Rajesh · R-1');
  assert.equal(summary.data.notificationId, 'r1');
});

test('several reminders for a shop become one summary push', () => {
  const summary = shopSummary('Kumar Rentals', [
    { type: REMINDER.returnDue },
    { type: REMINDER.returnDue },
    { type: REMINDER.lateReturn },
    { type: REMINDER.subscriptionExpiring },
  ]);
  assert.equal(summary.title, 'Kumar Rentals: 4 reminders');
  assert.equal(
    summary.body,
    '2 returns due today · 1 late return · 1 subscription expiring soon',
  );
});

test('reminders are grouped by shop', () => {
  const grouped = groupByShop([
    { shopId: 'a', id: '1' },
    { shopId: 'b', id: '2' },
    { shopId: 'a', id: '3' },
  ]);
  assert.deepEqual(
    [...grouped].map(([shop, items]) => [shop, items.map((r) => r.id)]),
    [
      ['a', ['1', '3']],
      ['b', ['2']],
    ],
  );
});
