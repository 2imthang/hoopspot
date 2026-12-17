/**
 * Danh sách function Trợ lý ảo được phép gọi (Gemini Function Calling).
 *
 * Nhóm tra cứu (chỉ ĐỌC Firestore): tìm sân, xem chi tiết, so sánh, đánh giá,
 * khung giờ trống, lịch sử/chi tiết lượt đặt của chính người hỏi, trạng thái
 * thanh toán, sân yêu thích, chính sách hủy.
 *
 * Nhóm hành động: chỉ có `propose_booking` — và nó cũng KHÔNG ghi gì cả, chỉ
 * trả về 1 đề xuất để người dùng tự bấm xác nhận trong app.
 */

import type { GeminiFunctionDeclaration } from '../lib/gemini';

const courtIdParam = { type: 'string', description: 'Mã sân lấy từ kết quả search_courts / search_courts_by_location.' };
const dateParam = { type: 'string', description: 'Định dạng yyyy-MM-dd.' };

export const FUNCTION_DECLARATIONS: GeminiFunctionDeclaration[] = [
	{
		name: 'search_courts',
		description:
			'Tìm sân đang mở theo khu vực / tên, khoảng giá, tiện ích, loại sân (trong nhà / ngoài trời) và cách sắp xếp. Luôn dùng hàm này (hoặc search_courts_by_location) trước khi gợi ý sân, không tự bịa.',
		parameters: {
			type: 'object',
			properties: {
				khu_vuc: { type: 'string', description: 'Từ khoá địa chỉ / khu vực / tên sân, ví dụ "Cầu Giấy". Bỏ trống nếu không nêu.' },
				gia_toi_thieu: { type: 'integer', description: 'Giá tối thiểu 1 ca (VNĐ).' },
				gia_toi_da: { type: 'integer', description: 'Giá tối đa 1 ca (VNĐ).' },
				tien_ich: { type: 'array', items: { type: 'string' }, description: 'Tiện ích mong muốn, ví dụ ["wifi", "bãi đỗ xe"].' },
				loai_san: { type: 'string', enum: ['trong_nha', 'ngoai_troi'], description: 'Bỏ trống nếu không quan tâm.' },
				sap_xep: { type: 'string', enum: ['gia_tang', 'gia_giam', 'danh_gia'], description: 'Thứ tự kết quả.' },
			},
		},
	},
	{
		name: 'search_courts_by_location',
		description:
			'Tìm sân GẦN VỊ TRÍ HIỆN TẠI của người dùng (GPS do app gửi kèm), sắp xếp từ gần tới xa. Dùng khi người dùng hỏi "sân gần tôi", "gần đây".',
		parameters: {
			type: 'object',
			properties: {
				ban_kinh_km: { type: 'number', description: 'Bán kính tìm (km), mặc định 10.' },
				gia_toi_da: { type: 'integer', description: 'Giá tối đa 1 ca (VNĐ).' },
			},
		},
	},
	{
		name: 'get_court_detail',
		description: 'Thông tin đầy đủ 1 sân: giá, địa chỉ, tiện ích, giờ mở cửa từng ngày, loại sân, điểm đánh giá, chủ sân, số điện thoại.',
		parameters: { type: 'object', properties: { court_id: courtIdParam }, required: ['court_id'] },
	},
	{
		name: 'compare_courts',
		description: 'So sánh 2-4 sân theo giá, đánh giá, tiện ích, loại sân, khoảng cách để tư vấn nên chọn sân nào.',
		parameters: {
			type: 'object',
			properties: { court_ids: { type: 'array', items: { type: 'string' }, description: 'Danh sách 2-4 mã sân.' } },
			required: ['court_ids'],
		},
	},
	{
		name: 'get_court_reviews',
		description: 'Điểm trung bình và các đánh giá gần nhất của 1 sân.',
		parameters: { type: 'object', properties: { court_id: courtIdParam }, required: ['court_id'] },
	},
	{
		name: 'check_available_slots',
		description: 'Các khung giờ (ca 2 tiếng) còn trống thật của 1 sân vào 1 ngày.',
		parameters: { type: 'object', properties: { court_id: courtIdParam, ngay: dateParam }, required: ['court_id', 'ngay'] },
	},
	{
		name: 'get_booking_history',
		description: 'Các lượt đặt sân gần nhất của CHÍNH người đang hỏi (tối đa 10), có thể lọc theo trạng thái.',
		parameters: {
			type: 'object',
			properties: {
				trang_thai: { type: 'string', enum: ['sap_toi', 'da_choi', 'da_huy', 'cho_thanh_toan'], description: 'Bỏ trống để lấy tất cả.' },
			},
		},
	},
	{
		name: 'get_booking_detail',
		description: 'Chi tiết 1 lượt đặt sân của người đang hỏi (sân, ngày, ca, trạng thái, thanh toán, hoàn tiền).',
		parameters: { type: 'object', properties: { booking_id: { type: 'string' } }, required: ['booking_id'] },
	},
	{
		name: 'get_payment_status',
		description: 'Trạng thái thanh toán / hoàn tiền của 1 lượt đặt sân của người đang hỏi.',
		parameters: { type: 'object', properties: { booking_id: { type: 'string' } }, required: ['booking_id'] },
	},
	{
		name: 'get_cancellation_policy',
		description: 'Chính sách giữ chỗ, hủy sân và hoàn tiền của HoopSpot.',
		parameters: { type: 'object', properties: {} },
	},
	{
		name: 'get_user_favorites',
		description: 'Danh sách sân người đang hỏi đã lưu yêu thích.',
		parameters: { type: 'object', properties: {} },
	},
	{
		name: 'propose_booking',
		description:
			'Đề xuất đặt 1 hoặc nhiều ca của CÙNG 1 sân trong CÙNG 1 ngày để NGƯỜI DÙNG tự xác nhận trong app. Chỉ gọi khi người dùng đã đồng ý rõ sân + ngày + ca. Hàm này KHÔNG tạo lượt đặt thật — không được nói "đã đặt xong".',
		parameters: {
			type: 'object',
			properties: {
				court_id: courtIdParam,
				ngay: dateParam,
				khung_gio: { type: 'array', items: { type: 'string' }, description: 'Danh sách ca, ví dụ ["18:00-20:00", "20:00-22:00"].' },
			},
			required: ['court_id', 'ngay', 'khung_gio'],
		},
	},
];

export const CANCELLATION_POLICY = {
	giu_cho: 'Sau khi chọn ca, hệ thống giữ chỗ 10 phút; quá 10 phút chưa thanh toán thì ca tự nhả.',
	huy_som: 'Hủy trước giờ chơi từ 6 tiếng trở lên: hoàn 100% qua VNPay.',
	huy_muon: 'Hủy trong vòng 6 tiếng trước giờ chơi: không hoàn tiền.',
	mua: 'Sân ngoài trời bị chủ sân báo hủy do mưa: hoàn 100% bất kể thời điểm.',
	thanh_toan: 'Thanh toán qua VNPay (môi trường thử nghiệm Sandbox trong đồ án).',
};
