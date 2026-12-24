import { afterEach, describe, expect, it, vi } from 'vitest';
import { callVnpayRefund } from '../src/vnpayRefund';

const input = {
	tmnCode: 'TESTCODE',
	hashSecret: 'secret',
	txnRef: 'TXN1',
	amount: 300000,
	originalPaymentAmount: 300000,
	transactionNo: '123',
	transactionDate: '20261224100000',
	orderInfo: 'test',
	ipAddr: '127.0.0.1',
};

describe('callVnpayRefund khi VNPay không phản hồi', () => {
	afterEach(() => vi.restoreAllMocks());

	it('quá thời gian chờ thì trả về thất bại thay vì treo', async () => {
		vi.spyOn(globalThis, 'fetch').mockRejectedValue(new DOMException('timed out', 'TimeoutError'));
		const result = await callVnpayRefund(input);
		expect(result).toEqual({ success: false, responseCode: 'timeout', message: 'VNPay không phản hồi' });
	});

	it('lỗi kết nối thì trả về thất bại', async () => {
		vi.spyOn(globalThis, 'fetch').mockRejectedValue(new TypeError('fetch failed'));
		const result = await callVnpayRefund(input);
		expect(result.success).toBe(false);
		expect(result.responseCode).toBe('network_error');
	});

	it('gửi kèm tín hiệu hủy theo thời gian chờ', async () => {
		const spy = vi
			.spyOn(globalThis, 'fetch')
			.mockResolvedValue(Response.json({ vnp_ResponseCode: '00', vnp_Message: 'Refund success' }));
		const result = await callVnpayRefund(input);
		expect(result.success).toBe(true);
		expect(spy.mock.calls[0][1]?.signal).toBeInstanceOf(AbortSignal);
	});
});
