'use strict';
// Photo de profil Cfx.re du lobby : seules les URL du forum sont affichées.
// Lancer depuis la racine : node --test tests/js/lobby_avatar.test.js
const test = require('node:test');
const assert = require('node:assert/strict');
const path = require('node:path');

const avatar = require(path.join(__dirname, '..', '..', 'server-data', 'resources', '[gunfight]',
  'gf_lobby', 'html', 'js', 'avatar.js'));

test('accepte les photos du forum Cfx.re', () => {
  const url = 'https://forum.cfx.re/user_avatar/forum.cfx.re/root/120/1292_2.png';
  assert.equal(avatar.urlSure(url), url);
  const lettre = 'https://forum.cfx.re/letter_avatar_proxy/v4/letter/j/8edcca/120.png';
  assert.equal(avatar.urlSure(lettre), lettre);
});

test('refuse tout le reste', () => {
  assert.equal(avatar.urlSure('https://exemple.com/a.png'), null);
  assert.equal(avatar.urlSure('http://forum.cfx.re/user_avatar/a.png'), null);
  assert.equal(avatar.urlSure('https://forum.cfx.re/user_avatar/a".png'), null);
  assert.equal(avatar.urlSure('https://forum.cfx.re/user_avatar/../x.png'), null);
  assert.equal(avatar.urlSure(null), null);
  assert.equal(avatar.urlSure({}), null);
});

test('accepte aussi les photos Steam et Discord', () => {
  const steam = 'https://avatars.fastly.steamstatic.com/ab12cd_full.jpg';
  assert.equal(avatar.urlSure(steam), steam);
  const discord = 'https://cdn.discordapp.com/avatars/42/a1b2c3.png?size=128';
  assert.equal(avatar.urlSure(discord), discord);
  assert.equal(avatar.urlSure('https://cdn.discordapp.com.evil.com/avatars/1/a.png'), null);
});
