import { describe, expect, it } from 'vitest';
import { distanceKm, generateSlots, hourVn, todayVn, weekdayKeyOf } from '../src/assistant/context';
import { displayStatus } from '../src/assistant/userTools';

describe('assistant helpers', () => {
	it('sinh ca 2 tiếng giống app', () => {
		expect(generateSlots('06:00', '22:00')).toHaveLength(8);
		expect(generateSlots('07:00', '10:00')).toEqual(['07:00-09:00']);
	});

	it('ngày/giờ theo múi giờ Việt Nam', () => {
		const ms = Date.UTC(2026, 11, 16, 18, 30); // 01:30 ngày 17/12 giờ VN
		expect(todayVn(ms)).toBe('2026-12-17');
		expect(hourVn(ms)).toBe(1);
		expect(weekdayKeyOf('2026-12-17')).toBe('thu');
	});

	it('khoảng cách Haversine ~ đúng', () => {
		// Hồ Gươm -> Lăng Bác khoảng 2.3 km
		const km = distanceKm({ lat: 21.0287, lng: 105.8524 }, { lat: 21.0368, lng: 105.8347 });
		expect(km).toBeGreaterThan(1.8);
		expect(km).toBeLessThan(2.6);
	});

	it('trạng thái hiển thị lượt đặt giống app', () => {
		const now = Date.UTC(2026, 11, 17, 5); // 12:00 VN
		expect(displayStatus({ status: 'confirmed', date: '2026-12-17', timeSlot: '18:00-20:00' }, now)).toBe('sắp tới');
		expect(displayStatus({ status: 'confirmed', date: '2026-12-17', timeSlot: '06:00-08:00' }, now)).toBe('đã chơi');
		expect(displayStatus({ status: 'pendingPayment', expiresAt: '2026-12-17T04:00:00Z' }, now)).toBe('hết hạn giữ chỗ');
		expect(displayStatus({ status: 'cancelled', refundStatus: 'refunded' }, now)).toBe('đã hủy, đã hoàn tiền');
		expect(displayStatus({ status: 'confirmed', refundStatus: 'refund_failed' }, now)).toBe('đang xử lý hoàn tiền');
	});
});
