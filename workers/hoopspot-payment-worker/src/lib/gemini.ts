/**
 * Client REST tối giản cho Google Gemini API (Function Calling) — dùng cho
 * Trợ lý ảo (đề cương ĐATN: "trợ lý ảo giúp người chơi tìm sân bằng ngôn
 * ngữ tự nhiên"). Worker (không phải app) gọi Gemini trực tiếp để API key
 * không bao giờ nằm trong app/APK, giống hệt lý do VNPay key chỉ nằm ở đây.
 */

const GEMINI_BASE = 'https://generativelanguage.googleapis.com/v1beta';

export interface GeminiFunctionDeclaration {
	name: string;
	description: string;
	parameters: {
		type: 'object';
		properties: Record<string, unknown>;
		required?: string[];
	};
}

export interface GeminiPart {
	text?: string;
	functionCall?: { name: string; args: Record<string, unknown> };
	functionResponse?: { name: string; response: Record<string, unknown> };
}

export interface GeminiContent {
	// Gemini API hiện tại KHÔNG chấp nhận role "function" nữa (dù tài liệu cũ
	// hay ví dụ cũ hay ghi vậy) — kết quả function phải gửi lại với
	// role: "user", API tự phân biệt qua việc part là functionResponse hay
	// text thường.
	role: 'user' | 'model';
	parts: GeminiPart[];
}

/** 1 lượt gọi `generateContent`. Không tự lặp function-calling ở đây — vòng
 * lặp (gọi hàm thật, gửi lại kết quả) nằm ở `assistant-chat.ts` vì chỉ nơi
 * đó mới có quyền truy cập Firestore để thực thi các function. */
export async function generateContent(
	apiKey: string,
	model: string,
	systemInstruction: string,
	contents: GeminiContent[],
	functionDeclarations: GeminiFunctionDeclaration[],
): Promise<GeminiPart[]> {
	const res = await fetch(`${GEMINI_BASE}/models/${model}:generateContent`, {
		method: 'POST',
		headers: { 'Content-Type': 'application/json', 'x-goog-api-key': apiKey },
		body: JSON.stringify({
			systemInstruction: { parts: [{ text: systemInstruction }] },
			contents,
			tools: [{ functionDeclarations }],
		}),
	});

	if (!res.ok) {
		throw new Error(`Gemini API thất bại: ${res.status} ${await res.text()}`);
	}

	const data = (await res.json()) as {
		candidates?: { content?: { parts?: GeminiPart[] } }[];
	};
	return data.candidates?.[0]?.content?.parts ?? [];
}
