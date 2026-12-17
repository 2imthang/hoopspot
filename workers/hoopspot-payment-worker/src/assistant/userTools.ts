/**
 * Function tra cứu dữ liệu CỦA CHÍNH người đang hỏi (lượt đặt, thanh toán,
 * sân yêu thích). uid lấy từ Firebase ID Token đã xác minh — model không
 * truyền được uid của người khác, và mọi booking đọc ra đều được kiểm tra
 * `userId` trước khi trả về.
 */

import type { FirestoreDoc } from '../lib/firestore';
import { getDocument, runQuery } from '../lib/firestore';
import type { ToolContext } from './context';
import { loadRatings, todayVn, toCard, cardForModel } from './context';

type Args = Record<string, unknown>;
type Result = Record<string, unknown>;

/** Trạng thái hiển thị giống `BookingDisplayStatus` ở app. */
export function displayStatus(f: Record<string, unknown>, nowMs: number): string {
	const refund = f.refundStatus as string | undefined;
	if (refund === 'refund_pending' || refund === 'refund_failed') return 'đang xử lý hoàn tiền';
	switch (f.status) {
		case 'pendingPayment':
			return Date.parse(String(f.expiresAt ?? '')) > nowMs ? 'chờ thanh toán' : 'hết hạn giữ chỗ';
		case 'confirmed': {
			const end = String(f.timeSlot ?? '').split('-')[1] ?? '00:00';
			const endMs = Date.parse(`${f.date}T${end}:00+07:00`);
			return endMs <= nowMs ? 'đã chơi' : 'sắp tới';
		}
		case 'completed':
			return 'đã chơi';
		case 'cancelled':
			return refund === 'refunded' ? 'đã hủy, đã hoàn tiền' : 'đã hủy';
		default:
			return String(f.status);
	}
}

const FILTERS: Record<string, string[]> = {
	sap_toi: ['sắp tới'],
	da_choi: ['đã chơi'],
	da_huy: ['đã hủy', 'đã hủy, đã hoàn tiền', 'đang xử lý hoàn tiền'],
	cho_thanh_toan: ['chờ thanh toán'],
};

async function courtNames(ctx: ToolContext, ids: string[]): Promise<Map<string, string>> {
	const map = new Map<string, string>();
	await Promise.all(
		[...new Set(ids)].map(async (id) => {
			const c = await getDocument(ctx.projectId, ctx.accessToken, `courts/${id}`);
			map.set(id, String(c?.name ?? 'Sân đã xóa'));
		}),
	);
	return map;
}

export async function getBookingHistory(ctx: ToolContext, args: Args): Promise<Result> {
	const docs = await runQuery(ctx.projectId, ctx.accessToken, 'bookings', [{ field: 'userId', value: ctx.userId }]);
	const wanted = FILTERS[String(args.trang_thai ?? '')];
	const rows = docs
		.map((d) => ({ d, status: displayStatus(d.fields, ctx.nowMs) }))
		.filter((x) => x.status !== 'hết hạn giữ chỗ' && (!wanted || wanted.includes(x.status)))
		.sort((a, b) => `${b.d.fields.date}${b.d.fields.timeSlot}`.localeCompare(`${a.d.fields.date}${a.d.fields.timeSlot}`))
		.slice(0, 10);
	const names = await courtNames(ctx, rows.map((x) => String(x.d.fields.courtId)));
	return {
		hom_nay: todayVn(ctx.nowMs),
		so_luong: rows.length,
		luot_dat: rows.map(({ d, status }) => ({
			booking_id: d.id,
			san: names.get(String(d.fields.courtId)),
			ngay: d.fields.date,
			ca: d.fields.timeSlot,
			gia: d.fields.pricePerSlot,
			trang_thai: status,
		})),
	};
}

async function ownBooking(ctx: ToolContext, bookingId: unknown): Promise<FirestoreDoc | null> {
	if (typeof bookingId !== 'string' || !/^[A-Za-z0-9_-]{6,40}$/.test(bookingId)) return null;
	const f = await getDocument(ctx.projectId, ctx.accessToken, `bookings/${bookingId}`);
	if (!f || f.userId !== ctx.userId) return null; // không lộ lượt đặt của người khác
	return { id: bookingId, fields: f };
}

const REFUND_TEXT: Record<string, string> = {
	refunded: 'đã hoàn tiền',
	not_eligible: 'không được hoàn (hủy trong vòng 6 tiếng)',
	refund_pending: 'đang chờ quản trị viên xử lý hoàn tiền',
	refund_failed: 'VNPay chưa hoàn được, đang xử lý lại',
};

export async function getBookingDetail(ctx: ToolContext, args: Args): Promise<Result> {
	const b = await ownBooking(ctx, args.booking_id);
	if (!b) return { error: 'Không tìm thấy lượt đặt này trong tài khoản của bạn. Hãy gọi get_booking_history để lấy đúng mã.' };
	const names = await courtNames(ctx, [String(b.fields.courtId)]);
	return {
		booking_id: b.id,
		san: names.get(String(b.fields.courtId)),
		ngay: b.fields.date,
		ca: b.fields.timeSlot,
		gia: b.fields.pricePerSlot,
		trang_thai: displayStatus(b.fields, ctx.nowMs),
		...paymentInfo(b),
	};
}

function paymentInfo(b: FirestoreDoc): Result {
	const f = b.fields;
	return {
		da_thanh_toan: Boolean(f.txnRef),
		ma_giao_dich: f.txnRef ?? null,
		thanh_toan_luc: f.paidAt ?? null,
		hoan_tien: f.refundStatus ? REFUND_TEXT[String(f.refundStatus)] ?? f.refundStatus : 'không phát sinh',
		hoan_tien_luc: f.refundedAt ?? null,
	};
}

export async function getPaymentStatus(ctx: ToolContext, args: Args): Promise<Result> {
	const b = await ownBooking(ctx, args.booking_id);
	if (!b) return { error: 'Không tìm thấy lượt đặt này trong tài khoản của bạn.' };
	return { booking_id: b.id, trang_thai: displayStatus(b.fields, ctx.nowMs), ...paymentInfo(b) };
}

export async function getUserFavorites(ctx: ToolContext): Promise<Result> {
	const fav = await getDocument(ctx.projectId, ctx.accessToken, `favorites/${ctx.userId}`);
	const ids = ((fav?.courtIds as string[] | undefined) ?? []).slice(0, 10);
	if (ids.length === 0) return { so_luong: 0, ket_qua: [] };
	const docs = (
		await Promise.all(
			ids.map(async (id) => {
				const f = await getDocument(ctx.projectId, ctx.accessToken, `courts/${id}`);
				return f && f.isHidden !== true ? { id, fields: f } : null;
			}),
		)
	).filter((d): d is FirestoreDoc => d !== null);
	await loadRatings(ctx, docs.map((d) => d.id));
	const cards = docs.map((d) => toCard(d, ctx));
	ctx.cards = cards.slice(0, 5);
	return { so_luong: docs.length, ket_qua: cards.map((c, i) => cardForModel(c, docs[i].fields)) };
}
