/**
 * Xác thực người gọi API bằng Firebase ID Token.
 *
 * App gửi header `Authorization: Bearer <idToken>` (token do Firebase Auth cấp
 * cho người dùng đang đăng nhập, sống khoảng 1 giờ). Worker tự kiểm tra chữ
 * ký token bằng khoá công khai của Google rồi lấy `uid` từ token — KHÔNG tin
 * `userId`/`ownerId` do app gửi trong body nữa, vì app đã bị sửa đổi có thể
 * gửi bất kỳ giá trị nào.
 *
 * Các bước kiểm tra theo tài liệu Firebase "Verify ID tokens using a
 * third-party JWT library":
 * - Header: `alg = RS256`, `kid` khớp 1 khoá công khai hiện hành của Google.
 * - Payload: `aud` = project id, `iss` = https://securetoken.google.com/<project>,
 *   `exp` chưa qua, `iat` không ở tương lai, `sub` (uid) không rỗng.
 * - Chữ ký RS256 hợp lệ.
 */

const JWKS_URL = 'https://www.googleapis.com/service_accounts/v1/jwk/securetoken@system.gserviceaccount.com';
/** Cho phép lệch đồng hồ nhỏ giữa máy chủ Google và Cloudflare. */
const CLOCK_SKEW_SECONDS = 60;

interface Jwk {
	kid: string;
	n: string;
	e: string;
	kty: string;
	alg: string;
}

export class AuthError extends Error {}

// Cache khoá công khai trong bộ nhớ của isolate — Google xoay khoá vài ngày
// một lần, header Cache-Control cho biết thời hạn.
let cachedKeys: { keys: Map<string, CryptoKey>; expiresAt: number } | null = null;

async function getPublicKeys(): Promise<Map<string, CryptoKey>> {
	if (cachedKeys && cachedKeys.expiresAt > Date.now()) return cachedKeys.keys;

	const res = await fetch(JWKS_URL);
	if (!res.ok) throw new AuthError('Không tải được khoá công khai của Firebase');
	const { keys } = (await res.json()) as { keys: Jwk[] };

	const map = new Map<string, CryptoKey>();
	for (const jwk of keys) {
		const key = await crypto.subtle.importKey(
			'jwk',
			{ kty: jwk.kty, n: jwk.n, e: jwk.e, alg: 'RS256', ext: true },
			{ name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' },
			false,
			['verify'],
		);
		map.set(jwk.kid, key);
	}

	const maxAge = Number(/max-age=(\d+)/.exec(res.headers.get('Cache-Control') ?? '')?.[1] ?? 3600);
	cachedKeys = { keys: map, expiresAt: Date.now() + maxAge * 1000 };
	return map;
}

function base64UrlDecode(input: string): Uint8Array {
	const base64 = input.replace(/-/g, '+').replace(/_/g, '/').padEnd(Math.ceil(input.length / 4) * 4, '=');
	const binary = atob(base64);
	const bytes = new Uint8Array(binary.length);
	for (let i = 0; i < binary.length; i++) bytes[i] = binary.charCodeAt(i);
	return bytes;
}

function decodeJson(part: string): Record<string, unknown> {
	try {
		return JSON.parse(new TextDecoder().decode(base64UrlDecode(part))) as Record<string, unknown>;
	} catch {
		throw new AuthError('Token không đúng định dạng');
	}
}

/** Nguồn khoá công khai theo `kid` — mặc định tải từ Google, test có thể truyền khoá tự sinh. */
export type KeyResolver = () => Promise<Map<string, CryptoKey>>;

/** Trả về `uid` nếu token hợp lệ, ngược lại ném [AuthError]. */
export async function verifyIdToken(token: string, projectId: string, resolveKeys: KeyResolver = getPublicKeys): Promise<string> {
	const parts = token.split('.');
	if (parts.length !== 3) throw new AuthError('Token không đúng định dạng');
	const [headerB64, payloadB64, signatureB64] = parts;

	const header = decodeJson(headerB64);
	const payload = decodeJson(payloadB64);
	if (header.alg !== 'RS256' || typeof header.kid !== 'string') throw new AuthError('Thuật toán ký không hợp lệ');

	const now = Math.floor(Date.now() / 1000);
	if (payload.aud !== projectId) throw new AuthError('Token không thuộc project này');
	if (payload.iss !== `https://securetoken.google.com/${projectId}`) throw new AuthError('Nguồn cấp token không hợp lệ');
	if (typeof payload.exp !== 'number' || payload.exp + CLOCK_SKEW_SECONDS < now) throw new AuthError('Token đã hết hạn');
	if (typeof payload.iat !== 'number' || payload.iat - CLOCK_SKEW_SECONDS > now) throw new AuthError('Thời điểm cấp token không hợp lệ');
	if (typeof payload.sub !== 'string' || payload.sub.length === 0) throw new AuthError('Token thiếu uid');

	const keys = await resolveKeys();
	const key = keys.get(header.kid);
	if (!key) throw new AuthError('Khoá ký không còn hiệu lực');

	const valid = await crypto.subtle.verify(
		'RSASSA-PKCS1-v1_5',
		key,
		base64UrlDecode(signatureB64),
		new TextEncoder().encode(`${headerB64}.${payloadB64}`),
	);
	if (!valid) throw new AuthError('Chữ ký token không hợp lệ');

	return payload.sub;
}

/**
 * Đọc header `Authorization: Bearer <token>` và xác thực. Trả về `uid` hoặc 1
 * Response 401 dựng sẵn để handler trả thẳng về cho app.
 */
export async function requireUser(request: Request, projectId: string): Promise<string | Response> {
	const header = request.headers.get('Authorization') ?? '';
	const match = /^Bearer\s+(.+)$/i.exec(header);
	if (!match) {
		return Response.json({ error: 'Thiếu token đăng nhập', code: 'unauthenticated' }, { status: 401 });
	}
	try {
		return await verifyIdToken(match[1].trim(), projectId);
	} catch (e) {
		const message = e instanceof AuthError ? e.message : 'Không xác thực được người dùng';
		return Response.json({ error: message, code: 'unauthenticated' }, { status: 401 });
	}
}
