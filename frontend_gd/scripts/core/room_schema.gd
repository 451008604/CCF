# 由 protocol/room.proto 生成。修改后在仓库根目录执行 make proto。
extends RefCounted

enum Wire {
	UNUSED = 0,
	REQUEST = 1,
	RESPONSE = 2,
	FAILURE = 3,
	ROOM_UPDATE = 4,
	PING = 5,
	PONG = 6,
}

enum Status {
	WAIT = 0,
	PLAYING = 1,
	ENDED = 2,
	DISMISSED = 3,
}

# 字段号 -> [字典键、类型、是否为列表、是否有显式存在性]
const SCHEMA := {
	"Profile": {
		1: ["userId", "string", false, false],
		2: ["userName", "string", false, false],
		3: ["headImg", "string", false, false],
		4: ["score", "sint64", false, false],
		5: ["gold", "sint64", false, false],
	},
	"Player": {
		1: ["profile", "Profile", false, true],
		2: ["pos", "uint32", false, false],
		3: ["selectIdx", "sint32", false, false],
		4: ["changeScore", "sint32", false, false],
	},
	"Room": {
		1: ["roomId", "string", false, false],
		2: ["roomStatus", "uint32", false, false],
		3: ["peopleNum", "uint32", false, false],
		4: ["users", "Player", true, false],
		5: ["round", "uint32", false, false],
		6: ["lastUserId", "string", false, false],
		7: ["currentUserId", "string", false, false],
	},
	"Empty": {
	},
	"JoinRoom": {
		1: ["roomId", "string", false, false],
		2: ["peopleNum", "uint32", false, false],
		3: ["userInfo", "Profile", false, true],
	},
	"UserSelect": {
		1: ["idx", "uint32", false, true],
	},
	"Code2Session": {
		1: ["jsCode", "string", false, false],
	},
	"Login": {
		1: ["userId", "string", false, false],
	},
	"Request": {
		1: ["serial", "uint32", false, false],
		2: ["roomList", "Empty", false, true],
		3: ["joinRoom", "JoinRoom", false, true],
		4: ["exitRoom", "Empty", false, true],
		5: ["userSelect", "UserSelect", false, true],
		6: ["code2Session", "Code2Session", false, true],
		7: ["login", "Login", false, true],
	},
	"Response": {
		1: ["serial", "uint32", false, false],
		2: ["roomList", "Room", true, false],
		3: ["openid", "string", false, false],
		4: ["userInfo", "Profile", false, true],
	},
	"Failure": {
		1: ["serial", "uint32", false, false],
		2: ["message", "string", false, false],
	},
	"RoomUpdate": {
		1: ["roomInfo", "Room", false, true],
	},
	"Heartbeat": {
		1: ["nonce", "uint32", false, false],
	},
}
