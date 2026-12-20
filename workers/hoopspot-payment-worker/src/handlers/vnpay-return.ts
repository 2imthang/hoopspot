import { verifyVnpaySignature } from '../vnpay';
import { applyVnpayResult } from './vnpay-ipn';

interface Env {
	VNP_HASH_SECRET: string;
	FIREBASE_SERVICE_ACCOUNT_JSON: string;
}

/**
 * Link mở lại app từ trình duyệt (Chrome hiểu cú pháp `intent://`). App khai
 * báo scheme `hoopspot://payment` trong AndroidManifest.xml.
 */
export const APP_RETURN_LINK = 'intent://payment#Intent;scheme=hoopspot;package=com.example.hoop_spot;end';

/** Lý do thất bại hay gặp, theo bảng mã vnp_ResponseCode của VNPay. */
const FAILURE_REASONS: Record<string, string> = {
	'24': 'Bạn đã hủy giao dịch.',
	'11': 'Đã hết thời gian chờ thanh toán.',
	'51': 'Tài khoản không đủ số dư.',
	'65': 'Tài khoản đã vượt hạn mức giao dịch trong ngày.',
	'75': 'Ngân hàng thanh toán đang bảo trì.',
	'79': 'Nhập sai mật khẩu thanh toán quá số lần quy định.',
};

function page(title: string, message: string, ok: boolean | null): Response {
	const color = ok === true ? '#2e7d32' : ok === false ? '#c62828' : '#5d4037';
	const html = `<!doctype html><html lang="vi"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>${title}</title></head>
<body style="font-family:sans-serif;text-align:center;padding:48px 24px;color:#3e2723">
<h2 style="color:${color}">${title}</h2><p style="line-height:1.5">${message}</p>
<a href="${APP_RETURN_LINK}" style="display:inline-block;margin-top:16px;padding:14px 28px;border-radius:28px;background:#8d4b32;color:#fff;text-decoration:none;font-weight:bold">Mở lại app HoopSpot</a>
</body></html>`;
	return new Response(html, { headers: { 'Content-Type': 'text/html; charset=utf-8' } });
}

/**
 * Trang VNPay chuyển người dùng về sau khi thanh toán (vnp_ReturnUrl).
 *
 * Kết quả THÀNH CÔNG vẫn chỉ được xác nhận qua IPN (server–server), trang này
 * chỉ báo cho người dùng biết. Riêng kết quả THẤT BẠI có chữ ký hợp lệ thì
 * ghi luôn (hủy lượt đặt, nhả ca) — sandbox không phải lúc nào cũng gọi IPN khi
 * người dùng bấm Hủy, và chiều "hủy" không thể bị lợi dụng để chiếm ca.
 */
export async function handleVnpayReturn(url: URL, env: Env): Promise<Response> {
	const params = Object.fromEntries(url.searchParams.entries());
	const responseCode = params['vnp_ResponseCode'];
	if (!responseCode || !(await verifyVnpaySignature(params, env.VNP_HASH_SECRET))) {
		return page(
			'Không xác định được kết quả',
			'Thông tin trả về từ VNPay không hợp lệ. Hãy quay lại app và xem trạng thái lượt đặt sân trong mục Lịch sử.',
			null,
		);
	}

	const isSuccess = responseCode === '00' && (params['vnp_TransactionStatus'] ?? '00') === '00';
	if (isSuccess) {
		return page(
			'Thanh toán thành công',
			'VNPay đã ghi nhận giao dịch. Quay lại app, lượt đặt sân sẽ được xác nhận trong giây lát.',
			true,
		);
	}

	try {
		await applyVnpayResult(params, env);
	} catch {
		// Không ghi được cũng không sao: lượt đặt tự hết hạn sau 10 phút giữ chỗ.
	}
	const reason = FAILURE_REASONS[responseCode] ?? `Giao dịch không thành công (mã ${responseCode}).`;
	return page('Thanh toán không thành công', `${reason} Bạn chưa bị trừ tiền, ca đã được nhả để có thể đặt lại.`, false);
}
