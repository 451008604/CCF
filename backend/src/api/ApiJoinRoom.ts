import { ApiCall, WsConnection } from "tsrpc";
import { ReqJoinRoom, ResJoinRoom } from "../shared/protocols/PtlJoinRoom";
import { hall } from "../models/Hall";
import { User } from "../models/User";

export default async function (call: ApiCall<ReqJoinRoom, ResJoinRoom>) {
    const { roomId, userInfo, peopleNum } = call.req;
    if (!(call.conn instanceof WsConnection)) {
        call.error("加入房间需要 WebSocket 连接");
        return;
    }
    if (!userInfo.userId.trim() || !Number.isSafeInteger(peopleNum) || peopleNum < 2) {
        call.error("玩家、房间号或房间人数无效");
        return;
    }
    const user: User = { ...userInfo, conn: call.conn };
    const result = hall.joinRoom(roomId.trim(), user, peopleNum);
    if (!result.ok) {
        call.error(result.message);
        return;
    }
    call.succ({});
}
