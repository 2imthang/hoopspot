/**
 * Khoá ca (`slotLocks/{courtId}_{date}_{timeSlot}`) — mỗi ca của 1 sân có
 * đúng 1 document khoá. App tạo khoá trong Firestore Transaction lúc đặt
 * (trạng thái `pendingPayment`, giữ 10 phút); Worker là nơi DUY NHẤT chuyển
 * khoá sang trạng thái cuối cùng:
 *
 * - IPN thanh toán thành công  -> `confirmed` (ca bị chiếm vĩnh viễn).
 * - IPN thanh toán thất bại     -> `cancelled` (nhả ca ngay).
 * - Hủy / hoàn tiền / hủy do mưa -> `cancelled` (nhả ca cho người khác đặt).
 *
 * Quy tắc "ca còn bị chiếm" (phải khớp với app `slot_lock_status.dart`):
 * `confirmed`/`blocked` luôn chiếm; `pendingPayment` chỉ chiếm khi chưa quá
 * `expiresAt`; `cancelled` không chiếm.
 */
import { buildWrite, getDocument } from './lib/firestore';

export function slotLockId(courtId: string, date: string, timeSlot: string): string {
	return `${courtId}_${date}_${timeSlot}`;
}

export function isLockActive(lock: Record<string, unknown>, nowMs: number): boolean {
	const status = lock.status as string;
	if (status === 'confirmed' || status === 'blocked') return true;
	if (status === 'pendingPayment') {
		const expiresAt = lock.expiresAt ? new Date(lock.expiresAt as string).getTime() : 0;
		return expiresAt > nowMs;
	}
	return false;
}

export interface BookingSlotRef {
	id: string;
	courtId: string;
	date: string;
	timeSlot: string;
}

export function bookingSlotRef(bookingId: string, booking: Record<string, unknown>): BookingSlotRef {
	return {
		id: bookingId,
		courtId: booking.courtId as string,
		date: booking.date as string,
		timeSlot: booking.timeSlot as string,
	};
}

/**
 * Dựng các lệnh ghi đổi trạng thái khoá ca của [bookings] sang [status].
 * Chỉ đổi khoá còn thuộc đúng booking đó — nếu giữ chỗ đã hết hạn và người
 * khác đã đặt lại ca này (khoá trỏ sang booking khác) thì KHÔNG đụng vào, và
 * trả booking đó trong `conflicts` để nơi gọi xử lý.
 */
export async function buildLockWrites(
	projectId: string,
	accessToken: string,
	bookings: BookingSlotRef[],
	status: 'confirmed' | 'cancelled',
) {
	const writes = [];
	const conflicts: string[] = [];
	for (const b of bookings) {
		const path = `slotLocks/${slotLockId(b.courtId, b.date, b.timeSlot)}`;
		const lock = await getDocument(projectId, accessToken, path);
		if (lock && lock.bookingId !== b.id) {
			conflicts.push(b.id);
			continue;
		}
		writes.push(
			buildWrite(projectId, path, { bookingId: b.id, courtId: b.courtId, date: b.date, timeSlot: b.timeSlot, status }, [
				'bookingId',
				'courtId',
				'date',
				'timeSlot',
				'status',
			]),
		);
	}
	return { writes, conflicts };
}
