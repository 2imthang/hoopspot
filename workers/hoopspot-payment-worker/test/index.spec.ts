import { env, createExecutionContext, waitOnExecutionContext } from 'cloudflare:test';
import { describe, it, expect } from 'vitest';
import worker from '../src/index';
import { AuthError, verifyIdToken } from '../src/lib/firebase-auth';
import { hmacSha512Hex } from '../src/vnpay';
import { APP_RETURN_LINK } from '../src/handlers/vnpay-return';

const IncomingRequest = Request<unknown, IncomingRequestCfProperties>;

// Các test ở đây chỉ kiểm tra phần logic thuần (xác thực, validation, verify
// chữ ký) không cần gọi Firestore/VNPay thật. Luồng có dữ liệu thật được
// kiểm tra qua `wrangler dev` + app/script với Firestore thật.

async function call(path: string, init?: RequestInit): Promise<Response> {
	const request = new IncomingRequest(`http://example.com${path}`, init);
	const ctx = createExecutionContext();
	const response = await worker.fetch(request, env, ctx);
	await waitOnExecutionContext(ctx);
	return response;
}

function postJson(body: unknown, token?: string): RequestInit {
	const headers: Record<string, string> = { 'Content-Type': 'application/json' };
	if (token) headers.Authorization = `Bearer ${token}`;
	return { method: 'POST', headers, body: JSON.stringify(body) };
}

describe('unknown routes', () => {
	it('404s on anything other than the known routes', async () => {
		expect((await call('/')).status).toBe(404);
	});
});

// Mọi API do app gọi đều phải có Firebase ID Token hợp lệ — không còn tin
// userId/ownerId trong body.
describe.each(['/create-payment-url', '/refund', '/rain-cancel', '/assistant-chat'])('POST %s authentication', (path) => {
	it('401s when the Authorization header is missing, even if body has a userId', async () => {
		const res = await call(path, postJson({ userId: 'victim-uid', bookingIds: ['b1'], bookingId: 'b1', history: [], message: 'hi' }));
		expect(res.status).toBe(401);
		expect(((await res.json()) as { code: string }).code).toBe('unauthenticated');
	});

	it('401s when the token is not a JWT', async () => {
		const res = await call(path, postJson({ bookingId: 'b1' }, 'not-a-token'));
		expect(res.status).toBe(401);
	});

	it('401s when the token is a forged JWT (unknown signing key)', async () => {
		const forged = await signJwt(await newKeyPair(), 'forged-kid', basePayload());
		const res = await call(path, postJson({ bookingId: 'b1' }, forged));
		expect(res.status).toBe(401);
	});
});

describe('GET /vnpay-ipn', () => {
	it('rejects a call with a wrong/missing vnp_SecureHash before touching Firestore', async () => {
		const response = await call(
			'/vnpay-ipn?vnp_TxnRef=FAKE&vnp_Amount=20000000&vnp_ResponseCode=00&vnp_TransactionStatus=00&vnp_SecureHash=deadbeef',
		);
		expect(response.status).toBe(200);
		const body = (await response.json()) as { RspCode: string; Message: string };
		expect(body.RspCode).toBe('97');
		expect(body.Message).toBe('Fail checksum');
	});
});

describe('GET /vnpay-return', () => {
	async function signedQuery(params: Record<string, string>): Promise<string> {
		const qs = new URLSearchParams(Object.keys(params).sort().map((k) => [k, params[k]])).toString();
		return `${qs}&vnp_SecureHash=${await hmacSha512Hex(env.VNP_HASH_SECRET, qs)}`;
	}

	it('không tin tham số khi chữ ký sai, vẫn có nút mở lại app', async () => {
		const response = await call('/vnpay-return?vnp_TxnRef=FAKE&vnp_ResponseCode=00&vnp_SecureHash=deadbeef');
		const html = await response.text();
		expect(response.headers.get('Content-Type')).toContain('text/html');
		expect(html).toContain('Không xác định được kết quả');
		expect(html).toContain(APP_RETURN_LINK);
	});

	it('báo thành công khi VNPay ký đúng kết quả 00 (không tự xác nhận, chờ IPN)', async () => {
		const query = await signedQuery({ vnp_Amount: '30000000', vnp_ResponseCode: '00', vnp_TransactionStatus: '00', vnp_TxnRef: 'ABC' });
		const html = await (await call(`/vnpay-return?${query}`)).text();
		expect(html).toContain('Thanh toán thành công');
	});
});

// --- verifyIdToken với khoá RSA tự sinh (thay cho khoá thật của Google) ---

const PROJECT = 'hoop-spot-e5d61';

function basePayload(overrides: Record<string, unknown> = {}): Record<string, unknown> {
	const now = Math.floor(Date.now() / 1000);
	return { iss: `https://securetoken.google.com/${PROJECT}`, aud: PROJECT, sub: 'uid-123', iat: now - 10, exp: now + 3600, ...overrides };
}

function b64url(data: ArrayBuffer | Uint8Array | string): string {
	const bytes = typeof data === 'string' ? new TextEncoder().encode(data) : new Uint8Array(data);
	let bin = '';
	bytes.forEach((b) => (bin += String.fromCharCode(b)));
	return btoa(bin).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
}

async function newKeyPair(): Promise<CryptoKeyPair> {
	return (await crypto.subtle.generateKey(
		{ name: 'RSASSA-PKCS1-v1_5', modulusLength: 2048, publicExponent: new Uint8Array([1, 0, 1]), hash: 'SHA-256' },
		true,
		['sign', 'verify'],
	)) as CryptoKeyPair;
}

async function signJwt(pair: CryptoKeyPair, kid: string, payload: Record<string, unknown>): Promise<string> {
	const head = b64url(JSON.stringify({ alg: 'RS256', kid, typ: 'JWT' }));
	const body = b64url(JSON.stringify(payload));
	const sig = await crypto.subtle.sign('RSASSA-PKCS1-v1_5', pair.privateKey, new TextEncoder().encode(`${head}.${body}`));
	return `${head}.${body}.${b64url(sig)}`;
}

describe('verifyIdToken', () => {
	it('returns the uid for a valid token', async () => {
		const pair = await newKeyPair();
		const token = await signJwt(pair, 'k1', basePayload());
		await expect(verifyIdToken(token, PROJECT, async () => new Map([['k1', pair.publicKey]]))).resolves.toBe('uid-123');
	});

	it.each([
		['expired', { exp: Math.floor(Date.now() / 1000) - 3600 }],
		['wrong audience', { aud: 'other-project' }],
		['wrong issuer', { iss: 'https://evil.example.com' }],
		['missing uid', { sub: '' }],
	])('rejects a %s token', async (_, overrides) => {
		const pair = await newKeyPair();
		const token = await signJwt(pair, 'k1', basePayload(overrides));
		await expect(verifyIdToken(token, PROJECT, async () => new Map([['k1', pair.publicKey]]))).rejects.toBeInstanceOf(AuthError);
	});

	it('rejects a token signed by a different key', async () => {
		const real = await newKeyPair();
		const attacker = await newKeyPair();
		const token = await signJwt(attacker, 'k1', basePayload());
		await expect(verifyIdToken(token, PROJECT, async () => new Map([['k1', real.publicKey]]))).rejects.toBeInstanceOf(AuthError);
	});

	it('rejects a token whose payload was tampered after signing', async () => {
		const pair = await newKeyPair();
		const [h, , s] = (await signJwt(pair, 'k1', basePayload())).split('.');
		const tampered = `${h}.${b64url(JSON.stringify(basePayload({ sub: 'someone-else' })))}.${s}`;
		await expect(verifyIdToken(tampered, PROJECT, async () => new Map([['k1', pair.publicKey]]))).rejects.toBeInstanceOf(AuthError);
	});
});

import { isLockActive } from '../src/slotLocks';

describe('isLockActive (khoá ca còn chiếm hay không)', () => {
	const now = Date.parse('2026-12-20T10:00:00Z');
	it.each([
		['confirmed', undefined, true],
		['blocked', undefined, true],
		['pendingPayment', '2026-12-20T10:05:00Z', true],
		['pendingPayment', '2026-12-20T09:55:00Z', false],
		['cancelled', undefined, false],
	])('%s (expiresAt=%s) -> %s', (status, expiresAt, expected) => {
		expect(isLockActive({ status, expiresAt }, now)).toBe(expected);
	});
});
