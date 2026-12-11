/**
 * POST /assistant-chat — Trợ lý ảo (Google Gemini API + Function Calling).
 *
 * Vì sao nằm trong Worker, không gọi Gemini trực tiếp từ app: API key của
 * Gemini là 1 "khoá cần bảo mật" giống key VNPay — nếu gọi thẳng từ Flutter,
 * key sẽ nằm trong APK và ai decompile cũng lấy được. Worker đứng giữa giữ
 * key, app chỉ gửi câu hỏi + nhận câu trả lời (giống mô hình ở
 * create-payment-url.ts).
 *
 * Model được PHÉP tự tra cứu dữ liệu thật qua 3 function (search_courts,
 * get_court_detail, check_available_slots) — không bao giờ tự bịa thông
 * tin sân/giá/khung giờ (ép bằng systemInstruction + bằng việc các function
 * này đọc thẳng Firestore).
 *
 * Model KHÔNG được tự tạo booking thật. Khi người dùng đồng ý 1 khung giờ,
 * model chỉ gọi `propose_booking` — worker KHÔNG viết Firestore ở bước này,
 * chỉ trả 1 gợi ý có cấu trúc (`pendingBooking`) về cho app. App phải tự gọi
 * lại `CreateBookingUseCase` đã có sẵn (cùng transaction chống trùng slot,
 * cùng Security Rules) sau khi người dùng bấm xác nhận thật trong giao
 * diện — tức là việc đặt sân luôn đi qua đúng 1 con đường duy nhất, dù
 * người dùng gõ tay hay nói chuyện với trợ lý ảo.
 */

import type { ServiceAccount } from '../lib/google-auth';
import { getFirestoreAccessToken } from '../lib/google-auth';
import { getDocument, runQuery } from '../lib/firestore';
import type { GeminiContent, GeminiFunctionDeclaration, GeminiPart } from '../lib/gemini';
import { generateContent } from '../lib/gemini';

interface Env {
	GEMINI_API_KEY: string;
	GEMINI_MODEL?: string;
	FIREBASE_SERVICE_ACCOUNT_JSON: string;
}

interface ChatTurn {
	role: 'user' | 'assistant';
	text: string;
}

interface ChatBody {
	history: ChatTurn[];
	message: string;
}

function isValidBody(body: unknown): body is ChatBody {
	if (typeof body !== 'object' || body === null) return false;
	const b = body as Record<string, unknown>;
	if (typeof b.message !== 'string' || b.message.trim().length === 0) return false;
	if (!Array.isArray(b.history)) return false;
	return b.history.every(
		(t) =>
			typeof t === 'object' &&
			t !== null &&
			(t as ChatTurn).role !== undefined &&
			['user', 'assistant'].includes((t as ChatTurn).role) &&
			typeof (t as ChatTurn).text === 'string',
	);
}

const FUNCTION_DECLARATIONS: GeminiFunctionDeclaration[] = [
	{
		name: 'search_courts',
		description:
			'Tìm các sân bóng rổ đang mở, lọc theo khu vực/giá tối đa/tiện ích nếu người dùng có nêu. Luôn dùng hàm này trước khi gợi ý sân, không tự bịa.',
		parameters: {
			type: 'object',
			properties: {
				khu_vuc: { type: 'string', description: 'Từ khoá địa chỉ/khu vực, ví dụ "Cầu Giấy". Bỏ trống nếu người dùng không nêu khu vực.' },
				gia_toi_da: { type: 'integer', description: 'Giá tối đa 1 ca (VNĐ), bỏ trống nếu không giới hạn.' },
				tien_ich: { type: 'array', items: { type: 'string' }, description: 'Danh sách tiện ích mong muốn, ví dụ ["wifi", "đèn chiếu sáng"].' },
			},
		},
	},
	{
		name: 'get_court_detail',
		description: 'Lấy thông tin chi tiết 1 sân theo court_id (giá, địa chỉ, tiện ích, sân trong nhà/ngoài trời).',
		parameters: {
			type: 'object',
			properties: { court_id: { type: 'string' } },
			required: ['court_id'],
		},
	},
	{
		name: 'check_available_slots',
		description: 'Kiểm tra các khung giờ (ca 2 tiếng) còn trống thật của 1 sân vào 1 ngày cụ thể.',
		parameters: {
			type: 'object',
			properties: {
				court_id: { type: 'string' },
				ngay: { type: 'string', description: 'Định dạng yyyy-MM-dd.' },
			},
			required: ['court_id', 'ngay'],
		},
	},
	{
		name: 'propose_booking',
		description:
			'Đề xuất đặt 1 khung giờ cụ thể để NGƯỜI DÙNG tự xác nhận trong app. Chỉ gọi hàm này khi người dùng đã đồng ý rõ ràng 1 sân + 1 ngày + 1 khung giờ cụ thể. Hàm này KHÔNG tạo booking thật — không được nói với người dùng là "đã đặt xong" sau khi gọi hàm này.',
		parameters: {
			type: 'object',
			properties: {
				court_id: { type: 'string' },
				ngay: { type: 'string', description: 'Định dạng yyyy-MM-dd.' },
				khung_gio: { type: 'string', description: 'Ví dụ "06:00-08:00".' },
			},
			required: ['court_id', 'ngay', 'khung_gio'],
		},
	},
];

const WEEKDAY_KEYS = ['mon', 'tue', 'wed', 'thu', 'fri', 'sat', 'sun'];

function weekdayKeyOf(dateStr: string): string {
	const jsDay = new Date(`${dateStr}T00:00:00`).getDay(); // 0=Sun..6=Sat
	return jsDay === 0 ? 'sun' : WEEKDAY_KEYS[jsDay - 1];
}

/** Giống `_generateSlots` ở `booking_slots_cubit.dart` — ca 2 tiếng cố định,
 * từ giờ mở tới giờ đóng. */
function generateSlots(openTime: string, closeTime: string): string[] {
	const openHour = Number(openTime.split(':')[0]);
	const closeHour = Number(closeTime.split(':')[0]);
	const slots: string[] = [];
	for (let h = openHour; h + 2 <= closeHour; h += 2) {
		const pad = (n: number) => String(n).padStart(2, '0');
		slots.push(`${pad(h)}:00-${pad(h + 2)}:00`);
	}
	return slots;
}

export async function handleAssistantChat(request: Request, env: Env): Promise<Response> {
	let body: unknown;
	try {
		body = await request.json();
	} catch {
		return Response.json({ error: 'Body không phải JSON hợp lệ' }, { status: 400 });
	}
	if (!isValidBody(body)) {
		return Response.json({ error: 'Thiếu hoặc sai kiểu history/message' }, { status: 400 });
	}

	const serviceAccount = JSON.parse(env.FIREBASE_SERVICE_ACCOUNT_JSON) as ServiceAccount;
	const accessToken = await getFirestoreAccessToken(serviceAccount);
	const projectId = serviceAccount.project_id;
	const model = env.GEMINI_MODEL ?? 'gemini-3.5-flash-lite';

	async function executeFunction(name: string, args: Record<string, unknown>): Promise<Record<string, unknown>> {
		if (name === 'search_courts') {
			const docs = await runQuery(projectId, accessToken, 'courts', [{ field: 'isHidden', value: false }]);
			const khuVuc = (args.khu_vuc as string | undefined)?.toLowerCase().trim();
			const giaToiDa = args.gia_toi_da as number | undefined;
			const tienIch = (args.tien_ich as string[] | undefined)?.map((t) => t.toLowerCase());

			const matched = docs
				.map((d) => ({ id: d.id, ...d.fields }) as Record<string, unknown>)
				.filter((c) => !khuVuc || (c.address as string)?.toLowerCase().includes(khuVuc) || (c.name as string)?.toLowerCase().includes(khuVuc))
				.filter((c) => !giaToiDa || (c.pricePerSlot as number) <= giaToiDa)
				.filter((c) => {
					if (!tienIch || tienIch.length === 0) return true;
					const courtAmenities = ((c.amenities as string[] | undefined) ?? []).map((a) => a.toLowerCase());
					return tienIch.every((want) => courtAmenities.some((have) => have.includes(want)));
				})
				.slice(0, 8)
				.map((c) => ({
					court_id: c.id,
					ten_san: c.name,
					dia_chi: c.address,
					gia_mot_ca: c.pricePerSlot,
					tien_ich: c.amenities,
					ngoai_troi: c.isOutdoor,
				}));

			return { ket_qua: matched, so_luong: matched.length };
		}

		if (name === 'get_court_detail') {
			const doc = await getDocument(projectId, accessToken, `courts/${args.court_id}`);
			if (!doc) return { error: 'Không tìm thấy sân' };
			return {
				court_id: args.court_id,
				ten_san: doc.name,
				dia_chi: doc.address,
				gia_mot_ca: doc.pricePerSlot,
				tien_ich: doc.amenities,
				ngoai_troi: doc.isOutdoor,
			};
		}

		if (name === 'check_available_slots') {
			const courtId = args.court_id as string;
			const ngay = args.ngay as string;
			const court = await getDocument(projectId, accessToken, `courts/${courtId}`);
			if (!court) return { error: 'Không tìm thấy sân' };

			const schedule = (court.weeklySchedule as Record<string, Record<string, unknown>>)[weekdayKeyOf(ngay)];
			if (!schedule || !schedule.isOpen) return { khung_gio_trong: [], ghi_chu: 'Sân đóng cửa vào ngày này' };

			const allSlots = generateSlots(schedule.openTime as string, schedule.closeTime as string);
			const locks = await runQuery(projectId, accessToken, 'slotLocks', [
				{ field: 'courtId', value: courtId },
				{ field: 'date', value: ngay },
			]);

			const now = Date.now();
			const takenSlots = new Set(
				locks
					.filter((l) => {
						const status = l.fields.status as string;
						const expiresAt = l.fields.expiresAt as string | undefined;
						const holdExpired = status === 'pendingPayment' && expiresAt !== undefined && new Date(expiresAt).getTime() < now;
						return !holdExpired;
					})
					.map((l) => l.fields.timeSlot as string),
			);

			return { khung_gio_trong: allSlots.filter((s) => !takenSlots.has(s)) };
		}

		return { error: `Không hỗ trợ function ${name}` };
	}

	const today = new Date().toISOString().slice(0, 10);
	const systemInstruction = `Bạn là trợ lý ảo của app HoopSpot, giúp người chơi tìm và đặt sân bóng rổ ở Việt Nam. Hôm nay là ${today}. Luôn trả lời bằng tiếng Việt, ngắn gọn, thân thiện. Luôn gọi function để tra dữ liệu thật (sân, giá, khung giờ) — không tự bịa số liệu. court_id là 1 mã kỹ thuật ngẫu nhiên (vd "DFJaswRL9mE4Q8wSg1Hq") do search_courts/get_court_detail trả về — TUYỆT ĐỐI không tự đoán hay tự bịa court_id dựa trên tên sân. Nếu cuộc hội thoại đã nhắc tới 1 sân trước đó nhưng bạn không chắc chắn court_id chính xác (vd vì không thấy lại nó trong lịch sử gần đây), hãy gọi lại search_courts theo tên sân đó để lấy đúng court_id trước khi gọi check_available_slots hoặc propose_booking. Khi người dùng đã chốt rõ 1 sân + 1 ngày + 1 khung giờ, gọi propose_booking để đưa ra đề xuất xác nhận — không tự coi là đã đặt xong, vì chỉ có người dùng tự bấm xác nhận trong app mới tạo booking thật.`;

	const contents: GeminiContent[] = [
		...body.history.map((t) => ({ role: (t.role === 'user' ? 'user' : 'model') as 'user' | 'model', parts: [{ text: t.text }] })),
		{ role: 'user', parts: [{ text: body.message }] },
	];

	let replyText = '';
	const MAX_TURNS = 5;
	for (let turn = 0; turn < MAX_TURNS; turn++) {
		const parts = await generateContent(env.GEMINI_API_KEY, model, systemInstruction, contents, FUNCTION_DECLARATIONS);

		const textParts = parts.filter((p) => p.text).map((p) => p.text!);
		if (textParts.length > 0) replyText = textParts.join(' ');

		const functionCalls = parts.filter((p) => p.functionCall);
		if (functionCalls.length === 0) {
			// Model trả lời bằng text thuần, không gọi thêm function — xong.
			return Response.json({ reply: replyText || 'Mình chưa rõ ý bạn, bạn mô tả lại giúp mình nhé.' });
		}

		const proposeCall = functionCalls.find((p) => p.functionCall!.name === 'propose_booking');
		if (proposeCall) {
			const args = proposeCall.functionCall!.args;
			const court = await getDocument(projectId, accessToken, `courts/${args.court_id}`);
			if (!court) {
				return Response.json({ reply: 'Mình không tìm thấy sân này nữa, bạn thử tìm lại giúp mình nhé.' });
			}
			return Response.json({
				reply: replyText || 'Mình đã tìm được khung giờ phù hợp, bạn xác nhận đặt sân bên dưới nhé.',
				pendingBooking: {
					courtId: args.court_id,
					courtName: court.name,
					ownerId: court.ownerId,
					pricePerSlot: court.pricePerSlot,
					date: args.ngay,
					timeSlot: args.khung_gio,
				},
			});
		}

		// Gửi lại đúng các function call model vừa yêu cầu + kết quả thật, rồi
		// để model tự quyết bước tiếp theo (có thể gọi thêm function khác).
		contents.push({ role: 'model', parts: parts as GeminiPart[] });
		const responseParts: GeminiPart[] = [];
		for (const call of functionCalls) {
			const { name, args } = call.functionCall!;
			const result = await executeFunction(name, args);
			responseParts.push({ functionResponse: { name, response: result } });
		}
		contents.push({ role: 'user', parts: responseParts });
	}

	return Response.json({ reply: replyText || 'Mình cần thêm thông tin để trả lời chính xác, bạn hỏi lại cụ thể hơn nhé.' });
}
