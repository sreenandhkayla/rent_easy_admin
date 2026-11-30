'use strict';

const TIME_ZONE = 'Asia/Kolkata';
const IST_OFFSET_MS = (5 * 60 + 30) * 60 * 1000;
const DAY_MS = 24 * 60 * 60 * 1000;
const EXPIRING_WINDOW_DAYS = 7;
const LATE_RETURN_DAYS = Object.freeze([1, 3, 7]);
const CATCH_UP_DAYS = 3;

const REMINDER = Object.freeze({
  returnDue: 'returnDue',
  lateReturn: 'lateReturn',
  subscriptionExpiring: 'subscriptionExpiring',
  subscriptionExpired: 'subscriptionExpired',
  validityExpired: 'validityExpired',
});

const REFERENCE = Object.freeze({
  rental: 'rental',
  item: 'item',
  subscription: 'subscription',
});

const SUMMARY_LABELS = Object.freeze({
  [REMINDER.returnDue]: ['return due today', 'returns due today'],
  [REMINDER.lateReturn]: ['late return', 'late returns'],
  [REMINDER.subscriptionExpiring]: [
    'subscription expiring soon',
    'subscriptions expiring soon',
  ],
  [REMINDER.subscriptionExpired]: [
    'subscription expired',
    'subscriptions expired',
  ],
  [REMINDER.validityExpired]: ['item validity expired', 'item validities expired'],
});

function istDayIndex(date) {
  return Math.floor((date.getTime() + IST_OFFSET_MS) / DAY_MS);
}

function istDayStart(date) {
  return new Date(istDayIndex(date) * DAY_MS - IST_OFFSET_MS);
}

function istDateKey(date) {
  return new Date(istDayIndex(date) * DAY_MS).toISOString().slice(0, 10);
}

function reminderWindows(now) {
  const todayStart = istDayStart(now);
  const maxLateDays = Math.max(...LATE_RETURN_DAYS);
  return {
    now,
    todayStart,
    tomorrowStart: new Date(todayStart.getTime() + DAY_MS),
    lateFrom: new Date(todayStart.getTime() - maxLateDays * DAY_MS),
    expiringUntil: new Date(now.getTime() + EXPIRING_WINDOW_DAYS * DAY_MS),
    catchUpFrom: new Date(now.getTime() - CATCH_UP_DAYS * DAY_MS),
  };
}

function lateDays(returnDate, now) {
  return istDayIndex(now) - istDayIndex(returnDate);
}

function formatDate(date) {
  return date.toLocaleDateString('en-IN', {
    timeZone: TIME_ZONE,
    day: 'numeric',
    month: 'short',
    year: 'numeric',
  });
}

function formatTime(date) {
  return date.toLocaleTimeString('en-IN', {
    timeZone: TIME_ZONE,
    hour: 'numeric',
    minute: '2-digit',
    hour12: true,
  });
}

function text(value, fallback) {
  return typeof value === 'string' && value.trim() ? value.trim() : fallback;
}

function joinParts(parts) {
  return parts.filter(Boolean).join(' · ');
}

function rentalLabel(rental) {
  return joinParts([
    text(rental.customer && rental.customer.name, 'Customer'),
    text(rental.rentalNumber, ''),
  ]);
}

function rentalReminder(shopId, rentalId, rental, now) {
  if (!(rental.returnDate instanceof Date)) return null;
  const days = lateDays(rental.returnDate, now);
  if (days === 0) {
    return {
      id: `${REMINDER.returnDue}_${rentalId}_${istDateKey(now)}`,
      shopId,
      type: REMINDER.returnDue,
      title: 'Return due today',
      description: joinParts([
        rentalLabel(rental),
        `by ${formatTime(rental.returnDate)}`,
      ]),
      referenceId: rentalId,
      referenceType: REFERENCE.rental,
    };
  }
  if (!LATE_RETURN_DAYS.includes(days)) return null;
  return {
    id: `${REMINDER.lateReturn}_${rentalId}_${istDateKey(rental.returnDate)}_${days}`,
    shopId,
    type: REMINDER.lateReturn,
    title: 'Late return',
    description: joinParts([
      rentalLabel(rental),
      `${days} ${days === 1 ? 'day' : 'days'} late`,
    ]),
    referenceId: rentalId,
    referenceType: REFERENCE.rental,
  };
}

function subscriptionExpiringReminder(shopId, shop) {
  if (!(shop.subscriptionExpiresAt instanceof Date)) return null;
  return {
    id: `${REMINDER.subscriptionExpiring}_${shopId}_${istDateKey(shop.subscriptionExpiresAt)}`,
    shopId,
    type: REMINDER.subscriptionExpiring,
    title: 'Subscription expiring soon',
    description: joinParts([
      text(shop.name, 'Your shop'),
      `expires on ${formatDate(shop.subscriptionExpiresAt)}`,
    ]),
    referenceId: shopId,
    referenceType: REFERENCE.subscription,
  };
}

function subscriptionExpiredReminder(shopId, shop) {
  if (!(shop.subscriptionExpiresAt instanceof Date)) return null;
  return {
    id: `${REMINDER.subscriptionExpired}_${shopId}_${istDateKey(shop.subscriptionExpiresAt)}`,
    shopId,
    type: REMINDER.subscriptionExpired,
    title: 'Subscription expired',
    description: joinParts([
      text(shop.name, 'Your shop'),
      'renew to keep creating rentals',
    ]),
    referenceId: shopId,
    referenceType: REFERENCE.subscription,
  };
}

function validityExpiredReminder(shopId, itemId, item) {
  if (!(item.validUntil instanceof Date)) return null;
  return {
    id: `${REMINDER.validityExpired}_${itemId}_${istDateKey(item.validUntil)}`,
    shopId,
    type: REMINDER.validityExpired,
    title: 'Validity expired',
    description: joinParts([
      text(item.name, 'Item'),
      `expired on ${formatDate(item.validUntil)}`,
    ]),
    referenceId: itemId,
    referenceType: REFERENCE.item,
  };
}

function isSubscriptionExpiredStatus(status) {
  return status === 'active' || status === 'expired';
}

function groupByShop(reminders) {
  const byShop = new Map();
  for (const reminder of reminders) {
    if (!byShop.has(reminder.shopId)) byShop.set(reminder.shopId, []);
    byShop.get(reminder.shopId).push(reminder);
  }
  return byShop;
}

function shopSummary(shopName, reminders) {
  if (reminders.length === 1) {
    const [only] = reminders;
    return {
      title: only.title,
      body: only.description,
      data: {
        type: only.type,
        referenceId: only.referenceId,
        referenceType: only.referenceType,
        notificationId: only.id,
      },
    };
  }
  const counts = new Map();
  for (const reminder of reminders) {
    counts.set(reminder.type, (counts.get(reminder.type) || 0) + 1);
  }
  const body = [...counts]
    .map(([type, count]) => {
      const [one, many] = SUMMARY_LABELS[type] || [type, type];
      return `${count} ${count === 1 ? one : many}`;
    })
    .join(' · ');
  return {
    title: `${text(shopName, 'Your shop')}: ${reminders.length} reminders`,
    body,
    data: { type: 'reminders' },
  };
}

module.exports = {
  CATCH_UP_DAYS,
  EXPIRING_WINDOW_DAYS,
  LATE_RETURN_DAYS,
  REFERENCE,
  REMINDER,
  TIME_ZONE,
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
};
