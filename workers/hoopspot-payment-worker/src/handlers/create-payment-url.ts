import type { ServiceAccount } from '../lib/google-auth';
import { getFirestoreAccessToken } from '../lib/google-auth';
import { buildWrite, commitWrites, getDocument } from '../lib/firestore';
import { requireUser } from '../lib/firebase-auth';
import { buildSignedPaymentUrl } from '../vnpay';

interface Env {
	VNP_TMN_CODE: string;
	VNP_HASH_SECRET: string;
	FIREBASE_SERVICE_ACCOUNT_JSON: string;
}

// Không còn nhận `userId` từ body: danh tính người trả tiền lấy từ Firebase
// ID Token (header Authorization), xem lib/firebase-auth.ts.
// `returnUrl` app gửi lên (nếu có) bị bỏ qua: VNPay luôn chuyển người dùng về
// trang /vnpay-return của chính Worker, tránh bị lợi dụng chuyển sang trang lạ.
interface CreatePaymentUrlBody {
	bookingIds: string[];
}

function isValidBody(body: unknown): body is CreatePaymentUrlBody {
	if (typeof body !== 'object' || body === null) return false;
	const b = body as Record<string, unknown>;
	return (
		Array.isArray(b.bookingIds) &&
		b.bookingIds.length > 0 &&
		b.bookingIds.every((id) => typeof id === 'string')
	);
}

// Không tin số tiền từ app gửi lên — tự đọc từng booking trong Firestore rồi
// cộng dồn `pricePerSlot`, để tránh 1 app đã bị sửa đổi yêu cầu thanh toán
// thiếu tiền. Đồng thời chặn luôn việc trả tiền hộ booking của người khác.
async function loadAndValidateBookings(
	projectId: string,
	accessToken: string,
	bookingIds: string[],
	userId: string,
): Promise<{ amount: number } | { error: string; status: number }> {
	let amount = 0;
	for (const bookingId of bookingIds) {
		const doc = await getDocument(projectId, accessToken, `bookings/${bookingId}`);
		if (!doc) return { error: `Không tìm thấy booking ${bookingId}`, status: 404 };
		if (doc.userId !== userId) return { error: `Booking ${bookingId} không thuộc về user này`, status: 403 };
		if (doc.status !== 'pendingPayment') return { error: `Booking ${bookingId} không ở trạng thái chờ thanh toán`, status: 409 };
		amount += doc.pricePerSlot as number;
	}
	return { amount };
}

function randomTxnRef(): string {
	return crypto.randomUUID().replace(/-/g, '').slice(0, 20).toUpperCase();
}

/** Giới hạn số ca trong 1 lần thanh toán để chặn request bất thường. */
const MAX_BOOKINGS_PER_PAYMENT = 20;

export async function handleCreatePaymentUrl(request: Request, env: Env): Promise<Response> {
	const serviceAccount = JSON.parse(env.FIREBASE_SERVICE_ACCOUNT_JSON) as ServiceAccount;
	const projectId = serviceAccount.project_id;
	const userId = await requireUser(request, projectId);
	if (userId instanceof Response) return userId;

	let body: unknown;
	try {
		body = await request.json();
	} catch {
		return Response.json({ error: 'Body không phải JSON hợp lệ' }, { status: 400 });
	}

	if (!isValidBody(body)) {
		return Response.json({ error: 'Thiếu hoặc sai kiểu bookingIds' }, { status: 400 });
	}
	if (body.bookingIds.length > MAX_BOOKINGS_PER_PAYMENT || new Set(body.bookingIds).size !== body.bookingIds.length) {
		return Response.json({ error: 'Danh sách booking không hợp lệ (trùng hoặc quá nhiều)' }, { status: 400 });
	}

	const accessToken = await getFirestoreAccessToken(serviceAccount);
	const validation = await loadAndValidateBookings(projectId, accessToken, body.bookingIds, userId);
	if ('error' in validation) {
		return Response.json({ error: validation.error }, { status: validation.status });
	}

	const txnRef = randomTxnRef();
	await commitWrites(projectId, accessToken, [
		buildWrite(projectId, `payments/${txnRef}`, {
			userId,
			bookingIds: body.bookingIds,
			amount: validation.amount,
			status: 'pending',
			createdAt: new Date(),
		}),
	]);

	const paymentUrl = await buildSignedPaymentUrl({
		amount: validation.amount,
		orderInfo: `Thanh toan ${body.bookingIds.length} ca san HoopSpot`,
		txnRef,
		returnUrl: `${new URL(request.url).origin}/vnpay-return`,
		tmnCode: env.VNP_TMN_CODE,
		hashSecret: env.VNP_HASH_SECRET,
		ipAddr: request.headers.get('CF-Connecting-IP') ?? '127.0.0.1',
	});

	return Response.json({ paymentUrl, txnRef });
}
