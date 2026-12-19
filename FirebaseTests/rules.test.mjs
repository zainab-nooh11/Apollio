import { test, before, after, beforeEach } from 'node:test';
import { readFileSync } from 'node:fs';
import { initializeTestEnvironment, assertSucceeds, assertFails } from '@firebase/rules-unit-testing';
import firebase from 'firebase/compat/app';
import 'firebase/compat/firestore';

const FV = firebase.firestore.FieldValue;
const TS = firebase.firestore.Timestamp;
let env;
const db = (uid) => (uid ? env.authenticatedContext(uid, { email: `${uid}@test.com`, firebase: { sign_in_provider: 'password' } }) : env.unauthenticatedContext()).firestore();

const questions = [{ id: 'q1', type: 'multipleChoice', text: 'Capital of Bahrain?', options: ['Manama', 'Riffa'] }];
const quiz = (owner, visibility, status) => ({ ownerId: owner, ownerName: owner, title: 'Quiz', description: '', categoryId: 'general',
  difficulty: 'easy', secondsPerQuestion: 10, visibility, status, shuffleQuestions: true, shuffleAnswers: true, language: 'en',
  questions, playCount: 0, reportCount: 0 });
const challenge = (extra = {}) => ({ name: 'Ch', hostId: 'alice', hostName: 'Alice', quizId: 'pubQuiz', quizTitle: 'Quiz',
  categoryId: 'general', categoryName: 'General', questionCount: 1, secondsPerQuestion: 10, visibility: 'public',
  maxPlayers: 2, playerCount: 0, status: 'waiting', currentQuestionIndex: -1, answersOpen: false, reportCount: 0, ...extra });
const player = (name) => ({ name, isReady: false, hasLeft: false, joinedAt: FV.serverTimestamp() });

before(async () => {
  env = await initializeTestEnvironment({ projectId: 'demo-apollio', firestore: { rules: readFileSync('../firestore.rules', 'utf8'), host: '127.0.0.1', port: 8080 } });
});
after(async () => env.cleanup());

beforeEach(async () => {
  await env.clearFirestore();
  await env.withSecurityRulesDisabled(async (ctx) => {
    const d = ctx.firestore();
    for (const u of ['alice', 'bob', 'carol', 'dave']) await d.doc(`users/${u}`).set({ role: 'player', status: 'active', fullName: u, username: u, reportCount: 0 });
    await d.doc('users/admin').set({ role: 'admin', status: 'active' });
    await d.doc('quizzes/pubQuiz').set(quiz('alice', 'public', 'published'));
    await d.doc('quizzes/pubQuiz/private/answers').set({ answers: { q1: 0 } });
    await d.doc('quizzes/privQuiz').set(quiz('alice', 'private', 'published'));
    await d.doc('quizzes/privQuiz/private/answers').set({ answers: { q1: 0 } });
    await d.doc('quizzes/draftQuiz').set(quiz('alice', 'public', 'draft'));
    await d.doc('quizzes/draftQuiz/private/answers').set({ answers: { q1: 0 } });
    await d.doc('challenges/ch1').set(challenge());
    await d.doc('challenges/chPrivate').set(challenge({ visibility: 'private' }));
    // A live challenge with bob and carol, question 0 open now.
    await d.doc('challenges/live').set(challenge({ status: 'live', playerCount: 2, currentQuestionIndex: 0, answersOpen: true,
      currentQuestion: { text: 'Capital of Bahrain?', options: ['Manama', 'Riffa'], type: 'multipleChoice' }, questionStartedAt: TS.now() }));
    await d.doc('challenges/live/players/bob').set({ name: 'bob', isReady: true, hasLeft: false });
    await d.doc('challenges/live/players/carol').set({ name: 'carol', isReady: true, hasLeft: false });
    await d.doc('challenges/live/answers/0_carol').set({ playerId: 'carol', questionIndex: 0, selectedIndex: 1, answeredAt: TS.now() });
    // Same, but the question started 60 s ago with a 10 s limit.
    await d.doc('challenges/late').set(challenge({ status: 'live', playerCount: 1, currentQuestionIndex: 0, answersOpen: true,
      questionStartedAt: TS.fromMillis(Date.now() - 60000) }));
    await d.doc('challenges/late/players/bob').set({ name: 'bob', isReady: true, hasLeft: false });
  });
});

const join = (uid, id = 'ch1', delta = 1) => {
  const d = db(uid); const b = d.batch();
  b.set(d.doc(`challenges/${id}/players/${uid}`), player(uid));
  if (delta) b.update(d.doc(`challenges/${id}`), { playerCount: FV.increment(delta) });
  return b.commit();
};
const answer = (uid, id = 'live', q = 0, selectedIndex = 0) =>
  db(uid).doc(`challenges/${id}/answers/${q}_${uid}`).set({ playerId: uid, questionIndex: q, selectedIndex, answeredAt: FV.serverTimestamp() });

// ── Quizzes and answer protection
test('quiz: signed-out users cannot read a quiz', () => assertFails(db(null).doc('quizzes/pubQuiz').get()));
test('quiz: a player reads a published quiz, which has no correctIndex', async () => {
  const s = await assertSucceeds(db('bob').doc('quizzes/pubQuiz').get());
  if ('correctIndex' in s.data().questions[0]) throw new Error('correctIndex leaked');
});
test('answers: owner reads own answer key', () => assertSucceeds(db('alice').doc('quizzes/privQuiz/private/answers').get()));
test('answers: admin reads any answer key', () => assertSucceeds(db('admin').doc('quizzes/privQuiz/private/answers').get()));
test('answers: player cannot read a private quiz answer key', () => assertFails(db('bob').doc('quizzes/privQuiz/private/answers').get()));
test('answers: player cannot read a draft quiz answer key', () => assertFails(db('bob').doc('quizzes/draftQuiz/private/answers').get()));
test('answers: player CAN read a public published key (needed to host it — known limit)', () => assertSucceeds(db('bob').doc('quizzes/pubQuiz/private/answers').get()));
test('answers: player cannot change someone else\'s answer key', () => assertFails(db('bob').doc('quizzes/pubQuiz/private/answers').set({ answers: { q1: 1 } })));
test('answers: owner creates quiz and answer key in one batch', () => {
  const d = db('alice'); const b = d.batch();
  b.set(d.doc('quizzes/newQuiz'), { ...quiz('alice', 'public', 'draft'), createdAt: FV.serverTimestamp() });
  b.set(d.doc('quizzes/newQuiz/private/answers'), { answers: { q1: 1 } });
  return assertSucceeds(b.commit());
});
test('answers: owner deletes quiz and answer key together', () => {
  const d = db('alice'); const b = d.batch();
  b.delete(d.doc('quizzes/pubQuiz')); b.delete(d.doc('quizzes/pubQuiz/private/answers'));
  return assertSucceeds(b.commit());
});

// ── Users
test('users: player cannot read another profile', () => assertFails(db('bob').doc('users/alice').get()));
test('users: admin reads any profile', () => assertSucceeds(db('admin').doc('users/alice').get()));
test('users: player cannot make themselves admin', () => assertFails(db('bob').doc('users/bob').update({ role: 'admin' })));

// ── Creating challenges
test('create: player hosts a public published quiz', () => assertSucceeds(db('bob').doc('challenges/new').set(challenge({ hostId: 'bob', status: 'draft' }))));
test('create: cannot host someone else\'s private quiz', () => assertFails(db('bob').doc('challenges/new').set(challenge({ hostId: 'bob', quizId: 'privQuiz' }))));
test('create: cannot host a draft quiz', () => assertFails(db('alice').doc('challenges/new').set(challenge({ quizId: 'draftQuiz' }))));
test('create: 50 players allowed', () => assertSucceeds(db('alice').doc('challenges/new').set(challenge({ maxPlayers: 50 }))));
test('create: 51 players rejected', () => assertFails(db('alice').doc('challenges/new').set(challenge({ maxPlayers: 51 }))));
test('create: 1 player rejected', () => assertFails(db('alice').doc('challenges/new').set(challenge({ maxPlayers: 1 }))));
test('create: cannot copy the question list into a challenge', () => assertFails(db('alice').doc('challenges/new').set(challenge({ questions }))));
test('create: cannot host for someone else', () => assertFails(db('bob').doc('challenges/new').set(challenge())));

// ── Discover and privacy
test('list: public challenges query works', () => assertSucceeds(db('bob').collection('challenges').where('visibility', '==', 'public').where('status', 'in', ['waiting', 'live']).get()));
test('list: unfiltered query (would include private) rejected', () => assertFails(db('bob').collection('challenges').get()));
test('get: a private challenge opens by ID (after the join code)', () => assertSucceeds(db('bob').doc('challenges/chPrivate').get()));

// ── Joining and player limit
test('join: player joins with playerCount + 1', () => assertSucceeds(join('bob')));
test('join: playerCount + 1 without a player document rejected', () => assertFails(db('bob').doc('challenges/ch1').update({ playerCount: FV.increment(1) })));
test('join: player document without playerCount + 1 rejected', () => assertFails(join('bob', 'ch1', 0)));
test('join: the host cannot join their own challenge', () => assertFails(join('alice')));
test('join: a full challenge rejects the next player', async () => {
  await assertSucceeds(join('bob')); await assertSucceeds(join('carol'));
  await assertFails(join('dave'));
});
test('join: cannot join a live challenge', () => assertFails(join('dave', 'live')));
test('leave: delete player document with playerCount - 1', async () => {
  await assertSucceeds(join('bob'));
  const d = db('bob'); const b = d.batch();
  b.delete(d.doc('challenges/ch1/players/bob')); b.update(d.doc('challenges/ch1'), { playerCount: FV.increment(-1) });
  await assertSucceeds(b.commit());
});
test('ready: player marks themselves ready', async () => {
  await assertSucceeds(join('bob'));
  await assertSucceeds(db('bob').doc('challenges/ch1/players/bob').update({ isReady: true }));
});
test('ready: cannot mark another player ready', async () => {
  await assertSucceeds(join('bob'));
  await assertFails(db('carol').doc('challenges/ch1/players/bob').update({ isReady: true }));
});

// ── Live questions and answers
test('host: cannot put correctIndex in the current question', () => assertFails(db('alice').doc('challenges/live').update({ currentQuestion: { text: 'x', options: ['a', 'b'], type: 'multipleChoice', correctIndex: 0 } })));
test('host: cannot reveal the answer while answers are open', () => assertFails(db('alice').doc('challenges/live').update({ revealedAnswerIndex: 0 })));
test('host: closes the question and reveals the answer', () => assertSucceeds(db('alice').doc('challenges/live').update({ answersOpen: false, revealedAnswerIndex: 0 })));
test('host: opens the next question', () => assertSucceeds(db('alice').doc('challenges/live').update({ currentQuestionIndex: 1, answersOpen: true, revealedAnswerIndex: null,
  currentQuestion: { text: 'Next?', options: ['True', 'False'], type: 'trueFalse' }, questionStartedAt: FV.serverTimestamp() })));
test('host: writes final results once', () => assertSucceeds(db('alice').doc('challenges/live').update({ status: 'completed', answersOpen: false,
  results: { bob: { name: 'bob', score: 900, correctCount: 1, totalSeconds: 3, rank: 1, xpEarned: 50 } } })));
test('player: cannot write results or scores', () => assertFails(db('bob').doc('challenges/live').update({ results: { bob: { score: 9999 } } })));
test('player: cannot change challenge status', () => assertFails(db('bob').doc('challenges/live').update({ status: 'completed' })));
test('answer: player answers the open question', () => assertSucceeds(answer('bob')));
test('answer: time ran out (selectedIndex null) accepted', () => assertSucceeds(answer('bob', 'live', 0, null)));
test('answer: cannot answer twice / change an answer', async () => {
  await assertSucceeds(answer('bob'));
  await assertFails(answer('bob', 'live', 0, 1));
});
test('answer: cannot answer another question', () => assertFails(answer('bob', 'live', 1)));
test('answer: out-of-range option rejected', () => assertFails(answer('bob', 'live', 0, 5)));
test('answer: non-player cannot answer', () => assertFails(answer('dave')));
test('answer: cannot answer for someone else', () => assertFails(db('bob').doc('challenges/live/answers/0_dave').set({ playerId: 'dave', questionIndex: 0, selectedIndex: 0, answeredAt: FV.serverTimestamp() })));
test('answer: rejected after the countdown ends', () => assertFails(answer('bob', 'late')));
test('answer: rejected after the host closes the question', async () => {
  await assertSucceeds(db('alice').doc('challenges/live').update({ answersOpen: false, revealedAnswerIndex: 0 }));
  await assertFails(answer('bob'));
});
test('answer: player cannot read another player\'s answer', () => assertFails(db('bob').doc('challenges/live/answers/0_carol').get()));
test('answer: host lists all answers for a question', () => assertSucceeds(db('alice').collection('challenges/live/answers').where('questionIndex', '==', 0).get()));
test('leave live: player sets hasLeft', () => assertSucceeds(db('bob').doc('challenges/live/players/bob').update({ hasLeft: true })));

// ── Live game (Feature 4): standings after each question, ending, leaving
const standings = { bob: { name: 'bob', score: 900, correctCount: 1, answeredCount: 1, totalSeconds: 2, rank: 1, lastPoints: 900, lastOutcome: 'correct', hasLeft: false } };
const reveal = (uid, extra = {}) => db(uid).doc('challenges/live').update({ answersOpen: false, revealedAnswerIndex: 0, standings, lastScoredQuestionIndex: 0, ...extra });
test('live: host closes, reveals and saves the standings after a question', () => assertSucceeds(reveal('alice')));
test('live: player cannot write standings', () => assertFails(db('bob').doc('challenges/live').update({ standings })));
test('live: host cannot reveal while answers are still open', () => assertFails(db('alice').doc('challenges/live').update({ revealedAnswerIndex: 0, standings, lastScoredQuestionIndex: 0 })));
test('live: lastScoredQuestionIndex cannot go backwards', async () => {
  await assertSucceeds(reveal('alice'));
  await assertFails(db('alice').doc('challenges/live').update({ lastScoredQuestionIndex: -1 }));
});
test('live: standings cannot be written before the challenge is live', () => assertFails(db('alice').doc('challenges/ch1').update({ standings })));
test('live: final results cannot be changed after completion', async () => {
  await assertSucceeds(db('alice').doc('challenges/live').update({ status: 'completed', answersOpen: false,
    results: { bob: { name: 'bob', score: 900, correctCount: 1, totalSeconds: 3, rank: 1, xpEarned: 50 } } }));
  await assertFails(db('alice').doc('challenges/live').update({ results: { bob: { name: 'bob', score: 9999, correctCount: 1, totalSeconds: 3, rank: 1, xpEarned: 50 } } }));
});
test('live: completed challenge cannot go back to live', async () => {
  await assertSucceeds(db('alice').doc('challenges/live').update({ status: 'completed', answersOpen: false }));
  await assertFails(db('alice').doc('challenges/live').update({ status: 'live' }));
});
test('live: a player who left cannot answer', async () => {
  await assertSucceeds(db('bob').doc('challenges/live/players/bob').update({ hasLeft: true }));
  await assertFails(answer('bob'));
});
test('live: player cannot mark another player as left', () => assertFails(db('carol').doc('challenges/live/players/bob').update({ hasLeft: true })));
test('live: player cannot undo leaving', async () => {
  await assertSucceeds(db('bob').doc('challenges/live/players/bob').update({ hasLeft: true }));
  await assertFails(db('bob').doc('challenges/live/players/bob').update({ hasLeft: false }));
});
test('live: players read the standings in the challenge', () => assertSucceeds(db('bob').doc('challenges/live').get()));

// ── Challenge setup (Feature 2): drafts, settings, opening the lobby
const seed = (path, data) => env.withSecurityRulesDisabled((ctx) => ctx.firestore().doc(path).set(data));
const draft = (extra = {}) => seed('challenges/draft1', challenge({ status: 'draft', ...extra }));
// Opens the lobby like the app: reserve joinCodes/{code} and update the challenge in one transaction.
const openLobby = (uid, id, code, extra = {}) => {
  const d = db(uid);
  return d.runTransaction(async (t) => {
    await t.get(d.doc(`joinCodes/${code}`));
    t.set(d.doc(`joinCodes/${code}`), { challengeId: id, hostId: uid });
    t.set(d.doc(`challenges/${id}`), { status: 'waiting', joinCode: code, ...extra }, { merge: true });
  });
};

test('setup: host saves a new draft', () => assertSucceeds(db('alice').doc('challenges/new').set(challenge({ status: 'draft', createdAt: FV.serverTimestamp() }))));
test('setup: empty challenge name rejected', () => assertFails(db('alice').doc('challenges/new').set(challenge({ status: 'draft', name: '' }))));
test('setup: challenge name over 50 characters rejected', () => assertFails(db('alice').doc('challenges/new').set(challenge({ status: 'draft', name: 'x'.repeat(51) }))));
test('setup: cannot create a challenge that is already live', () => assertFails(db('alice').doc('challenges/new').set(challenge({ status: 'live' }))));
test('setup: host edits a draft\'s settings', async () => {
  await draft();
  await assertSucceeds(db('alice').doc('challenges/draft1').update({ name: 'Friday Night', visibility: 'private', maxPlayers: 50 }));
});
test('setup: editing a draft to 51 players rejected', async () => {
  await draft();
  await assertFails(db('alice').doc('challenges/draft1').update({ maxPlayers: 51 }));
});
test('setup: another player cannot edit or read someone\'s draft', async () => {
  await draft();
  await assertFails(db('bob').doc('challenges/draft1').update({ name: 'Mine now' }));
  await assertFails(db('bob').doc('challenges/draft1').get());
});
test('setup: host lists their own challenges (drafts included)', async () => {
  await draft();
  await assertSucceeds(db('alice').collection('challenges').where('hostId', '==', 'alice').get());
});
test('setup: listing another host\'s challenges rejected', () => assertFails(db('bob').collection('challenges').where('hostId', '==', 'alice').get()));
test('setup: a draft switches to another quiz the host may use', async () => {
  await draft();
  await assertSucceeds(db('alice').doc('challenges/draft1').update({ quizId: 'privQuiz' }));
});
test('setup: a draft cannot switch to someone else\'s private quiz', async () => {
  await draft({ hostId: 'bob' });
  await assertFails(db('bob').doc('challenges/draft1').update({ quizId: 'privQuiz' }));
});
test('setup: the quiz cannot change once the lobby is open', () => assertFails(db('alice').doc('challenges/ch1').update({ quizId: 'privQuiz' })));
test('lobby: host opens the lobby with a reserved join code', async () => {
  await draft();
  await assertSucceeds(openLobby('alice', 'draft1', '123456'));
});
test('lobby: a new challenge opens straight into the lobby with its code', () => {
  const d = db('alice');
  return assertSucceeds(d.runTransaction(async (t) => {
    await t.get(d.doc('joinCodes/654321'));
    t.set(d.doc('joinCodes/654321'), { challengeId: 'fresh', hostId: 'alice' });
    t.set(d.doc('challenges/fresh'), challenge({ joinCode: '654321' }));
  }));
});
test('lobby: a join code not reserved for the challenge rejected', async () => {
  await draft();
  await seed('joinCodes/111111', { challengeId: 'ch1', hostId: 'alice' });
  await assertFails(db('alice').doc('challenges/draft1').update({ status: 'waiting', joinCode: '111111' }));
});
test('lobby: a code already used by another challenge cannot be taken', async () => {
  await draft();
  await seed('joinCodes/222222', { challengeId: 'ch1', hostId: 'alice' });
  await assertFails(openLobby('alice', 'draft1', '222222'));
});
test('lobby: cannot open the lobby once the quiz is no longer published', async () => {
  await draft({ hostId: 'bob' });
  await seed('quizzes/pubQuiz', quiz('alice', 'public', 'draft'));
  await assertFails(openLobby('bob', 'draft1', '333333'));
});
test('status: a draft cannot skip the lobby and go live', async () => {
  await draft();
  await assertFails(db('alice').doc('challenges/draft1').update({ status: 'live' }));
});
test('status: a completed challenge cannot be reopened', async () => {
  await seed('challenges/done', challenge({ status: 'completed' }));
  await assertFails(db('alice').doc('challenges/done').update({ status: 'waiting' }));
});
test('status: a waiting challenge cannot go back to draft', () => assertFails(db('alice').doc('challenges/ch1').update({ status: 'draft' })));
test('players: host cannot raise playerCount', () => assertFails(db('alice').doc('challenges/ch1').update({ playerCount: 1 })));
test('delete: host deletes an empty draft', async () => {
  await draft();
  await assertSucceeds(db('alice').doc('challenges/draft1').delete());
});
test('delete: host deletes an empty waiting challenge and frees its code', async () => {
  await seed('joinCodes/444444', { challengeId: 'ch1', hostId: 'alice' });
  const d = db('alice'); const b = d.batch();
  b.delete(d.doc('challenges/ch1')); b.delete(d.doc('joinCodes/444444'));
  await assertSucceeds(b.commit());
});
/// Like the app: the challenge with its players, answers and join code in one transaction.
const deleteAll = async (uid, id, related) => {
  const d = db(uid);
  return d.runTransaction(async (t) => {
    await t.get(d.doc(`challenges/${id}`));
    related.forEach((path) => t.delete(d.doc(path)));
    t.delete(d.doc(`challenges/${id}`));
  });
};
const liveDocs = ['challenges/live/players/bob', 'challenges/live/players/carol', 'challenges/live/answers/0_carol', 'joinCodes/555555'];
const isGone = (path) => env.withSecurityRulesDisabled(async (ctx) => {
  if ((await ctx.firestore().doc(path).get()).exists) throw new Error(`${path} was left behind`);
});
test('delete: host deletes a waiting challenge with a joined player and its code', async () => {
  await seed('joinCodes/444444', { challengeId: 'ch1', hostId: 'alice' });
  await join('bob');
  await assertSucceeds(deleteAll('alice', 'ch1', ['challenges/ch1/players/bob', 'joinCodes/444444']));
  for (const path of ['challenges/ch1', 'challenges/ch1/players/bob', 'joinCodes/444444']) await isGone(path);
});
test('delete: host deletes a live challenge with players, answers and code', async () => {
  await seed('joinCodes/555555', { challengeId: 'live', hostId: 'alice' });
  await assertSucceeds(deleteAll('alice', 'live', liveDocs));
  for (const path of ['challenges/live', ...liveDocs]) await isGone(path);
});
test('delete: a full 50-player challenge with 20 answered questions', async () => {
  const paths = [];
  for (let p = 0; p < 50; p++) {
    paths.push(`challenges/live/players/p${p}`);
    for (let q = 0; q < 20; q++) paths.push(`challenges/live/answers/${q}_p${p}`);
  }
  await env.withSecurityRulesDisabled(async (ctx) => {
    for (const path of paths) ctx.firestore().doc(path).set({ name: 'p' });
    await ctx.firestore().waitForPendingWrites();
  });
  await assertSucceeds(deleteAll('alice', 'live', paths));
});
test('delete: host cannot delete players or answers of a live challenge on their own', async () => {
  await assertFails(db('alice').doc('challenges/live/players/bob').delete());
  await assertFails(db('alice').doc('challenges/live/answers/0_carol').delete());
});
test('delete: a player cannot delete the challenge, other players or answers', async () => {
  await assertFails(deleteAll('bob', 'live', []));
  await assertFails(deleteAll('bob', 'live', liveDocs.slice(0, 3)));
  await assertFails(db('carol').doc('challenges/live/answers/0_carol').delete());
});
test('delete: host cannot delete a completed or admin-removed challenge', async () => {
  for (const status of ['completed', 'removed']) {
    await seed(`challenges/${status}`, challenge({ status }));
    await assertFails(db('alice').doc(`challenges/${status}`).delete());
  }
});
for (const id of ['ch1', 'live']) {
  test(`delete: a player following the ${id === 'live' ? 'live' : 'waiting'} challenge is told it's gone, not denied`, async () => {
    if (id === 'ch1') await join('bob');
    let stop;
    const gone = new Promise((resolve, reject) => {
      stop = db('bob').doc(`challenges/${id}`).onSnapshot((s) => { if (!s.exists) resolve(); else ready(); }, reject);
    });
    let ready; const first = new Promise((r) => { ready = r; });
    await first;
    await deleteAll('alice', id, id === 'ch1' ? ['challenges/ch1/players/bob'] : liveDocs.slice(0, 3));
    await gone; stop();
    // Reopening the app later also finds it missing.
    const s = await assertSucceeds(db('bob').doc(`challenges/${id}`).get());
    if (s.exists) throw new Error('still there');
  });
}
test('delete: another player cannot delete a challenge', () => assertFails(db('bob').doc('challenges/ch1').delete()));

// ── Admin and reports
test('admin: removes a challenge', () => assertSucceeds(db('admin').doc('challenges/live').update({ status: 'removed' })));
test('admin: player cannot remove a challenge', () => assertFails(db('bob').doc('challenges/ch1').update({ status: 'removed' })));
// ───────────── Challenge lobby (Feature 3) ─────────────

const start = (uid, ready = ['bob', 'carol'], id = 'ch1') =>
  db(uid).doc(`challenges/${id}`).update({ status: 'live', startedAt: FV.serverTimestamp(), readyAtStart: ready });
// A lobby with these players; `ready` lists who is ready.
const lobbyWith = async (joined, ready = joined) => {
  await seed('challenges/ch1', challenge({ maxPlayers: 4, playerCount: joined.length }));
  for (const uid of joined) await seed(`challenges/ch1/players/${uid}`, { name: uid, isReady: ready.includes(uid), hasLeft: false });
};

test('start: host starts with 2 ready players', async () => { await lobbyWith(['bob', 'carol']); await assertSucceeds(start('alice')); });
test('start: 2 ready and 1 waiting can start', async () => {
  await lobbyWith(['bob', 'carol', 'dave'], ['bob', 'carol']);
  await assertSucceeds(start('alice'));
});
test('start: 3 joined but only 1 ready rejected', async () => {
  await lobbyWith(['bob', 'carol', 'dave'], ['bob']);
  await assertFails(start('alice', ['bob', 'carol']));
});
test('start: naming a player who is not ready rejected', async () => {
  await lobbyWith(['bob', 'carol'], ['bob']);
  await assertFails(start('alice', ['bob', 'carol']));
});
test('start: the same ready player twice rejected', async () => { await lobbyWith(['bob', 'carol']); await assertFails(start('alice', ['bob', 'bob'])); });
test('start: a player who left (no document) rejected', async () => { await lobbyWith(['bob']); await assertFails(start('alice', ['bob', 'carol'])); });
test('start: without readyAtStart rejected', async () => {
  await lobbyWith(['bob', 'carol']);
  await assertFails(db('alice').doc('challenges/ch1').update({ status: 'live', startedAt: FV.serverTimestamp() }));
});
test('start: host cannot start an empty lobby', async () => { await lobbyWith([]); await assertFails(start('alice')); });
test('start: a player cannot start the challenge', async () => { await lobbyWith(['bob', 'carol']); await assertFails(start('bob')); });
test('start: a draft cannot skip the lobby', async () => {
  await seed('challenges/ch1', challenge({ status: 'draft', playerCount: 2 }));
  await assertFails(start('alice'));
});
test('start: readyAtStart cannot be changed once live', () => assertFails(db('alice').doc('challenges/live').update({ readyAtStart: ['x', 'y'] })));
test('lobby: host sees the joined players', async () => { await lobbyWith(['bob', 'carol']); await assertSucceeds(db('alice').collection('challenges/ch1/players').get()); });
test('lobby: host listens to the waiting challenge', async () => { await lobbyWith(['bob', 'carol']); await assertSucceeds(db('alice').doc('challenges/ch1').get()); });
test('lobby: player cannot mark ready after the start', () => assertFails(db('bob').doc('challenges/live/players/bob').update({ isReady: false })));

test('report: valid report raises reportCount', () => {
  const d = db('bob'); const b = d.batch();
  b.set(d.collection('reports').doc(), { targetType: 'quiz', targetId: 'pubQuiz', targetTitle: 'Quiz', reason: 'Wrong', source: 'player', reporterId: 'bob', status: 'open', createdAt: FV.serverTimestamp() });
  b.update(d.doc('quizzes/pubQuiz'), { reportCount: FV.increment(1) });
  return assertSucceeds(b.commit());
});
test('report: extra fields (fake resolvedBy) rejected', () => assertFails(db('bob').collection('reports').add({ targetType: 'quiz', targetId: 'pubQuiz', targetTitle: 'Quiz', reason: 'x', source: 'player', reporterId: 'bob', status: 'open', resolvedBy: 'admin', createdAt: FV.serverTimestamp() })));
test('report: players cannot read reports', () => assertFails(db('bob').collection('reports').get()));
