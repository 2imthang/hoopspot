/**
 * POST /assistant-chat — Trợ lý ảo (Google Gemini API + Function Calling).
 *
 * Vì sao nằm trong Worker, không gọi Gemini trực tiếp từ app: API key của
 * Gemini là 1 "khoá cần bảo mật" giống key VNPay — nếu gọi thẳng từ Flutter,
 * key sẽ nằm trong APK. Worker đứng giữa giữ key, app chỉ gửi câu hỏi.
 *
 * Model chỉ được TRA CỨU dữ liệu thật qua các function ở
 * `assistant/declarations.ts` (đọc Firestore), không tự bịa sân/giá/khung giờ.
 *
 * Model KHÔNG được tự tạo lượt đặt sân. Khi người dùng đồng ý, model gọi
 * `propose_booking`; Worker kiểm tra lại ca còn trống rồi chỉ trả về 1 đề xuất
 * (`pendingBooking`). App hiện thẻ xác nhận, người dùng bấm "Xác nhận" thì app
 * mới gọi `CreateBookingUseCase` (cùng Firestore Transaction chống trùng ca,
 * cùng Security Rules) — đặt sân luôn đi qua đúng 1 con đường duy nhất.
 *
 * Xác thực: bắt buộc Firebase ID Token. Chống spam: Rate Limiting theo uid.
 * Ngữ cảnh: app gửi lại lịch sử, Worker chỉ giữ 12 lượt gần nhất (xem dưới).
 */

import type { ServiceAccount } from '../lib/google-auth';
import { getFirestoreAccessToken } from '../lib/google-auth';
import { requireUser } from '../lib/firebase-auth';
import type { GeminiContent, GeminiPart } from '../lib/gemini';
import { generateContent } from '../lib/gemini';
import { CANCELLATION_POLICY, FUNCTION_DECLARATIONS } from '../assistant/declarations';
import type { LatLng, ToolContext } from '../assistant/context';
import { todayVn } from '../assistant/context';
import * as courtTools from '../assistant/courtTools';
import * as userTools from '../assistant/userTools';

interface Env {
	GEMINI_API_KEY: string;
	GEMINI_MODEL?: string;
	FIREBASE_SERVICE_ACCOUNT_JSON: string;
	ASSISTANT_RATE_LIMITER?: RateLimit;
}

/**
 * Quản lý ngữ cảnh: Worker không lưu phiên, app gửi lại lịch sử mỗi lần hỏi.
 * Chỉ giữ 12 lượt gần nhất và cắt mỗi lượt còn 1000 ký tự — đủ để model hiểu
 * "sân đó", "ca lúc nãy"… mà vẫn giới hạn số token gửi sang Gemini.
 */
const MAX_HISTORY_TURNS = 12;
const MAX_TURN_CHARS = 1000;
const MAX_MESSAGE_CHARS = 500;
const MAX_FUNCTION_ROUNDS = 5;
const MAX_SLOTS_PER_PROPOSAL = 6;

interface ChatTurn {
	role: 'user' | 'assistant';
	text: string;
}

interface ChatBody {
	history: ChatTurn[];
	message: string;
	location?: LatLng;
}

function isValidBody(body: unknown): body is ChatBody {
	if (typeof body !== 'object' || body === null) return false;
	const b = body as Record<string, unknown>;
	if (typeof b.message !== 'string' || b.message.trim().length === 0) return false;
	if (!Array.isArray(b.history)) return false;
	if (b.location !== undefined && b.location !== null) {
		const l = b.location as Record<string, unknown>;
		if (typeof l.lat !== 'number' || typeof l.lng !== 'number') return false;
	}
	return b.history.every(
		(t) =>
			typeof t === 'object' &&
			t !== null &&
			['user', 'assistant'].includes((t as ChatTurn).role) &&
			typeof (t as ChatTurn).text === 'string',
	);
}

function systemInstruction(nowMs: number, hasLocation: boolean): string {
	return [
		'Bạn là trợ lý ảo của app HoopSpot, giúp người chơi tìm, so sánh và đặt sân bóng rổ ở Việt Nam.',
		`Hôm nay là ${todayVn(nowMs)} (giờ Việt Nam). "Mai" = ngày hôm sau, "cuối tuần" = thứ 7/chủ nhật gần nhất.`,
		'Luôn trả lời tiếng Việt, ngắn gọn, thân thiện. Luôn gọi function để lấy dữ liệu thật — tuyệt đối không tự bịa tên sân, giá, khung giờ, đánh giá, trạng thái đơn.',
		'Tiện ích, giờ mở cửa, giá của sân chỉ được lấy từ dữ liệu function trả về; nếu dữ liệu không có thông tin người dùng hỏi thì nói rõ là hệ thống chưa có thông tin đó, không suy đoán theo hiểu biết chung.',
		'court_id / booking_id là mã kỹ thuật do function trả về; không tự đoán. Nếu không chắc mã của sân đã nhắc trước đó, gọi lại search_courts theo tên sân.',
		hasLocation ? 'App có gửi vị trí GPS: câu hỏi "gần tôi" dùng search_courts_by_location.' : 'App KHÔNG có vị trí GPS: nếu người dùng hỏi "gần tôi", hãy hỏi khu vực cụ thể.',
		'Đặt sân nhiều bước: hỏi rõ sân, ngày, (các) ca → gọi check_available_slots → khi người dùng đồng ý rõ ràng thì gọi propose_booking. Sau đó nói "bạn bấm Xác nhận bên dưới để giữ chỗ", KHÔNG nói đã đặt xong.',
		'Nếu người dùng hỏi ngoài phạm vi (không liên quan sân bóng rổ / đặt sân), lịch sự từ chối và gợi ý điều bạn làm được.',
	].join(' ');
}

type Tool = (ctx: ToolContext, args: Record<string, unknown>) => Promise<Record<string, unknown>>;

const TOOLS: Record<string, Tool> = {
	search_courts: courtTools.searchCourts,
	search_courts_by_location: courtTools.searchCourtsByLocation,
	get_court_detail: courtTools.getCourtDetail,
	compare_courts: courtTools.compareCourts,
	get_court_reviews: courtTools.getCourtReviews,
	check_available_slots: courtTools.checkAvailableSlots,
	get_booking_history: userTools.getBookingHistory,
	get_booking_detail: userTools.getBookingDetail,
	get_payment_status: userTools.getPaymentStatus,
	get_user_favorites: (ctx) => userTools.getUserFavorites(ctx),
	get_cancellation_policy: async () => CANCELLATION_POLICY,
};

/** Kiểm tra đề xuất trước khi gửi cho app: sân tồn tại, ca hợp lệ và còn trống. */
async function validateProposal(ctx: ToolContext, args: Record<string, unknown>) {
	const doc = await courtTools.courtDoc(ctx, args.court_id);
	if (!doc) return { error: 'Không tìm thấy sân, hãy tìm lại bằng search_courts.' };
	const raw = Array.isArray(args.khung_gio) ? args.khung_gio : [args.khung_gio];
	const wanted = [...new Set(raw.map(String))].slice(0, MAX_SLOTS_PER_PROPOSAL);
	const date = String(args.ngay ?? '');
	const { slots, note } = await courtTools.availableSlots(ctx, doc, date);
	const unavailable = wanted.filter((s) => !slots.includes(s));
	if (wanted.length === 0 || unavailable.length > 0) {
		return { error: `Không đề xuất được: ca ${unavailable.join(', ') || '(trống)'} không còn đặt được. ${note ?? ''}`.trim(), khung_gio_trong: slots };
	}
	return {
		pendingBooking: {
			courtId: doc.id,
			courtName: doc.fields.name,
			pricePerSlot: doc.fields.pricePerSlot,
			date,
			timeSlots: wanted.sort(),
			// Giữ field cũ để app phiên bản trước vẫn đọc được ca đầu tiên.
			timeSlot: wanted.sort()[0],
		},
	};
}

export async function handleAssistantChat(request: Request, env: Env): Promise<Response> {
	const serviceAccount = JSON.parse(env.FIREBASE_SERVICE_ACCOUNT_JSON) as ServiceAccount;
	const projectId = serviceAccount.project_id;
	const userId = await requireUser(request, projectId);
	if (userId instanceof Response) return userId;

	if (env.ASSISTANT_RATE_LIMITER) {
		const { success } = await env.ASSISTANT_RATE_LIMITER.limit({ key: userId });
		if (!success) {
			return Response.json({ error: 'Bạn hỏi hơi nhanh, đợi khoảng 1 phút rồi hỏi tiếp nhé', code: 'rate_limited' }, { status: 429 });
		}
	}

	let body: unknown;
	try {
		body = await request.json();
	} catch {
		return Response.json({ error: 'Body không phải JSON hợp lệ', code: 'invalid_body' }, { status: 400 });
	}
	if (!isValidBody(body)) {
		return Response.json({ error: 'Thiếu hoặc sai kiểu history/message/location', code: 'invalid_body' }, { status: 400 });
	}
	if (body.message.length > MAX_MESSAGE_CHARS) {
		return Response.json({ error: `Câu hỏi quá dài (tối đa ${MAX_MESSAGE_CHARS} ký tự)`, code: 'message_too_long' }, { status: 400 });
	}

	const ctx: ToolContext = {
		projectId,
		accessToken: await getFirestoreAccessToken(serviceAccount),
		userId,
		location: body.location ?? null,
		nowMs: Date.now(),
		cards: [],
	};
	const model = env.GEMINI_MODEL ?? 'gemini-3.5-flash-lite';
	const instruction = systemInstruction(ctx.nowMs, ctx.location !== null);
	const contents: GeminiContent[] = [
		...body.history.slice(-MAX_HISTORY_TURNS).map((t) => ({
			role: (t.role === 'user' ? 'user' : 'model') as 'user' | 'model',
			parts: [{ text: t.text.slice(0, MAX_TURN_CHARS) }],
		})),
		{ role: 'user', parts: [{ text: body.message }] },
	];

	const functionsCalled: string[] = [];
	const reply = (text: string, extra: Record<string, unknown> = {}) =>
		Response.json({ reply: text, courts: ctx.cards, functionsCalled, ...extra });

	let replyText = '';
	try {
		for (let round = 0; round < MAX_FUNCTION_ROUNDS; round++) {
			const parts = await generateContent(env.GEMINI_API_KEY, model, instruction, contents, FUNCTION_DECLARATIONS);
			const texts = parts.filter((p) => p.text).map((p) => p.text!);
			if (texts.length > 0) replyText = texts.join(' ');
			const calls = parts.filter((p) => p.functionCall);
			if (calls.length === 0) return reply(replyText || 'Mình chưa rõ ý bạn, bạn mô tả lại giúp mình nhé.');

			contents.push({ role: 'model', parts: parts as GeminiPart[] });
			const responses: GeminiPart[] = [];
			for (const call of calls) {
				const { name, args } = call.functionCall!;
				functionsCalled.push(name);
				if (name === 'propose_booking') {
					const checked = await validateProposal(ctx, args);
					if ('pendingBooking' in checked) {
						return reply(replyText || 'Mình đã chuẩn bị đề xuất, bạn bấm Xác nhận bên dưới để giữ chỗ nhé.', checked);
					}
					responses.push({ functionResponse: { name, response: checked } });
					continue;
				}
				const tool = TOOLS[name];
				const result = tool ? await tool(ctx, args ?? {}) : { error: `Không hỗ trợ function ${name}` };
				responses.push({ functionResponse: { name, response: result } });
			}
			contents.push({ role: 'user', parts: responses });
		}
	} catch (e) {
		console.error('assistant-chat', e);
		return Response.json(
			{ error: 'Trợ lý ảo đang bận hoặc mất kết nối tới dịch vụ AI, bạn thử lại sau ít phút nhé', code: 'upstream_error', functionsCalled },
			{ status: 502 },
		);
	}
	return reply(replyText || 'Mình cần thêm thông tin để trả lời chính xác, bạn hỏi lại cụ thể hơn nhé.');
}
