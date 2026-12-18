/**
 * Function tra cứu SÂN cho Trợ lý ảo — chỉ đọc Firestore, không ghi.
 */

import type { FirestoreDoc } from '../lib/firestore';
import { getDocument, runQuery } from '../lib/firestore';
import { isLockActive } from '../slotLocks';
import type { ToolContext } from './context';
import { cardForModel, generateSlots, hourVn, loadRatings, toCard, todayVn, weekdayKeyOf } from './context';

type Args = Record<string, unknown>;
type Result = Record<string, unknown>;

// Danh sách sân ít thay đổi: giữ trong bộ nhớ của Worker 60 giây để không
// phải đọc lại ~30 document sân cho mỗi câu hỏi (tiết kiệm hạn mức đọc).
const COURT_CACHE_MS = 60_000;
let courtCache: { at: number; docs: FirestoreDoc[] } | null = null;

async function visibleCourts(ctx: ToolContext): Promise<FirestoreDoc[]> {
	if (!courtCache || ctx.nowMs - courtCache.at > COURT_CACHE_MS) {
		courtCache = { at: ctx.nowMs, docs: await runQuery(ctx.projectId, ctx.accessToken, 'courts', [{ field: 'isHidden', value: false }]) };
	}
	const docs = courtCache.docs;
	await loadRatings(ctx, docs.map((d) => d.id));
	return docs;
}

function remember(ctx: ToolContext, docs: FirestoreDoc[]): Result[] {
	const cards = docs.map((d) => toCard(d, ctx));
	ctx.cards = cards.slice(0, 5);
	return cards.map((c, i) => cardForModel(c, docs[i].fields));
}

/** Chữ thường + bỏ dấu tiếng Việt, để "Cau Giay" vẫn khớp "Cầu Giấy". */
function fold(text: string): string {
	return text.normalize('NFD').replace(/[\u0300-\u036f]/g, '').replace(/đ/g, 'd').replace(/Đ/g, 'd').toLowerCase().trim();
}

export async function searchCourts(ctx: ToolContext, args: Args): Promise<Result> {
	const khuVuc = args.khu_vuc ? fold(args.khu_vuc as string) : undefined;
	const min = args.gia_toi_thieu as number | undefined;
	const max = args.gia_toi_da as number | undefined;
	const wants = ((args.tien_ich as string[] | undefined) ?? []).map(fold);
	const loai = args.loai_san as string | undefined;
	let docs = (await visibleCourts(ctx)).filter((d) => {
		const f = d.fields;
		const text = fold(`${f.name ?? ''} ${f.address ?? ''}`);
		if (khuVuc && !text.includes(khuVuc)) return false;
		const price = Number(f.pricePerSlot ?? 0);
		if (min && price < min) return false;
		if (max && price > max) return false;
		if (loai === 'trong_nha' && f.isOutdoor === true) return false;
		if (loai === 'ngoai_troi' && f.isOutdoor !== true) return false;
		const have = ((f.amenities as string[] | undefined) ?? []).map(fold);
		// So khớp hai chiều: "nhà vệ sinh sạch sẽ" vẫn khớp tiện ích "Nhà vệ sinh".
		return wants.every((w) => have.some((h) => h.includes(w) || w.includes(h)));
	});
	const price = (d: FirestoreDoc) => Number(d.fields.pricePerSlot ?? 0);
	const score = (d: FirestoreDoc) => {
		const r = ctx.ratings?.get(d.id);
		return r ? r.sum / r.count : 0;
	};
	if (args.sap_xep === 'gia_tang') docs = docs.sort((a, b) => price(a) - price(b));
	if (args.sap_xep === 'gia_giam') docs = docs.sort((a, b) => price(b) - price(a));
	if (args.sap_xep === 'danh_gia') docs = docs.sort((a, b) => score(b) - score(a));
	const result = remember(ctx, docs.slice(0, 8));
	return { ket_qua: result, so_luong: result.length };
}

export async function searchCourtsByLocation(ctx: ToolContext, args: Args): Promise<Result> {
	if (!ctx.location) {
		return { error: 'App chưa gửi vị trí GPS. Hãy nhờ người dùng bật định vị, hoặc hỏi khu vực để dùng search_courts.' };
	}
	const radius = (args.ban_kinh_km as number | undefined) ?? 10;
	const max = args.gia_toi_da as number | undefined;
	const docs = await visibleCourts(ctx);
	const withDistance = docs
		.map((d) => ({ d, km: toCard(d, ctx).distanceKm }))
		.filter((x) => x.km !== null && x.km <= radius && (!max || Number(x.d.fields.pricePerSlot ?? 0) <= max))
		.sort((a, b) => a.km! - b.km!);
	const result = remember(ctx, withDistance.slice(0, 8).map((x) => x.d));
	return { ket_qua: result, so_luong: result.length, ban_kinh_km: radius };
}

function hoursOf(fields: Record<string, unknown>): Record<string, string> {
	const names: Record<string, string> = { mon: 'Thứ 2', tue: 'Thứ 3', wed: 'Thứ 4', thu: 'Thứ 5', fri: 'Thứ 6', sat: 'Thứ 7', sun: 'Chủ nhật' };
	const schedule = (fields.weeklySchedule as Record<string, Record<string, unknown>> | undefined) ?? {};
	const out: Record<string, string> = {};
	for (const [key, label] of Object.entries(names)) {
		const day = schedule[key];
		out[label] = day?.isOpen ? `${day.openTime}-${day.closeTime}` : 'Đóng cửa';
	}
	return out;
}

async function courtDoc(ctx: ToolContext, courtId: unknown): Promise<FirestoreDoc | null> {
	if (typeof courtId !== 'string' || !/^[A-Za-z0-9_-]{6,40}$/.test(courtId)) return null;
	const fields = await getDocument(ctx.projectId, ctx.accessToken, `courts/${courtId}`);
	if (!fields || fields.isHidden === true) return null;
	return { id: courtId, fields };
}

export async function getCourtDetail(ctx: ToolContext, args: Args): Promise<Result> {
	const doc = await courtDoc(ctx, args.court_id);
	if (!doc) return { error: 'Không tìm thấy sân (court_id sai hoặc sân đã ẩn). Hãy gọi search_courts để lấy đúng mã.' };
	await loadRatings(ctx, [doc.id]);
	const card = remember(ctx, [doc])[0];
	return {
		...card,
		gio_mo_cua: hoursOf(doc.fields),
		ngay_nghi_dac_biet: doc.fields.closedDates ?? [],
		chu_san: doc.fields.ownerName || 'không rõ',
		so_dien_thoai: doc.fields.phone || 'không có',
	};
}

export async function compareCourts(ctx: ToolContext, args: Args): Promise<Result> {
	const ids = ((args.court_ids as string[] | undefined) ?? []).slice(0, 4);
	if (ids.length < 2) return { error: 'Cần ít nhất 2 mã sân để so sánh.' };
	const docs = (await Promise.all(ids.map((id) => courtDoc(ctx, id)))).filter((d): d is FirestoreDoc => d !== null);
	await loadRatings(ctx, docs.map((d) => d.id));
	if (docs.length < 2) return { error: 'Không tìm đủ sân để so sánh, hãy tìm lại bằng search_courts.' };
	const rows = remember(ctx, docs).map((row, i) => ({ ...row, gio_mo_cua: hoursOf(docs[i].fields) }));
	return { so_sanh: rows };
}

export async function getCourtReviews(ctx: ToolContext, args: Args): Promise<Result> {
	const doc = await courtDoc(ctx, args.court_id);
	if (!doc) return { error: 'Không tìm thấy sân.' };
	const reviews = (await runQuery(ctx.projectId, ctx.accessToken, 'reviews', [{ field: 'courtId', value: doc.id }]))
		.filter((r) => r.fields.isHidden !== true)
		.sort((a, b) => String(b.fields.createdAt).localeCompare(String(a.fields.createdAt)));
	const sum = reviews.reduce((s, r) => s + Number(r.fields.rating ?? 0), 0);
	return {
		ten_san: doc.fields.name,
		diem_trung_binh: reviews.length ? Math.round((sum / reviews.length) * 10) / 10 : 'chưa có',
		so_danh_gia: reviews.length,
		gan_nhat: reviews.slice(0, 5).map((r) => ({ so_sao: r.fields.rating, nhan_xet: r.fields.comment })),
	};
}

/** Ca còn đặt được: trong giờ mở cửa, không phải ngày nghỉ, chưa qua giờ, chưa bị giữ/đặt/khóa. */
export async function availableSlots(ctx: ToolContext, doc: FirestoreDoc, date: string): Promise<{ slots: string[]; note?: string }> {
	if (!/^\d{4}-\d{2}-\d{2}$/.test(date)) return { slots: [], note: 'Ngày phải có dạng yyyy-MM-dd' };
	const today = todayVn(ctx.nowMs);
	if (date < today) return { slots: [], note: 'Ngày này đã qua' };
	if (((doc.fields.closedDates as string[] | undefined) ?? []).includes(date)) return { slots: [], note: 'Sân nghỉ vào ngày này' };
	const schedule = (doc.fields.weeklySchedule as Record<string, Record<string, unknown>> | undefined)?.[weekdayKeyOf(date)];
	if (!schedule?.isOpen) return { slots: [], note: 'Sân đóng cửa vào ngày này' };
	const locks = await runQuery(ctx.projectId, ctx.accessToken, 'slotLocks', [
		{ field: 'courtId', value: doc.id },
		{ field: 'date', value: date },
	]);
	const taken = new Set(locks.filter((l) => isLockActive(l.fields, ctx.nowMs)).map((l) => l.fields.timeSlot as string));
	const nowHour = hourVn(ctx.nowMs);
	const slots = generateSlots(String(schedule.openTime), String(schedule.closeTime)).filter(
		(s) => !taken.has(s) && (date !== today || Number(s.slice(0, 2)) > nowHour),
	);
	return { slots };
}

export async function checkAvailableSlots(ctx: ToolContext, args: Args): Promise<Result> {
	const doc = await courtDoc(ctx, args.court_id);
	if (!doc) return { error: 'Không tìm thấy sân.' };
	const { slots, note } = await availableSlots(ctx, doc, String(args.ngay ?? ''));
	return { ten_san: doc.fields.name, ngay: args.ngay, khung_gio_trong: slots, ...(note ? { ghi_chu: note } : {}) };
}

export { courtDoc };
