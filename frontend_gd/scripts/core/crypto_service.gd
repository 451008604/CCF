class_name CryptoService
extends RefCounted

# 数据持久化由 StorageService 负责。
static func md5(data: String) -> String:
	var context := HashingContext.new()
	context.start(HashingContext.HASH_MD5)
	context.update(data.to_utf8_buffer())
	return context.finish().hex_encode()

static func md5_sign(data: String, key: String) -> String:
	return md5(data + key)

static func encode_text(data: String) -> String:
	return Marshalls.raw_to_base64(data.to_utf8_buffer())

static func decode_text(data: String) -> String:
	return Marshalls.base64_to_raw(data).get_string_from_utf8()
