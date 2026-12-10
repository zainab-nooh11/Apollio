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

// ── Admin and reports
test('admin: removes a challenge', () => assertSucceeds(db('admin').doc('challenges/live').update({ status: 'removed' })));
test('admin: player cannot remove a challenge', () => assertFails(db('bob').doc('challenges/ch1').update({ status: 'removed' })));
test('report: valid report raises reportCount', () => {
  const d = db('bob'); const b = d.batch();
  b.set(d.collection('reports').doc(), { targetType: 'quiz', targetId: 'pubQuiz', targetTitle: 'Quiz', reason: 'Wrong', source: 'player', reporterId: 'bob', status: 'open', createdAt: FV.serverTimestamp() });
  b.update(d.doc('quizzes/pubQuiz'), { reportCount: FV.increment(1) });
  return assertSucceeds(b.commit());
});
test('report: extra fields (fake resolvedBy) rejected', () => assertFails(db('bob').collection('reports').add({ targetType: 'quiz', targetId: 'pubQuiz', targetTitle: 'Quiz', reason: 'x', source: 'player', reporterId: 'bob', status: 'open', resolvedBy: 'admin', createdAt: FV.serverTimestamp() })));
test('report: players cannot read reports', () => assertFails(db('bob').collection('reports').get()));
