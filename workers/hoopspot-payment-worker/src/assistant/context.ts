/**
 * Ngữ cảnh dùng chung cho mọi function của Trợ lý ảo + các hàm tiện ích nhỏ
 * (giờ Việt Nam, sinh ca, khoảng cách, thẻ sân trả về cho app).
 */

import type { FirestoreDoc } from '../lib/firestore';
import { runCountSum, runQuery } from '../lib/firestore';

export interface LatLng {
	lat: number;
	lng: number;
}

export interface CourtCard {
	courtId: string;
	name: string;
	address: string;
	pricePerSlot: number;
	isOutdoor: boolean;
	imageUrl: string | null;
	ratingAverage: number;
	ratingCount: number;
	distanceKm: number | null;
}

export interface ToolContext {
	projectId: string;
	accessToken: string;
	/** uid lấy từ Firebase ID Token — mọi function "của tôi" chỉ đọc dữ liệu của uid này. */
	userId: string;
	location: LatLng | null;
	nowMs: number;
	/** Thẻ sân sẽ gửi kèm câu trả lời để app vẽ card (lần tra cứu sân gần nhất). */
	cards: CourtCard[];
	/** Cache điểm đánh giá trong 1 lượt hỏi (đọc `reviews` 1 lần). */
	ratings?: Map<string, { sum: number; count: number }>;
	hiddenReviews?: { courtId: string; rating: number }[];
}

const VN_OFFSET_MS = 7 * 60 * 60 * 1000;

/** `yyyy-MM-dd` hôm nay theo giờ Việt Nam. */
export function todayVn(nowMs: number): string {
	return new Date(nowMs + VN_OFFSET_MS).toISOString().slice(0, 10);
}

/** Giờ hiện tại (0-23) theo giờ Việt Nam. */
export function hourVn(nowMs: number): number {
	return new Date(nowMs + VN_OFFSET_MS).getUTCHours();
}

const WEEKDAY_KEYS = ['sun', 'mon', 'tue', 'wed', 'thu', 'fri', 'sat'];

export function weekdayKeyOf(dateStr: string): string {
	return WEEKDAY_KEYS[new Date(`${dateStr}T00:00:00Z`).getUTCDay()];
}

/** Giống `generateDaySlots` ở app: ca 2 tiếng cố định, từ giờ mở tới giờ đóng. */
export function generateSlots(openTime: string, closeTime: string): string[] {
	const openHour = Number(openTime.split(':')[0]);
	const closeHour = Number(closeTime.split(':')[0]);
	const pad = (n: number) => String(n).padStart(2, '0');
	const slots: string[] = [];
	for (let h = openHour; h + 2 <= closeHour; h += 2) slots.push(`${pad(h)}:00-${pad(h + 2)}:00`);
	return slots;
}

/** Khoảng cách đường chim bay (km) — công thức Haversine. */
export function distanceKm(a: LatLng, b: LatLng): number {
	const rad = (d: number) => (d * Math.PI) / 180;
	const dLat = rad(b.lat - a.lat);
	const dLng = rad(b.lng - a.lng);
	const h = Math.sin(dLat / 2) ** 2 + Math.cos(rad(a.lat)) * Math.cos(rad(b.lat)) * Math.sin(dLng / 2) ** 2;
	return 2 * 6371 * Math.asin(Math.sqrt(h));
}

/**
 * Điểm đánh giá của đúng các sân cần hiển thị. Mỗi sân dùng 1 truy vấn tổng
 * hợp (count + sum) thay vì đọc toàn bộ collection reviews — trước đây mỗi
 * câu hỏi tốn ~500 lượt đọc Firestore (vượt hạn mức gói miễn phí khi chạy
 * thực nghiệm 150 câu). Đánh giá bị Quản trị viên ẩn (ít) được trừ ra sau.
 */
const RATING_CACHE_MS = 60_000;
const ratingCache = new Map<string, { at: number; sum: number; count: number }>();

export async function loadRatings(ctx: ToolContext, courtIds: string[]): Promise<Map<string, { sum: number; count: number }>> {
	const map = (ctx.ratings ??= new Map());
	for (const id of courtIds) {
		const hit = ratingCache.get(id);
		if (hit && ctx.nowMs - hit.at <= RATING_CACHE_MS) map.set(id, { sum: hit.sum, count: hit.count });
	}
	if (courtIds.every((id) => map.has(id))) return map;
	if (!ctx.hiddenReviews) {
		const hidden = await runQuery(ctx.projectId, ctx.accessToken, 'reviews', [{ field: 'isHidden', value: true }]);
		ctx.hiddenReviews = hidden.map((h) => ({ courtId: String(h.fields.courtId), rating: Number(h.fields.rating ?? 0) }));
	}
	const missing = [...new Set(courtIds)].filter((id) => !map.has(id));
	await Promise.all(
		missing.map(async (id) => {
			const all = await runCountSum(ctx.projectId, ctx.accessToken, 'reviews', [{ field: 'courtId', value: id }], 'rating');
			const hidden = ctx.hiddenReviews!.filter((h) => h.courtId === id);
			const hiddenSum = hidden.reduce((s, h) => s + h.rating, 0);
			const value = { count: all.count - hidden.length, sum: all.sum - hiddenSum };
			map.set(id, value);
			ratingCache.set(id, { at: ctx.nowMs, ...value });
		}),
	);
	return map;
}

export function courtLocation(fields: Record<string, unknown>): LatLng | null {
	const loc = fields.location as { latitude?: number; longitude?: number } | undefined;
	if (!loc || loc.latitude === undefined || loc.longitude === undefined) return null;
	return { lat: loc.latitude, lng: loc.longitude };
}

export function toCard(doc: FirestoreDoc, ctx: ToolContext): CourtCard {
	const f = doc.fields;
	const rating = ctx.ratings?.get(doc.id);
	const loc = courtLocation(f);
	const images = (f.imageUrls as string[] | undefined) ?? [];
	return {
		courtId: doc.id,
		name: String(f.name ?? ''),
		address: String(f.address ?? ''),
		pricePerSlot: Number(f.pricePerSlot ?? 0),
		isOutdoor: f.isOutdoor === true,
		imageUrl: images[0] ?? null,
		ratingAverage: rating ? Math.round((rating.sum / rating.count) * 10) / 10 : 0,
		ratingCount: rating?.count ?? 0,
		distanceKm: ctx.location && loc ? Math.round(distanceKm(ctx.location, loc) * 10) / 10 : null,
	};
}

/** Dạng gọn gửi lại cho model (khoá tiếng Việt cho dễ đọc trong prompt). */
export function cardForModel(card: CourtCard, fields: Record<string, unknown>): Record<string, unknown> {
	return {
		court_id: card.courtId,
		ten_san: card.name,
		dia_chi: card.address,
		gia_mot_ca: card.pricePerSlot,
		loai_san: card.isOutdoor ? 'ngoài trời' : 'trong nhà',
		tien_ich: fields.amenities ?? [],
		diem_danh_gia: card.ratingCount > 0 ? card.ratingAverage : 'chưa có',
		so_danh_gia: card.ratingCount,
		...(card.distanceKm !== null ? { khoang_cach_km: card.distanceKm } : {}),
	};
}
