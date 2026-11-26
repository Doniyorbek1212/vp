const test = require('node:test');
const assert = require('node:assert');
const { allocateClientIp, createRateLimiter, isValidWgKey, isValidDeviceId, safeEqual } = require('./server');

test('isValidWgKey accepts real keys and rejects shell payloads', () => {
  assert.ok(isValidWgKey('xTIBA5rboUvnH4htodjb6e697QjLERt1NAB4mZqp8Dg='));
  assert.ok(!isValidWgKey("x'; rm -rf / #"));
  assert.ok(!isValidWgKey('xTIBA5rboUvnH4htodjb6e697QjLERt1NAB4mZqp8Dg= ; id'));
  assert.ok(!isValidWgKey(''));
  assert.ok(!isValidWgKey(undefined));
});

test('isValidDeviceId rejects guessable legacy ids', () => {
  assert.ok(!isValidDeviceId('aegis-1730000000000'));
  assert.ok(!isValidDeviceId('<img src=x onerror=alert(1)>aaaaaaaaaaaaaaaaaaaaaa'));
  assert.ok(isValidDeviceId('Zx8_k2-PqL9mN3vB7cR1tY5wA0sD4fG6'));
});

test('allocateClientIp returns first free address and null when full', () => {
  assert.strictEqual(allocateClientIp([]), '10.66.66.2');
  assert.strictEqual(allocateClientIp([{ ip: '10.66.66.2' }, { ip: '10.66.66.4' }]), '10.66.66.3');
  const full = [];
  for (let i = 2; i <= 254; i += 1) full.push({ ip: `10.66.66.${i}` });
  assert.strictEqual(allocateClientIp(full), null);
});

test('rate limiter blocks after max hits and resets after window', () => {
  const limited = createRateLimiter({ windowMs: 1000, max: 2 });
  assert.strictEqual(limited('a', 0), false);
  assert.strictEqual(limited('a', 10), false);
  assert.strictEqual(limited('a', 20), true);
  assert.strictEqual(limited('b', 20), false);
  assert.strictEqual(limited('a', 1001), false);
});

test('safeEqual compares strings', () => {
  assert.ok(safeEqual('secret-password', 'secret-password'));
  assert.ok(!safeEqual('secret-password', 'secret-passwore'));
  assert.ok(!safeEqual('', 'x'));
});
