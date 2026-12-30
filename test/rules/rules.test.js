import { readFileSync } from 'node:fs';
import { after, before, beforeEach, test } from 'node:test';
import { assertFails, assertSucceeds, initializeTestEnvironment } from '@firebase/rules-unit-testing';
import { collection, doc, getDoc, getDocs, setDoc, deleteDoc } from 'firebase/firestore';

let env;
const good = { type: 'lent', paise: 100000, date: '2026-12-05', personId: 'p1', merchant: '', note: '', createdAt: 1 };
before(async () => {
  env = await initializeTestEnvironment({ projectId: 'demo-expense', firestore: { rules: readFileSync(new URL('../../firestore.rules', import.meta.url), 'utf8') } });
});
after(() => env.cleanup());
beforeEach(() =>
  env.withSecurityRulesDisabled(async (c) => {
    for (const who of ['a', 'b']) await setDoc(doc(c.firestore(), `allowed/${who}@example.com`), {});
  }),
);
const mail = (uid) => ({ email: `${uid}@example.com`, email_verified: true });
const as = (uid, token = uid && mail(uid)) => (uid ? env.authenticatedContext(uid, token) : env.unauthenticatedContext()).firestore();
const tx = (db, uid = 'A', id = 't1') => doc(db, `users/${uid}/transactions/${id}`);

test('the owner can write, read and delete', async () => {
  await assertSucceeds(setDoc(tx(as('A')), good));
  await assertSucceeds(getDoc(tx(as('A'))));
  await assertSucceeds(deleteDoc(tx(as('A'))));
  await assertSucceeds(setDoc(doc(as('A'), 'users/A/people/p1'), { name: 'Rahul', phone: '', archived: false }));
  await assertSucceeds(setDoc(doc(as('A'), 'users/A/wishes/w1'), { name: 'Jeans', paise: 199900 }));
});
test('another account is refused', async () => {
  await assertFails(getDoc(tx(as('B'))));
  await assertFails(setDoc(tx(as('B')), good));
  await assertFails(getDoc(doc(as('B'), 'users/A/people/p1')));
});
test('nobody signed out gets in', async () => {
  await assertFails(getDoc(tx(as(null))));
  await assertFails(setDoc(tx(as(null)), good));
});
test('only people on the list get in, and the list is closed', async () => {
  for (const token of [mail('stranger'), { email: 'a@example.com', email_verified: false }, {}]) {
    await assertFails(getDocs(collection(as('S', token), 'users/S/transactions')));
    await assertFails(setDoc(tx(as('S', token), 'S'), good));
  }
  // The list has small letters; Google may give the address as it was typed.
  await assertSucceeds(setDoc(tx(as('S', { email: 'A@Example.com', email_verified: true }), 'S'), good));
  await assertFails(getDoc(doc(as('A'), 'allowed/a@example.com')));
  await assertFails(setDoc(doc(as('A'), 'allowed/friend@example.com'), {}));
  await assertFails(deleteDoc(doc(as('A'), 'allowed/b@example.com')));
});
test('bad amounts and types are refused', async () => {
  for (const bad of [{ paise: -5 }, { paise: 0 }, { paise: 10.5 }, { paise: '100' }, { type: 'gift' }, { date: '5 Dec' }, { type: 'lent', personId: null }]) {
    await assertFails(setDoc(tx(as('A')), { ...good, ...bad }));
  }
  await assertFails(setDoc(doc(as('A'), 'users/A/wishes/w2'), { name: 'Jeans', paise: -1 }));
});
test('stage 2 records: the owner only, and only sensible values', async () => {
  const sub = { name: 'Rent', paise: 500000, next: '2026-12-31', day: 31, category: 'Bills' };
  const at = (uid, path) => doc(as(uid), `users/A/${path}`);
  await assertSucceeds(setDoc(at('A', 'settings/main'), { budget: 1500000 }));
  await assertSucceeds(setDoc(at('A', 'settings/main'), { budget: 0 }));
  await assertSucceeds(setDoc(at('A', 'subscriptions/s'), sub));
  await assertSucceeds(setDoc(tx(as('A')), { ...good, type: 'personal', personId: null, category: 'Food', billPaise: 90000, billWays: 3, subscriptionId: null }));
  await assertFails(getDoc(at('B', 'settings/main')));
  await assertFails(setDoc(at('B', 'subscriptions/s'), sub));
  await assertFails(setDoc(at('A', 'settings/main'), { budget: -1 }));
  for (const bad of [{ day: 32 }, { day: 0 }, { paise: 0 }, { category: 'Yachts' }, { next: 'soon' }, { name: '' }]) {
    await assertFails(setDoc(at('A', 'subscriptions/s'), { ...sub, ...bad }));
  }
  await assertFails(setDoc(tx(as('A')), { ...good, type: 'personal', personId: null, category: 'Yachts' }));
});
test('the owner can list everything the app loads, and nobody else can', async () => {
  // The app listens to whole collections; one refusal here stops it opening.
  for (const kind of ['transactions', 'people', 'wishes', 'subscriptions', 'settings']) {
    await assertSucceeds(getDocs(collection(as('A'), `users/A/${kind}`)));
    await assertFails(getDocs(collection(as('B'), `users/A/${kind}`)));
  }
  await assertFails(setDoc(doc(as('A'), 'users/A/settings/other'), { budget: 5 }));
});
test('a UPI ID is private to its owner and has a sensible length', async () => {
  const at = (uid) => doc(as(uid), 'users/A/settings/main');
  await assertSucceeds(setDoc(at('A'), { upi: 'me@bank' }));
  await assertSucceeds(setDoc(at('A'), { budget: 100, upi: 'me@bank' }));
  await assertFails(getDoc(at('B')));
  await assertFails(setDoc(at('A'), { upi: 'x'.repeat(400) }));
  await assertFails(setDoc(at('A'), { upi: 5 }));
  await assertFails(setDoc(at('A'), { upi: 'me@bank', extra: 1 }));
});
test('an imported payment keeps its transaction number', async () => {
  await assertSucceeds(setDoc(tx(as('A')), { ...good, imported: true, reference: '100000000001' }));
  await assertSucceeds(setDoc(tx(as('A')), { ...good, imported: false, reference: '' }));
  await assertFails(getDoc(tx(as('B'))));
  await assertFails(setDoc(tx(as('A')), { ...good, imported: 'yes' }));
  await assertFails(setDoc(tx(as('A')), { ...good, reference: 5 }));
  await assertFails(setDoc(tx(as('A')), { ...good, reference: 'x'.repeat(61) }));
});
test('a wishlist link has a sensible length', async () => {
  const wish = { name: 'Trousers', paise: 100 }, at = doc(as('A'), 'users/A/wishes/w');
  await assertSucceeds(setDoc(at, { ...wish, link: 'https://shop.example/1' }));
  await assertSucceeds(setDoc(at, wish));
  await assertFails(setDoc(at, { ...wish, link: 'x'.repeat(2001) }));
  await assertFails(setDoc(at, { ...wish, link: 5 }));
});
test('a profile picture is private to its owner and has a sensible size', async () => {
  const at = (uid) => doc(as(uid), 'users/A/settings/main');
  await assertSucceeds(setDoc(at('A'), { picture: 'x'.repeat(100000), upi: 'me@bank', budget: 5 }));
  await assertSucceeds(setDoc(at('A'), { picture: '' }));
  await assertFails(getDoc(at('B')));
  await assertFails(setDoc(at('A'), { picture: 'x'.repeat(400001) }));
  await assertFails(setDoc(at('A'), { picture: 5 }));
});
test('places the app does not use are closed', async () => {
  await assertFails(setDoc(doc(as('A'), 'users/A/other/x'), { a: 1 }));
  await assertFails(setDoc(doc(as('A'), 'public/x'), { a: 1 }));
});
