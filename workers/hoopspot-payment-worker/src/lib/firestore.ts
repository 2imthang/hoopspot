/**
 * Client REST tối giản cho Firestore — chỉ đủ dùng cho worker này (get 1 doc,
 * commit nhiều write cùng lúc). Không phải SDK đầy đủ, cố tình giữ nhỏ.
 *
 * Firestore REST API bọc mỗi giá trị field trong 1 "Value" object mô tả kiểu
 * dữ liệu (vd `{stringValue: "abc"}`, `{integerValue: "123"}`) thay vì JSON
 * thường — encode/decodeFields ở dưới lo phần chuyển đổi qua lại đó.
 */

const FIRESTORE_BASE = 'https://firestore.googleapis.com/v1';

type FirestoreValue =
	| { stringValue: string }
	| { integerValue: string }
	| { booleanValue: boolean }
	| { timestampValue: string }
	| { arrayValue: { values: FirestoreValue[] } }
	| { nullValue: null };

export interface FirestoreDoc {
	id: string;
	fields: Record<string, unknown>;
}

export function docName(projectId: string, path: string): string {
	return `projects/${projectId}/databases/(default)/documents/${path}`;
}

function encodeValue(value: unknown): FirestoreValue {
	if (value === null || value === undefined) return { nullValue: null };
	if (typeof value === 'string') return { stringValue: value };
	if (typeof value === 'number') return { integerValue: String(Math.trunc(value)) };
	if (typeof value === 'boolean') return { booleanValue: value };
	if (value instanceof Date) return { timestampValue: value.toISOString() };
	if (Array.isArray(value)) return { arrayValue: { values: value.map(encodeValue) } };
	throw new Error(`Không hỗ trợ encode kiểu dữ liệu: ${typeof value}`);
}

export function encodeFields(obj: Record<string, unknown>): Record<string, FirestoreValue> {
	const fields: Record<string, FirestoreValue> = {};
	for (const [key, value] of Object.entries(obj)) {
		fields[key] = encodeValue(value);
	}
	return fields;
}

function decodeValue(value: Record<string, unknown>): unknown {
	if ('stringValue' in value) return value.stringValue;
	if ('integerValue' in value) return Number(value.integerValue);
	if ('doubleValue' in value) return value.doubleValue;
	if ('booleanValue' in value) return value.booleanValue;
	if ('timestampValue' in value) return value.timestampValue;
	if ('arrayValue' in value) {
		const arr = value.arrayValue as { values?: Record<string, unknown>[] };
		return (arr.values ?? []).map(decodeValue);
	}
	// `courts/{courtId}.weeklySchedule` là 1 map lồng nhau (mon/tue/.../sun ->
	// {isOpen, openTime, closeTime}) — cần đệ quy để Trợ lý ảo
	// (assistant-chat.ts) đọc được giờ mở/đóng cửa thật của sân.
	if ('mapValue' in value) {
		const map = value.mapValue as { fields?: Record<string, Record<string, unknown>> };
		return decodeFields(map.fields);
	}
	// `courts/{courtId}.location` lưu bằng GeoPoint — đọc ra lat/lng thường để
	// dùng tiếp, không cần giữ nguyên kiểu geoPoint trong worker.
	if ('geoPointValue' in value) {
		const point = value.geoPointValue as { latitude?: number; longitude?: number };
		return { latitude: point.latitude ?? 0, longitude: point.longitude ?? 0 };
	}
	if ('nullValue' in value) return null;
	return undefined;
}

function decodeFields(fields: Record<string, Record<string, unknown>> | undefined): Record<string, unknown> {
	if (!fields) return {};
	const result: Record<string, unknown> = {};
	for (const [key, value] of Object.entries(fields)) {
		result[key] = decodeValue(value);
	}
	return result;
}

export async function getDocument(projectId: string, accessToken: string, path: string): Promise<Record<string, unknown> | null> {
	const res = await fetch(`${FIRESTORE_BASE}/${docName(projectId, path)}`, {
		headers: { Authorization: `Bearer ${accessToken}` },
	});
	if (res.status === 404) return null;
	if (!res.ok) throw new Error(`Firestore get thất bại: ${res.status} ${await res.text()}`);

	const doc = (await res.json()) as { fields?: Record<string, Record<string, unknown>> };
	return decodeFields(doc.fields);
}

interface FirestoreWrite {
	update: { name: string; fields: Record<string, FirestoreValue> };
	updateMask?: { fieldPaths: string[] };
}

export function buildWrite(projectId: string, path: string, data: Record<string, unknown>, onlyFields?: string[]): FirestoreWrite {
	const write: FirestoreWrite = {
		update: { name: docName(projectId, path), fields: encodeFields(data) },
	};
	if (onlyFields) write.updateMask = { fieldPaths: onlyFields };
	return write;
}

export async function commitWrites(projectId: string, accessToken: string, writes: FirestoreWrite[]): Promise<void> {
	const res = await fetch(`${FIRESTORE_BASE}/projects/${projectId}/databases/(default)/documents:commit`, {
		method: 'POST',
		headers: { Authorization: `Bearer ${accessToken}`, 'Content-Type': 'application/json' },
		body: JSON.stringify({ writes }),
	});
	if (!res.ok) throw new Error(`Firestore commit thất bại: ${res.status} ${await res.text()}`);
}

/** 1 điều kiện `WHERE field == value` đơn giản — đủ dùng cho các truy vấn
 * của Trợ lý ảo (vd `isHidden == false`, `courtId == ... AND date == ...`).
 * Firestore REST API cần đúng loại Value (stringValue/booleanValue/...),
 * encodeValue() ở trên lo việc đó. */
export interface EqualityFilter {
	field: string;
	value: string | number | boolean;
}

/** Đọc toàn bộ document khớp [filters] trong 1 collection — dùng
 * `:runQuery` của Firestore REST API thay cho SDK (worker không chạy được
 * SDK Node của Firebase). Trả về id + field đã decode sẵn, bỏ qua document
 * rỗng (runQuery trả 1 dòng rỗng ở cuối stream). */
function buildWhere(filters: EqualityFilter[]): Record<string, unknown> | undefined {
	const fieldFilters = filters.map((f) => ({
		fieldFilter: {
			field: { fieldPath: f.field },
			op: 'EQUAL',
			value: encodeValue(f.value),
		},
	}));
	if (fieldFilters.length === 0) return undefined;
	return fieldFilters.length === 1 ? fieldFilters[0] : { compositeFilter: { op: 'AND', filters: fieldFilters } };
}

export async function runQuery(
	projectId: string,
	accessToken: string,
	collectionId: string,
	filters: EqualityFilter[] = [],
): Promise<FirestoreDoc[]> {
	const where = buildWhere(filters);
	const res = await fetch(`${FIRESTORE_BASE}/projects/${projectId}/databases/(default)/documents:runQuery`, {
		method: 'POST',
		headers: { Authorization: `Bearer ${accessToken}`, 'Content-Type': 'application/json' },
		body: JSON.stringify({
			structuredQuery: {
				from: [{ collectionId }],
				...(where ? { where } : {}),
			},
		}),
	});
	if (!res.ok) throw new Error(`Firestore runQuery thất bại: ${res.status} ${await res.text()}`);

	const rows = (await res.json()) as { document?: { name: string; fields?: Record<string, Record<string, unknown>> } }[];
	return rows
		.filter((row) => row.document)
		.map((row) => {
			const doc = row.document!;
			return { id: doc.name.split('/').pop()!, fields: decodeFields(doc.fields) };
		});
}

/**
 * Truy vấn tổng hợp (count + sum) — Firestore chỉ tính khoảng 1 lượt đọc cho
 * mỗi 1000 bản ghi được gộp, thay vì 1 lượt đọc cho MỖI document như runQuery.
 * Dùng để tính điểm đánh giá trung bình mà không phải tải toàn bộ reviews.
 */
export async function runCountSum(
	projectId: string,
	accessToken: string,
	collectionId: string,
	filters: EqualityFilter[],
	sumField: string,
): Promise<{ count: number; sum: number }> {
	const where = buildWhere(filters);
	const res = await fetch(`${FIRESTORE_BASE}/projects/${projectId}/databases/(default)/documents:runAggregationQuery`, {
		method: 'POST',
		headers: { Authorization: `Bearer ${accessToken}`, 'Content-Type': 'application/json' },
		body: JSON.stringify({
			structuredAggregationQuery: {
				structuredQuery: { from: [{ collectionId }], ...(where ? { where } : {}) },
				aggregations: [
					{ alias: 'n', count: {} },
					{ alias: 's', sum: { field: { fieldPath: sumField } } },
				],
			},
		}),
	});
	if (!res.ok) throw new Error(`Firestore runAggregationQuery thất bại: ${res.status} ${await res.text()}`);
	const rows = (await res.json()) as { result?: { aggregateFields?: Record<string, Record<string, string | number>> } }[];
	const fields = rows[0]?.result?.aggregateFields ?? {};
	const num = (v?: Record<string, string | number>) => Number(v?.integerValue ?? v?.doubleValue ?? 0);
	return { count: num(fields.n), sum: num(fields.s) };
}
