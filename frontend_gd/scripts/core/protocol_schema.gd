# 由 make proto 生成，请修改 protocol 目录中的 .proto 文件。
extends RefCounted

const TYPES := {
	1: "ccf.Request",
	2: "ccf.Response",
	3: "ccf.Failure",
	4: "ccf.RoomUpdate",
	5: "ccf.Heartbeat",
	6: "ccf.Heartbeat",
	301: "check.Move",
}

const ENUMS := {
	"ccf.Status": {
		"WAIT": 0,
		"PLAYING": 1,
		"ENDED": 2,
		"DISMISSED": 3,
	},
	"ccf.Wire": {
		"UNUSED": 0,
		"REQUEST": 1,
		"RESPONSE": 2,
		"FAILURE": 3,
		"ROOM_UPDATE": 4,
		"PING": 5,
		"PONG": 6,
	},
	"check.Scalars.Mode": {
		"WALK": 0,
		"FLY": 1,
		"BACK": -1,
	},
	"check.Wire": {
		"UNUSED": 0,
		"MOVE": 301,
	},
}

const SCHEMA := {
	"ccf.Code2Session": {
		1: {"name":"jsCode","kind":"string"},
	},
	"ccf.Empty": {
	},
	"ccf.Failure": {
		1: {"name":"serial","kind":"uint32"},
		2: {"name":"message","kind":"string"},
	},
	"ccf.Heartbeat": {
		1: {"name":"nonce","kind":"uint32"},
	},
	"ccf.JoinRoom": {
		1: {"name":"roomId","kind":"string"},
		2: {"name":"peopleNum","kind":"uint32"},
		3: {"name":"userInfo","kind":"message","message":"ccf.Profile","presence":true},
	},
	"ccf.Login": {
		1: {"name":"userId","kind":"string"},
	},
	"ccf.Player": {
		1: {"name":"profile","kind":"message","message":"ccf.Profile","presence":true},
		2: {"name":"pos","kind":"uint32"},
		3: {"name":"selectIdx","kind":"sint32"},
		4: {"name":"changeScore","kind":"sint32"},
	},
	"ccf.Profile": {
		1: {"name":"userId","kind":"string"},
		2: {"name":"userName","kind":"string"},
		3: {"name":"headImg","kind":"string"},
		4: {"name":"score","kind":"sint64"},
		5: {"name":"gold","kind":"sint64"},
	},
	"ccf.Request": {
		1: {"name":"serial","kind":"uint32"},
		2: {"name":"roomList","kind":"message","message":"ccf.Empty","oneof":"action","presence":true},
		3: {"name":"joinRoom","kind":"message","message":"ccf.JoinRoom","oneof":"action","presence":true},
		4: {"name":"exitRoom","kind":"message","message":"ccf.Empty","oneof":"action","presence":true},
		5: {"name":"userSelect","kind":"message","message":"ccf.UserSelect","oneof":"action","presence":true},
		6: {"name":"code2Session","kind":"message","message":"ccf.Code2Session","oneof":"action","presence":true},
		7: {"name":"login","kind":"message","message":"ccf.Login","oneof":"action","presence":true},
	},
	"ccf.Response": {
		1: {"name":"serial","kind":"uint32"},
		2: {"name":"roomList","kind":"message","message":"ccf.Room","list":true},
		3: {"name":"openid","kind":"string"},
		4: {"name":"userInfo","kind":"message","message":"ccf.Profile","presence":true},
	},
	"ccf.Room": {
		1: {"name":"roomId","kind":"string"},
		2: {"name":"roomStatus","kind":"enum"},
		3: {"name":"peopleNum","kind":"uint32"},
		4: {"name":"users","kind":"message","message":"ccf.Player","list":true},
		5: {"name":"round","kind":"uint32"},
		6: {"name":"lastUserId","kind":"string"},
		7: {"name":"currentUserId","kind":"string"},
	},
	"ccf.RoomUpdate": {
		1: {"name":"roomInfo","kind":"message","message":"ccf.Room","presence":true},
	},
	"ccf.UserSelect": {
		1: {"name":"idx","kind":"uint32","presence":true},
	},
	"check.Move": {
		1: {"name":"position","kind":"message","message":"check.Move.Point","presence":true},
		2: {"name":"running","kind":"bool"},
		3: {"name":"trail","kind":"message","message":"check.Move.Point","list":true},
		4: {"name":"marks","kind":"message","message":"check.Move.MarksEntry","map":true},
		5: {"name":"tick","kind":"uint32","presence":true},
		6: {"name":"name","kind":"string","oneof":"target","presence":true},
		7: {"name":"id","kind":"int32","oneof":"target","presence":true},
		8: {"name":"data","kind":"message","message":"check.Scalars","presence":true},
	},
	"check.Move.MarksEntry": {
		1: {"name":"key","kind":"string"},
		2: {"name":"value","kind":"message","message":"check.Move.Point","presence":true},
	},
	"check.Move.Point": {
		1: {"name":"x","kind":"float"},
		2: {"name":"y","kind":"float"},
	},
	"check.Scalars": {
		1: {"name":"steps","kind":"sint32","list":true,"packed":true},
		2: {"name":"clocks","kind":"fixed64","list":true},
		3: {"name":"modes","kind":"enum","list":true,"packed":true},
		4: {"name":"names","kind":"message","message":"check.Scalars.NamesEntry","map":true},
		5: {"name":"flags","kind":"message","message":"check.Scalars.FlagsEntry","map":true},
		6: {"name":"blob","kind":"bytes"},
		7: {"name":"signed","kind":"int64"},
		8: {"name":"unsigned","kind":"uint64"},
		9: {"name":"delta","kind":"sint64"},
		10: {"name":"fixed","kind":"fixed32"},
		11: {"name":"offset","kind":"sfixed32"},
		12: {"name":"distance","kind":"sfixed64"},
		13: {"name":"speed","kind":"double"},
		14: {"name":"weights","kind":"float","list":true,"packed":true},
		15: {"name":"switches","kind":"bool","list":true,"packed":true},
		16: {"name":"ready","kind":"bool","presence":true},
		17: {"name":"note","kind":"string","presence":true},
		18: {"name":"labels","kind":"string","list":true},
		19: {"name":"mode","kind":"enum"},
	},
	"check.Scalars.FlagsEntry": {
		1: {"name":"key","kind":"bool"},
		2: {"name":"value","kind":"uint32"},
	},
	"check.Scalars.NamesEntry": {
		1: {"name":"key","kind":"int32"},
		2: {"name":"value","kind":"string"},
	},
}
