import type { ServiceAccount } from '../lib/google-auth';
import { getFirestoreAccessToken } from '../lib/google-auth';
import { buildWrite, commitWrites, getDocument } from '../lib/firestore';
import { bookingSlotRef, buildLockWrites, type BookingSlotRef } from '../slotLocks';
import { verifyVnpaySignature } from '../vnpay';

interface Env {
	VNP_HASH_SECRET: string;
	FIREBASE_SERVICE_ACCOUNT_JSON: string;
}

// Format bắt buộc VNPay yêu cầu ở mọi phản hồi IPN — không phải body thường,
// VNPay đọc đúng field RspCode để biết có cần gọi lại IPN nữa không.
function ipnResponse(rspCode: string, message: string): Response {
	return Response.json({ RspCode: rspCode, Message: message });
}

export async function handleVnpayIpn(url: URL, env: Env): Promise<Response> {
	const params = Object.fromEntries(url.searchParams.entries());

	// 1. Verify chữ ký TRƯỚC TIÊN — không tin bất kỳ field nào khác cho tới
	// khi biết chắc lời gọi này thật sự đến từ VNPay (có khóa bí mật mới ký
	// đúng được), tránh ai đó tự gọi vào route này để giả mạo xác nhận thanh toán.
	const isValidSignature = await verifyVnpaySignature(params, env.VNP_HASH_SECRET);
	if (!isValidSignature) {
		return ipnResponse('97', 'Fail checksum');
	}
	const result = await applyVnpayResult(params, env);
	return ipnResponse(result.rspCode, result.message);
}

export interface VnpayResult {
	rspCode: string;
	message: string;
}

/**
 * Ghi kết quả giao dịch vào Firestore. Chỉ gọi SAU KHI đã kiểm tra chữ ký
 * VNPay. Dùng chung cho IPN và cho trang quay về (vnpay-return.ts) — idempotent
 * nhờ kiểm tra `payment.status !== 'pending'`, nên gọi từ hai nơi không bị ghi 2 lần.
 */
export async function applyVnpayResult(params: Record<string, string>, env: Env): Promise<VnpayResult> {
	const serviceAccount = JSON.parse(env.FIREBASE_SERVICE_ACCOUNT_JSON) as ServiceAccount;
	const accessToken = await getFirestoreAccessToken(serviceAccount);
	const projectId = serviceAccount.project_id;

	const txnRef = params['vnp_TxnRef'];
	const payment = await getDocument(projectId, accessToken, `payments/${txnRef}`);
	if (!payment) {
		return { rspCode: '01', message: 'Order not found' };
	}

	// 2. Idempotency (TASK-022): VNPay có thể gọi IPN lặp lại cho cùng 1 giao
	// dịch (mất mạng, timeout...). Nếu đơn đã xử lý rồi (khác 'pending') thì
	// báo lại thành công luôn, KHÔNG ghi đè/confirm lần 2.
	if (payment.status !== 'pending') {
		return { rspCode: '02', message: 'Order already confirmed' };
	}

	const receivedAmount = Number(params['vnp_Amount']) / 100;
	if (receivedAmount !== payment.amount) {
		return { rspCode: '04', message: 'Invalid amount' };
	}

	const isSuccess = params['vnp_ResponseCode'] === '00' && params['vnp_TransactionStatus'] === '00';
	const bookingIds = (payment.bookingIds as string[]) ?? [];

	// Đọc lại từng booking để biết ca nào cần chuyển khoá sang trạng thái cuối.
	const slotRefs: BookingSlotRef[] = [];
	for (const bookingId of bookingIds) {
		const booking = await getDocument(projectId, accessToken, `bookings/${bookingId}`);
		if (booking) slotRefs.push(bookingSlotRef(bookingId, booking));
	}
	// Thành công -> khoá ca vĩnh viễn; thất bại -> nhả ca ngay, không chờ hết 10 phút.
	const locks = await buildLockWrites(projectId, accessToken, slotRefs, isSuccess ? 'confirmed' : 'cancelled');
	// Trường hợp hiếm: tiền về SAU khi hết giữ chỗ và ca đã bị người khác đặt
	// lại. Không được xác nhận trùng -> hủy booking này, đánh dấu chờ hoàn tiền
	// để Quản trị viên thấy trong "Giao dịch" và xử lý.
	const conflicted = new Set(isSuccess ? locks.conflicts : []);
	// Lưu kèm vào booking để người chơi xem "Chi tiết thanh toán" (client
	// không có quyền đọc `payments`).
	const paidAt = new Date();
	const vnpTransactionNo = params['vnp_TransactionNo'] ?? '';

	await commitWrites(projectId, accessToken, [
		...locks.writes,
		buildWrite(
			projectId,
			`payments/${txnRef}`,
			{
				status: isSuccess ? 'success' : 'failed',
				vnp_TransactionNo: params['vnp_TransactionNo'] ?? '',
				// `vnp_PayDate` (thời điểm giao dịch gốc) là tham số bắt buộc khi
				// gọi Refund API sau này (TASK-025) — lưu lại ngay lúc này vì đây
				// là nơi duy nhất VNPay gửi giá trị đó cho mình.
				vnp_PayDate: params['vnp_PayDate'] ?? '',
			},
			['status', 'vnp_TransactionNo', 'vnp_PayDate'],
		),
		...bookingIds.map((bookingId) =>
			conflicted.has(bookingId)
				? buildWrite(
						projectId,
						`bookings/${bookingId}`,
						{ status: 'cancelled', txnRef, paidAt, vnp_TransactionNo: vnpTransactionNo, refundStatus: 'refund_pending', cancelReason: 'slot_conflict' },
						['status', 'txnRef', 'paidAt', 'vnp_TransactionNo', 'refundStatus', 'cancelReason'],
					)
				: buildWrite(
						projectId,
						`bookings/${bookingId}`,
						// `txnRef` trỏ ngược lại payment gốc — TASK-025 cần để tra vnp_TransactionNo/vnp_PayDate khi hoàn tiền.
						isSuccess ? { status: 'confirmed', txnRef, paidAt, vnp_TransactionNo: vnpTransactionNo } : { status: 'cancelled' },
						isSuccess ? ['status', 'txnRef', 'paidAt', 'vnp_TransactionNo'] : ['status'],
					),
		),
	]);

	return { rspCode: '00', message: 'Confirm Success' };
}
